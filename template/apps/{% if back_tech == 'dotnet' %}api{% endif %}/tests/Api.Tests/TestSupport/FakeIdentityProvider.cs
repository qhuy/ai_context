using System.Buffers.Text;
using System.Globalization;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Logging;

namespace Api.Tests.TestSupport;

/// <summary>
/// An in-process OpenID Connect provider for tests only: discovery, published
/// keys (with rotation), Authorization Code + PKCE that signs the given user
/// in at once, refresh token rotation and revocation. It signs real ES256
/// tokens, so the back checks them exactly as those of a real provider.
/// </summary>
public sealed class FakeIdentityProvider : IAsyncDisposable
{
    private readonly WebApplication app;
    private readonly Lock gate = new();
    private readonly List<(string Kid, ECDsa Key)> keys = [];
    private readonly Dictionary<string, Grant> codes = new(StringComparer.Ordinal);
    private readonly Dictionary<string, Grant> refresh = new(StringComparer.Ordinal);
    private readonly HashSet<string> used = new(StringComparer.Ordinal);
    private readonly List<string> revoked = [];
    private (string Subject, string[] Roles) next = ("alice", ["user"]);
    private DateTimeOffset authAt;
    private int calls;

    private FakeIdentityProvider(WebApplication app, string url, string audience, string clientId)
    {
        this.app = app;
        Url = url;
        Issuer = url;
        Audience = audience;
        ClientId = clientId;
        Rotate();
    }

    /// <summary>Gets the address of the provider.</summary>
    public string Url { get; }

    /// <summary>Gets or sets the issuer it states (iss, discovery); <see cref="Url"/> by default.</summary>
    public string Issuer { get; set; }

    /// <summary>Gets the audience of the access tokens.</summary>
    public string Audience { get; }

    /// <summary>Gets the client of the ID tokens.</summary>
    public string ClientId { get; }

    /// <summary>Gets or sets the lifetime of the access tokens issued by the token endpoint.</summary>
    public TimeSpan AccessTtl { get; set; } = TimeSpan.FromMinutes(5);

    /// <summary>Gets or sets a value indicating whether the token endpoint refuses every refresh token.</summary>
    public bool RefuseRefresh { get; set; }

    /// <summary>Gets or sets what a refresh answers in place of a new refresh token: "same", "empty", "absent" or null (rotation).</summary>
    public string? RefreshAnswer { get; set; }

    /// <summary>Gets or sets the number of token requests still answered 429 (the provider limits the client for a while).</summary>
    public int Throttled { get; set; }

    /// <summary>Gets or sets a value indicating whether the token endpoint answers 500.</summary>
    public bool Broken { get; set; }

    /// <summary>Gets or sets the expires_in announced instead of AccessTtl (negative: left out).</summary>
    public TimeSpan? ReportedExpiresIn { get; set; }

    /// <summary>Gets or sets a value indicating whether auth_time is left out of the ID tokens.</summary>
    public bool OmitAuthTime { get; set; }

    /// <summary>Gets or sets a change of the claims of the ID tokens (faulty tokens).</summary>
    public Action<Dictionary<string, object?>>? ChangeIdToken { get; set; }

    /// <summary>Gets or sets the delay of the token and revocation answers, the work being already done.</summary>
    public TimeSpan ResponseDelay { get; set; }

    /// <summary>Gets the number of calls whose work is done, the answer being perhaps still delayed.</summary>
    public int Calls => Volatile.Read(ref calls);

    /// <summary>Gets or sets a value indicating whether the token endpoint starts an answer and never ends it.</summary>
    public bool NeverEnds { get; set; }

    /// <summary>Gets or sets the clock of the provider.</summary>
    public TimeProvider Clock { get; set; } = TimeProvider.System;

    /// <summary>Gets or sets a value indicating whether the discovery document is refused (500).</summary>
    public bool DiscoveryDown { get; set; }

    /// <summary>Gets the number of downloads of the published keys.</summary>
    public int JwksFetches { get; private set; }

    /// <summary>Gets the number of reads of the discovery document.</summary>
    public int DiscoveryFetches { get; private set; }

    /// <summary>Gets the revoked refresh tokens.</summary>
    public IReadOnlyList<string> Revoked
    {
        get
        {
            lock (gate)
            {
                return [.. revoked];
            }
        }
    }

    /// <summary>Gets the number of refresh tokens neither spent nor revoked.</summary>
    public int LiveRefreshTokens
    {
        get
        {
            lock (gate)
            {
                return refresh.Count;
            }
        }
    }

    /// <summary>Starts a provider for <paramref name="audience"/> (access tokens) and <paramref name="clientId"/> (ID tokens).</summary>
    public static async Task<FakeIdentityProvider> StartAsync(string audience = "app-api", string clientId = "app")
    {
        var port = Ports.Free();
        var builder = WebApplication.CreateSlimBuilder();
        builder.Logging.ClearProviders();
        builder.WebHost.ConfigureKestrel(k => k.Listen(IPAddress.Loopback, port));
        var app = builder.Build();
        var provider = new FakeIdentityProvider(app, "http://127.0.0.1:" + port.ToString(CultureInfo.InvariantCulture), audience, clientId);
        app.MapGet("/.well-known/openid-configuration", provider.Discovery);
        app.MapGet("/jwks", provider.Jwks);
        app.MapGet("/authorize", provider.Authorize);
        app.MapPost("/token", provider.TokenAsync);
        app.MapPost("/revoke", provider.RevokeAsync);
        await app.StartAsync();
        return provider;
    }

    /// <summary>Publishes a new signing key; the old ones stay published.</summary>
    public void Rotate()
    {
        lock (gate)
        {
            keys.Add(("k" + keys.Count.ToString(CultureInfo.InvariantCulture), ECDsa.Create(ECCurve.NamedCurves.nistP256)));
        }
    }

    /// <summary>Sets who signs in at the next authorization request.</summary>
    public void SignInAs(string subject, params string[] roles)
    {
        lock (gate)
        {
            next = (subject, roles);
            authAt = Clock.GetUtcNow();
        }
    }

    /// <summary>Valid access token claims for <paramref name="subject"/>.</summary>
    public Dictionary<string, object?> AccessClaims(string subject, params string[] roles)
    {
        var now = Clock.GetUtcNow().ToUnixTimeSeconds();
        return new Dictionary<string, object?>
        {
            ["iss"] = Issuer,
            ["aud"] = Audience,
            ["sub"] = subject,
            ["iat"] = now,
            ["nbf"] = now,
            ["exp"] = now + (long)AccessTtl.TotalSeconds,
            ["roles"] = roles,
        };
    }

    /// <summary>Signs <paramref name="claims"/> with the newest key (ES256), or with the header given.</summary>
    public string Token(Dictionary<string, object?> claims, Dictionary<string, object?>? header = null)
    {
        (string Kid, ECDsa Key) key;
        lock (gate)
        {
            key = keys[^1];
        }

        header ??= new Dictionary<string, object?> { ["alg"] = "ES256", ["typ"] = "JWT", ["kid"] = key.Kid };
        var signingInput = Encode(header) + "." + Encode(claims);
        var signature = (string?)header["alg"] switch
        {
            "ES256" => key.Key.SignData(Encoding.ASCII.GetBytes(signingInput), HashAlgorithmName.SHA256),
            "none" => [],
            "HS256" => HMACSHA256.HashData(key.Key.ExportSubjectPublicKeyInfo(), Encoding.ASCII.GetBytes(signingInput)),
            _ => RandomNumberGenerator.GetBytes(64),
        };
        return signingInput + "." + Base64Url.EncodeToString(signature);
    }

    /// <summary>A valid access token for <paramref name="subject"/>.</summary>
    public string Access(string subject, params string[] roles) => Token(AccessClaims(subject, roles));

    /// <inheritdoc/>
    public async ValueTask DisposeAsync()
    {
        await app.StopAsync();
        await app.DisposeAsync();
        lock (gate)
        {
            foreach (var (_, key) in keys)
            {
                key.Dispose();
            }
        }
    }

    private static string Encode(Dictionary<string, object?> value) => Base64Url.EncodeToString(JsonSerializer.SerializeToUtf8Bytes(value));

    private static string Random() => Base64Url.EncodeToString(RandomNumberGenerator.GetBytes(24));

    private IResult Discovery()
    {
        DiscoveryFetches++;
        return DiscoveryDown
            ? Results.StatusCode(500)
            : Results.Json(new Dictionary<string, string>
            {
                ["issuer"] = Issuer,
                ["authorization_endpoint"] = Url + "/authorize",
                ["token_endpoint"] = Url + "/token",
                ["revocation_endpoint"] = Url + "/revoke",
                ["jwks_uri"] = Url + "/jwks",
            });
    }

    private IResult Jwks()
    {
        lock (gate)
        {
            JwksFetches++;
            return Results.Json(new
            {
                keys = keys.Select(k =>
                {
                    var p = k.Key.ExportParameters(false);
                    return new Dictionary<string, string>
                    {
                        ["kty"] = "EC",
                        ["crv"] = "P-256",
                        ["kid"] = k.Kid,
                        ["use"] = "sig",
                        ["alg"] = "ES256",
                        ["x"] = Base64Url.EncodeToString(p.Q.X),
                        ["y"] = Base64Url.EncodeToString(p.Q.Y),
                    };
                }).ToList(),
            });
        }
    }

    // Signs the next user in at once and redirects with a code; a request
    // whose max_age elapsed authenticates the user again (OpenID Connect Core § 3.1.2.1).
    private IResult Authorize(HttpRequest request)
    {
        var q = request.Query;
        if (q["response_type"] != "code" || q["client_id"] != ClientId || q["code_challenge_method"] != "S256")
        {
            return Results.BadRequest();
        }

        var code = Random();
        lock (gate)
        {
            var now = Clock.GetUtcNow();
            if (authAt == default)
            {
                authAt = now;
            }

            if (long.TryParse(q["max_age"], CultureInfo.InvariantCulture, out var maxAge) && now - authAt > TimeSpan.FromSeconds(maxAge))
            {
                authAt = now;
            }

            codes[code] = new Grant(next.Subject, next.Roles, q["code_challenge"]!, q["nonce"]!, q["redirect_uri"]!, authAt);
        }

        return Results.Redirect(q["redirect_uri"] + "?code=" + Uri.EscapeDataString(code) + "&state=" + Uri.EscapeDataString(q["state"]!) + "&iss=" + Uri.EscapeDataString(Issuer));
    }

    private async Task<IResult> TokenAsync(HttpRequest request)
    {
        var form = await request.ReadFormAsync();
        if (Broken)
        {
            return Results.StatusCode(500);
        }

        if (Throttled > 0)
        {
            Throttled--;
            return Results.Json(new { error = "slow_down" }, statusCode: 429);
        }

        if (NeverEnds)
        {
            return Results.Stream(async stream =>
            {
                for (var i = 0; i < 600; i++)
                {
                    await stream.WriteAsync("          "u8.ToArray(), request.HttpContext.RequestAborted);
                    await stream.FlushAsync(request.HttpContext.RequestAborted);
                    await Task.Delay(100, request.HttpContext.RequestAborted);
                }
            }, "application/json");
        }

        if (form["client_id"] != ClientId)
        {
            return TokenError();
        }

        Grant grant;
        lock (gate)
        {
            switch (form["grant_type"].ToString())
            {
                case "authorization_code":
                    var code = form["code"].ToString();
                    var found = codes.Remove(code, out var c);
                    var challenge = Base64Url.EncodeToString(SHA256.HashData(Encoding.ASCII.GetBytes(form["code_verifier"].ToString())));
                    if (!found || c!.Redirect != form["redirect_uri"] || c.Challenge != challenge)
                    {
                        return TokenError();
                    }

                    grant = c;
                    break;
                case "refresh_token":
                    var token = form["refresh_token"].ToString();
                    if (!refresh.Remove(token, out var r) || used.Contains(token) || RefuseRefresh)
                    {
                        return TokenError();
                    }

                    used.Add(token);
                    grant = r;
                    break;
                default:
                    return TokenError();
            }
        }

        var nextRefresh = Random();
        lock (gate)
        {
            refresh[nextRefresh] = grant;
        }

        var claims = AccessClaims(grant.Subject, grant.Roles);
        var id = new Dictionary<string, object?>
        {
            ["iss"] = Issuer,
            ["aud"] = ClientId,
            ["sub"] = grant.Subject,
            ["iat"] = claims["iat"],
            ["exp"] = claims["exp"],
            ["nonce"] = grant.Nonce,
        };
        if (!OmitAuthTime)
        {
            id["auth_time"] = grant.AuthAt.ToUnixTimeSeconds();
        }

        ChangeIdToken?.Invoke(id);
        var answer = new Dictionary<string, object?>
        {
            ["access_token"] = Token(claims),
            ["id_token"] = Token(id),
            ["refresh_token"] = nextRefresh,
            ["token_type"] = "Bearer",
            ["expires_in"] = (ReportedExpiresIn ?? AccessTtl).TotalSeconds,
        };
        if (ReportedExpiresIn < TimeSpan.Zero)
        {
            answer.Remove("expires_in");
        }

        if (form["grant_type"] == "refresh_token" && RefreshAnswer is { } kept)
        {
            if (kept == "absent")
            {
                answer.Remove("refresh_token");
            }
            else
            {
                answer["refresh_token"] = kept == "same" ? form["refresh_token"].ToString() : string.Empty;
            }
        }

        Interlocked.Increment(ref calls);
        await Task.Delay(ResponseDelay); // the rotation is done, only the answer is late
        return Results.Json(answer);
    }

    private async Task<IResult> RevokeAsync(HttpRequest request)
    {
        var form = await request.ReadFormAsync();
        lock (gate)
        {
            revoked.Add(form["token"].ToString());
            refresh.Remove(form["token"].ToString());
        }

        Interlocked.Increment(ref calls);
        await Task.Delay(ResponseDelay);
        return Results.Ok();
    }

    private static IResult TokenError() => Results.Json(new { error = "invalid_grant" }, statusCode: 400);

    private sealed record Grant(string Subject, string[] Roles, string Challenge, string Nonce, string Redirect, DateTimeOffset AuthAt);
}
