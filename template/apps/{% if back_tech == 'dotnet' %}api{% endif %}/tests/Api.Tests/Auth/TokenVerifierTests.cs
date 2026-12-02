using System.Buffers.Text;
using System.Text.Json;
using Api.Auth;
using Api.Platform.Errors;
using Api.Tests.TestSupport;
using Microsoft.Extensions.DependencyInjection;

namespace Api.Tests.Auth;

public sealed class TokenVerifierTests
{
    internal static IHttpClientFactory Clients() => new ServiceCollection().AddHttpClient().BuildServiceProvider().GetRequiredService<IHttpClientFactory>();

    private static (TokenVerifier Verifier, KeySet Keys) Verifier(FakeIdentityProvider idp, TimeProvider? clock = null)
    {
        clock ??= TimeProvider.System;
        var keys = new KeySet(_ => Task.FromResult(idp.Url + "/jwks"), Clients(), clock);
        return (new TokenVerifier(idp.Issuer, keys, clock), keys);
    }

    [Fact]
    public async Task VerifierChecksEveryToken()
    {
        await using var idp = await FakeIdentityProvider.StartAsync();
        var (verifier, _) = Verifier(idp);
        var ok = await verifier.VerifyAsync(idp.Access("alice", "user", "admin"), "app-api", CancellationToken.None);
        Assert.Equal(new[] { "user", "admin" }, ok!.Identity.Roles);
        Assert.Equal("alice", ok.Identity.Subject);
        Assert.Equal(idp.Issuer, ok.Identity.Issuer);

        Dictionary<string, object?> Claims(params (string Key, object? Value)[] changes)
        {
            var c = idp.AccessClaims("alice", "user");
            foreach (var (key, value) in changes)
            {
                if (value is null)
                {
                    c.Remove(key);
                }
                else
                {
                    c[key] = value;
                }
            }

            return c;
        }

        var now = DateTimeOffset.UtcNow.ToUnixTimeSeconds();
        var faulty = new Dictionary<string, string>
        {
            ["expired"] = idp.Token(Claims(("exp", now - 120))),
            ["not yet valid"] = idp.Token(Claims(("nbf", now + 120))),
            ["issued in the future"] = idp.Token(Claims(("iat", now + 120))),
            ["other issuer"] = idp.Token(Claims(("iss", idp.Issuer + "/other"))),
            ["issuer with a trailing slash"] = idp.Token(Claims(("iss", idp.Issuer + "/"))),
            ["other audience"] = idp.Token(Claims(("aud", "other"))),
            ["no exp"] = idp.Token(Claims(("exp", null))),
            ["no iat"] = idp.Token(Claims(("iat", null))),
            ["no sub"] = idp.Token(Claims(("sub", null))),
            ["empty sub"] = idp.Token(Claims(("sub", string.Empty))),
            ["roles not an array"] = idp.Token(Claims(("roles", "user"))),
            ["alg none"] = idp.Token(Claims(), new Dictionary<string, object?> { ["alg"] = "none", ["kid"] = "k0" }),
            ["HS256 signed with the public key"] = idp.Token(Claims(), new Dictionary<string, object?> { ["alg"] = "HS256", ["kid"] = "k0" }),
            ["RS384"] = idp.Token(Claims(), new Dictionary<string, object?> { ["alg"] = "RS384", ["kid"] = "k0" }),
            ["no kid"] = idp.Token(Claims(), new Dictionary<string, object?> { ["alg"] = "ES256" }),
            ["unknown kid"] = idp.Token(Claims(), new Dictionary<string, object?> { ["alg"] = "ES256", ["kid"] = "forged" }),
            ["bad signature"] = Tamper(idp.Access("alice", "user")),
            ["malformed"] = "not.a.token",
            ["empty"] = string.Empty,
        };
        foreach (var (name, token) in faulty)
        {
            Assert.True(await verifier.VerifyAsync(token, "app-api", CancellationToken.None) is null, name + " must be refused");
        }
    }

    [Fact]
    public async Task VerifierReadsOnlyStringRoles()
    {
        await using var idp = await FakeIdentityProvider.StartAsync();
        var (verifier, _) = Verifier(idp);
        var claims = idp.AccessClaims("alice");
        claims["roles"] = new object[] { "user", 7, true, string.Empty };
        claims["realm_access"] = new Dictionary<string, object> { ["roles"] = new[] { "admin" } };
        var ok = await verifier.VerifyAsync(idp.Token(claims), "app-api", CancellationToken.None);
        Assert.Equal(["user"], ok!.Identity.Roles);
        claims.Remove("roles");
        Assert.Empty((await verifier.VerifyAsync(idp.Token(claims), "app-api", CancellationToken.None))!.Identity.Roles);
    }

    [Fact]
    public async Task IssuerWithATrailingSlashIsComparedExactly()
    {
        await using var idp = await FakeIdentityProvider.StartAsync();
        idp.Issuer = idp.Url + "/";
        var (verifier, _) = Verifier(idp);
        Assert.NotNull(await verifier.VerifyAsync(idp.Access("alice", "user"), "app-api", CancellationToken.None));
        var claims = idp.AccessClaims("alice", "user");
        claims["iss"] = idp.Url;
        Assert.Null(await verifier.VerifyAsync(idp.Token(claims), "app-api", CancellationToken.None));
    }

    [Fact]
    public async Task KeyCacheRotation()
    {
        await using var idp = await FakeIdentityProvider.StartAsync();
        var clock = new TestClock();
        var (verifier, keys) = Verifier(idp, clock);
        Assert.NotNull(await verifier.VerifyAsync(idp.Access("a", "user"), "app-api", CancellationToken.None));
        Assert.NotNull(await verifier.VerifyAsync(idp.Access("b", "user"), "app-api", CancellationToken.None));
        Assert.Equal(1, idp.JwksFetches); // a known key is served from the cache

        idp.Rotate(); // new key: an unknown kid downloads the keys again
        Assert.NotNull(await verifier.VerifyAsync(idp.Access("c", "user"), "app-api", CancellationToken.None));
        Assert.Equal(2, idp.JwksFetches);

        clock.Advance(TimeSpan.FromHours(2)); // a cache older than an hour is refreshed
        idp.Clock = clock;
        Assert.NotNull(await verifier.VerifyAsync(idp.Access("d", "user"), "app-api", CancellationToken.None));
        Assert.Equal(3, idp.JwksFetches);
        Assert.Equal(3, keys.Downloads);
    }

    [Fact]
    public async Task KeyDownloadsAreBudgeted()
    {
        await using var idp = await FakeIdentityProvider.StartAsync();
        var clock = new TestClock(frozen: true);
        var (verifier, _) = Verifier(idp, clock);
        for (var i = 0; i < 20; i++)
        {
            var forged = idp.Token(idp.AccessClaims("x", "user"), new Dictionary<string, object?> { ["alg"] = "ES256", ["kid"] = "forged-" + i });
            Assert.Null(await verifier.VerifyAsync(forged, "app-api", CancellationToken.None));
        }

        Assert.Equal(3, idp.JwksFetches); // a flood of forged kids is refused at once, not queued
        clock.Advance(TimeSpan.FromSeconds(5));
        idp.Rotate();
        Assert.NotNull(await verifier.VerifyAsync(idp.Access("real", "user"), "app-api", CancellationToken.None));
    }

    [Fact]
    public async Task AKnownKeyStaysUsableWhileTheProviderIsDown()
    {
        var clock = new TestClock();
        string token;
        TokenVerifier verifier;
        await using (var idp = await FakeIdentityProvider.StartAsync())
        {
            (verifier, _) = Verifier(idp, clock);
            var claims = idp.AccessClaims("alice", "user");
            claims["exp"] = DateTimeOffset.UtcNow.AddHours(4).ToUnixTimeSeconds();
            token = idp.Token(claims);
            Assert.NotNull(await verifier.VerifyAsync(token, "app-api", CancellationToken.None));
        }

        clock.Advance(TimeSpan.FromHours(2));
        Assert.NotNull(await verifier.VerifyAsync(token, "app-api", CancellationToken.None));
    }

    /// <summary>The default settings read the keys through discovery: an outage of the provider must not outlive it.</summary>
    [Fact]
    public async Task KeysAreReadAgainAfterADiscoveryOutage()
    {
        await using var idp = await FakeIdentityProvider.StartAsync();
        var clock = new TestClock();
        var provider = new IdentityProvider(idp.Issuer, string.Empty, Clients(), clock);
        var verifier = new TokenVerifier(idp.Issuer, new KeySet(provider.JwksUrlAsync, Clients(), clock), clock);
        var token = idp.Access("alice", "user");
        idp.DiscoveryDown = true;
        for (var i = 0; i < 3; i++)
        {
            Assert.Null(await verifier.VerifyAsync(token, "app-api", CancellationToken.None)); // a download fails, then the back-off answers at once
        }

        idp.DiscoveryDown = false;
        clock.Advance(TimeSpan.FromSeconds(40));
        Assert.NotNull(await verifier.VerifyAsync(token, "app-api", CancellationToken.None));
    }

    [Fact]
    public async Task AnUnusableKeyAddressOnlyRefusesTheToken()
    {
        await using var idp = await FakeIdentityProvider.StartAsync();
        var verifier = new TokenVerifier(idp.Issuer, new KeySet(_ => Task.FromResult("not an address"), Clients(), TimeProvider.System), TimeProvider.System);
        Assert.Null(await verifier.VerifyAsync(idp.Access("alice", "user"), "app-api", CancellationToken.None));
        Assert.Null(await verifier.VerifyAsync(idp.Access("alice", "user"), "app-api", CancellationToken.None));
    }

    [Fact]
    public async Task HostileTokensAreRefusedNeverAnError()
    {
        await using var idp = await FakeIdentityProvider.StartAsync();
        var (verifier, _) = Verifier(idp);
        static string B64(string json) => Base64Url.EncodeToString(System.Text.Encoding.UTF8.GetBytes(json));
        var hostile = new List<string>
        {
            "..", "a.b.c", "....", new string('a', 20_000), "a." + new string('b', 9000) + ".c", "e30.e30.", B64("[]") + "." + B64("[]") + ".AA",
            B64("{\"alg\":1,\"kid\":2}") + "." + B64("{}") + ".AA", B64("{\"alg\":\"ES256\",\"kid\":[]}") + "." + B64("{}") + ".AA",
            B64("{\"alg\":\"ES256\",\"kid\":\"k0\"}") + "." + B64("[1]") + ".AA", B64("{\"alg\":\"ES256\",\"kid\":\"k0\"}") + ".%%%.AA",
            B64("{\"alg\":\"ES256\",\"kid\":\"\\ud800\"}") + "." + B64("{}") + ".AA", "\u00e9.\u00e9.\u00e9", B64("null") + "." + B64("null") + ".AA",
        };
        foreach (var token in hostile)
        {
            Assert.Null(await verifier.VerifyAsync(token, "app-api", CancellationToken.None));
        }

        foreach (var (name, value) in new (string, object)[] { ("iat", 1e300), ("auth_time", 1e300), ("auth_time", -1e300), ("sub", "a\0b") })
        {
            var claims = idp.AccessClaims("alice", "user");
            claims[name] = value;
            Assert.Null(await verifier.VerifyAsync(idp.Token(claims), "app-api", CancellationToken.None));
        }
    }

    [Fact]
    public void ParsesOnlySigningKeysItCanTrust()
    {
        var doc = JsonDocument.Parse("""
            {"keys":[
              {"kty":"EC","crv":"P-384","kid":"curve","x":"AA","y":"AA"},
              {"kty":"RSA","kid":"short","n":"AQAB","e":"AQAB"},
              {"kty":"oct","kid":"secret","k":"c2VjcmV0"},
              {"kty":"EC","crv":"P-256","kid":"enc","use":"enc","x":"AA","y":"AA"},
              {"kty":"EC","crv":"P-256","kid":"broken","x":"%%%","y":"AA"},
              "not an object"
            ]}
            """);
        Assert.Empty(KeySet.Parse(doc.RootElement));
        Assert.Empty(KeySet.Parse(JsonDocument.Parse("[]").RootElement));
    }

    [Fact]
    public async Task DiscoveryIsSharedAndChecked()
    {
        await using var idp = await FakeIdentityProvider.StartAsync();
        var clock = new TestClock();
        var provider = new IdentityProvider(idp.Issuer, string.Empty, Clients(), clock);
        var docs = await Task.WhenAll(Enumerable.Range(0, 10).Select(_ => provider.MetadataAsync(CancellationToken.None)));
        Assert.All(docs, d => Assert.Equal(idp.Url + "/token", d.TokenEndpoint));
        Assert.Equal(1, idp.DiscoveryFetches);
        Assert.Equal(idp.Url + "/jwks", await provider.JwksUrlAsync(CancellationToken.None));

        var mismatch = new IdentityProvider(idp.Issuer + "/other", idp.Url + "/.well-known/openid-configuration", Clients(), clock);
        await Assert.ThrowsAsync<DependencyUnavailableException>(() => mismatch.MetadataAsync(CancellationToken.None));
        var fetches = idp.DiscoveryFetches;
        await Assert.ThrowsAsync<DependencyUnavailableException>(() => mismatch.MetadataAsync(CancellationToken.None)); // within the back-off delay
        Assert.Equal(fetches, idp.DiscoveryFetches);
        clock.Advance(TimeSpan.FromSeconds(2));
        await Assert.ThrowsAsync<DependencyUnavailableException>(() => mismatch.MetadataAsync(CancellationToken.None));
        Assert.Equal(fetches + 1, idp.DiscoveryFetches);
    }

    [Fact]
    public async Task RandomTokens()
    {
        var tokens = Enumerable.Range(0, 1000).Select(_ => WebSessions.RandomToken(32)).ToHashSet(StringComparer.Ordinal);
        Assert.Equal(1000, tokens.Count);
        Assert.All(tokens, t => Assert.Equal(32, Base64Url.DecodeFromChars(t).Length));
        Assert.Equal(32, WebSessions.Digest("x").Length);
        Assert.Equal("E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM", WebSessions.PkceChallenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk")); // RFC 7636 appendix B
        await Task.CompletedTask;
    }

    internal static string Tamper(string token)
    {
        var parts = token.Split('.');
        var signature = Base64Url.DecodeFromChars(parts[2]);
        signature[0] ^= 0xff;
        return parts[0] + "." + parts[1] + "." + Base64Url.EncodeToString(signature);
    }
}
