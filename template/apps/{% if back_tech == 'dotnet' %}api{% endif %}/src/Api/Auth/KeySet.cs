using System.Buffers.Text;
using System.Security.Cryptography;
using System.Text.Json;
using Api.Platform.Errors;
using Api.Platform.Logging;
using Microsoft.IdentityModel.Tokens;

namespace Api.Auth;

/// <summary>
/// Caches the public keys published by the identity provider (JWKS). A known
/// key is served from the cache; an unknown kid, or a cache older than an
/// hour, downloads the keys again. Downloads are shared (callers wait for the
/// one in flight, and give up when their request ends) and budgeted (a few at
/// once, then one per second): a flood of forged kids is refused at once
/// instead of queuing, and a real new key after a rotation is still fetched.
/// A known key stays usable while the provider is down.
/// </summary>
public sealed class KeySet
{
    private readonly Func<CancellationToken, Task<string>> url;
    private readonly IHttpClientFactory clients;
    private readonly ILogger? logger;
    private readonly TimeProvider clock;
    private readonly TimeSpan maxAge = TimeSpan.FromHours(1);
    private readonly double burst = 3;
    private readonly double perSecond = 1;
    private readonly Lock gate = new();
    private Snapshot keys = new(new Dictionary<string, PublishedKey>(StringComparer.Ordinal), DateTimeOffset.MinValue);
    private Task? inflight;
    private double budget = 3;
    private DateTimeOffset refilled;

    /// <summary>Initializes a new instance of the <see cref="KeySet"/> class.</summary>
    /// <param name="url">Address of the JWKS document, resolved lazily (from the discovery document, for instance).</param>
    /// <param name="clients">HTTP clients.</param>
    /// <param name="clock">Clock (tests).</param>
    /// <param name="logger">Receives the failures of the downloads.</param>
    public KeySet(Func<CancellationToken, Task<string>> url, IHttpClientFactory clients, TimeProvider clock, ILogger? logger = null)
    {
        this.logger = logger;
        this.url = url;
        this.clients = clients;
        this.clock = clock;
    }

    /// <summary>Gets the number of downloads done (tests).</summary>
    public int Downloads { get; private set; }

    /// <summary>Makes sure <paramref name="kid"/> is in the cache when the provider publishes it; never throws.</summary>
    public async Task EnsureAsync(string kid, CancellationToken cancellationToken)
    {
        var snapshot = Volatile.Read(ref keys);
        if (snapshot.Keys.ContainsKey(kid) && clock.GetUtcNow() - snapshot.FetchedAt < maxAge)
        {
            return;
        }

        Task flight;
        lock (gate)
        {
            if (inflight is null)
            {
                var now = clock.GetUtcNow();
                budget = Math.Min(burst, budget + ((now - refilled).TotalSeconds * perSecond));
                refilled = now;
                if (budget < 1)
                {
                    return; // budget spent: the unknown kid is refused
                }

                budget--;
                // Task.Run: a download that fails without waiting would clear the
                // field before this assignment, and never be started again.
                inflight = Task.Run(DownloadAsync, CancellationToken.None);
            }

            flight = inflight;
        }

        try
        {
            await flight.WaitAsync(cancellationToken).ConfigureAwait(false);
        }
        catch (OperationCanceledException)
        {
            // The caller gave up; the download goes on for the others.
        }
    }

    /// <summary>The cached key <paramref name="kid"/> for a token signed with <paramref name="algorithm"/>, or null.</summary>
    public SecurityKey? Resolve(string? kid, string algorithm)
    {
        if (string.IsNullOrEmpty(kid) || !Volatile.Read(ref keys).Keys.TryGetValue(kid, out var key))
        {
            return null;
        }

        return key.Algorithm.Length == 0 || key.Algorithm == algorithm ? key.Key : null;
    }

    private async Task DownloadAsync()
    {
        try
        {
            using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(5));
            var address = await url(timeout.Token).ConfigureAwait(false);
            using var client = clients.CreateClient(IdentityProvider.HttpClientName);
            using var response = await client.GetAsync(new Uri(address), HttpCompletionOption.ResponseHeadersRead, timeout.Token).ConfigureAwait(false);
            if (response.IsSuccessStatusCode)
            {
                await using var body = await response.Content.ReadAsStreamAsync(timeout.Token).ConfigureAwait(false);
                using var document = await JsonDocument.ParseAsync(new BoundedStream(body, 1 << 20), default, timeout.Token).ConfigureAwait(false);
                Volatile.Write(ref keys, new Snapshot(Parse(document.RootElement), clock.GetUtcNow()));
                Downloads++;
            }
            else
            {
                throw new DependencyUnavailableException("status " + (int)response.StatusCode);
            }
        }
        catch (Exception e)
        {
            // Whatever failed (provider down, bad answer, unusable address), the
            // known keys stay usable and an unknown one is refused (401).
            if (logger is not null)
            {
                Log.Event(logger, LogLevel.Warning, "public keys of the identity provider not read", ("error", e.GetType().Name));
            }
        }
        finally
        {
            lock (gate)
            {
                inflight = null;
            }
        }
    }

    /// <summary>Decodes the signing keys of a JWKS document: EC P-256 and RSA of 2048 bits at least.</summary>
    internal static Dictionary<string, PublishedKey> Parse(JsonElement root)
    {
        var parsed = new Dictionary<string, PublishedKey>(StringComparer.Ordinal);
        if (root.ValueKind != JsonValueKind.Object || !root.TryGetProperty("keys", out var list) || list.ValueKind != JsonValueKind.Array)
        {
            return parsed;
        }

        foreach (var jwk in list.EnumerateArray())
        {
            if (jwk.ValueKind != JsonValueKind.Object)
            {
                continue;
            }

            var kid = Text(jwk, "kid");
            var use = Text(jwk, "use");
            if (kid.Length == 0 || (use.Length > 0 && use != "sig"))
            {
                continue;
            }

            var key = KeyOf(jwk);
            if (key is not null)
            {
                key.KeyId = kid;
                parsed[kid] = new PublishedKey(key, Text(jwk, "alg"));
            }
        }

        return parsed;
    }

    private static SecurityKey? KeyOf(JsonElement jwk)
    {
        try
        {
            switch (Text(jwk, "kty"))
            {
                case "EC":
                    var x = Base64Url.DecodeFromChars(Text(jwk, "x"));
                    var y = Base64Url.DecodeFromChars(Text(jwk, "y"));
                    if (Text(jwk, "crv") != "P-256" || x.Length != 32 || y.Length != 32)
                    {
                        return null;
                    }

                    return new ECDsaSecurityKey(ECDsa.Create(new ECParameters { Curve = ECCurve.NamedCurves.nistP256, Q = new ECPoint { X = x, Y = y } }));
                case "RSA":
                    var n = Base64Url.DecodeFromChars(Text(jwk, "n"));
                    var e = Base64Url.DecodeFromChars(Text(jwk, "e"));
                    if (n.Length < 256 || e.Length is 0 or > 4)
                    {
                        return null;
                    }

                    return new RsaSecurityKey(new RSAParameters { Modulus = n, Exponent = e });
                default:
                    return null;
            }
        }
        catch (Exception e) when (e is FormatException or CryptographicException)
        {
            return null;
        }
    }

    private static string Text(JsonElement o, string name) =>
        o.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() ?? string.Empty : string.Empty;

    /// <summary>A published key and the algorithm it declares ("" when none).</summary>
    internal sealed record PublishedKey(SecurityKey Key, string Algorithm);

    private sealed record Snapshot(Dictionary<string, PublishedKey> Keys, DateTimeOffset FetchedAt);
}
