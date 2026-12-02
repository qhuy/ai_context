using System.Text.Json;
using Api.Platform.Errors;

namespace Api.Auth;

/// <summary>The endpoints of the provider read from its discovery document.</summary>
/// <param name="Issuer">Issuer the document names.</param>
/// <param name="AuthorizationEndpoint">Where the browser signs in.</param>
/// <param name="TokenEndpoint">Where codes and refresh tokens are exchanged.</param>
/// <param name="RevocationEndpoint">Where a refresh token is revoked (RFC 7009), or empty.</param>
/// <param name="JwksUri">Published keys, or empty.</param>
public sealed record DiscoveryDocument(string Issuer, string AuthorizationEndpoint, string TokenEndpoint, string RevocationEndpoint, string JwksUri);

/// <summary>
/// The OpenID Connect provider of the back. Its discovery document is read
/// once, on first use; the read is shared by every caller and detached from
/// them (bounded to five seconds): a cancelled caller returns at once without
/// cancelling it for the others. A failure is shared too, and the document is
/// read again only after a delay that doubles at each failure (one second to
/// thirty), so a provider that is down is not called in a loop.
/// </summary>
public sealed class IdentityProvider
{
    /// <summary>Name of the HTTP client of every call to the provider.</summary>
    public const string HttpClientName = "identity-provider";

    private readonly string issuer;
    private readonly Uri discovery;
    private readonly IHttpClientFactory clients;
    private readonly TimeProvider clock;
    private readonly Lock gate = new();
    private DiscoveryDocument? document;
    private Task<DiscoveryDocument>? inflight;
    private int failures;
    private Exception? lastError;
    private DateTimeOffset retryAt;

    /// <summary>Initializes a new instance of the <see cref="IdentityProvider"/> class.</summary>
    /// <param name="issuer">The issuer, exactly.</param>
    /// <param name="discoveryUrl">Address of the discovery document; empty: the issuer without its trailing slash, then /.well-known/openid-configuration (OpenID Connect Discovery § 4).</param>
    /// <param name="clients">HTTP clients.</param>
    /// <param name="clock">Clock.</param>
    public IdentityProvider(string issuer, string discoveryUrl, IHttpClientFactory clients, TimeProvider clock)
    {
        ArgumentNullException.ThrowIfNull(issuer);
        this.issuer = issuer;
        discovery = new Uri(string.IsNullOrEmpty(discoveryUrl) ? issuer.TrimEnd('/') + "/.well-known/openid-configuration" : discoveryUrl);
        this.clients = clients;
        this.clock = clock;
    }

    /// <summary>Gets the issuer.</summary>
    public string Issuer => issuer;

    /// <summary>The discovery document.</summary>
    /// <exception cref="DependencyUnavailableException">The provider cannot be read now.</exception>
    public async Task<DiscoveryDocument> MetadataAsync(CancellationToken cancellationToken)
    {
        Task<DiscoveryDocument> flight;
        lock (gate)
        {
            if (document is not null)
            {
                return document;
            }

            if (inflight is null)
            {
                if (clock.GetUtcNow() < retryAt)
                {
                    throw new DependencyUnavailableException("identity provider unreachable", lastError!);
                }

                // Task.Run: see KeySet, a read that ends at once must not clear the field first.
                inflight = Task.Run(ReadAsync, CancellationToken.None);
            }

            flight = inflight;
        }

        return await flight.WaitAsync(cancellationToken).ConfigureAwait(false);
    }

    /// <summary>The jwks_uri of the discovery document.</summary>
    public async Task<string> JwksUrlAsync(CancellationToken cancellationToken)
    {
        var doc = await MetadataAsync(cancellationToken).ConfigureAwait(false);
        return doc.JwksUri.Length > 0 ? doc.JwksUri : throw new DependencyUnavailableException("discovery document has no jwks_uri");
    }

    private async Task<DiscoveryDocument> ReadAsync()
    {
        try
        {
            var doc = await FetchAsync().ConfigureAwait(false);
            lock (gate)
            {
                document = doc;
                failures = 0;
                lastError = null;
                inflight = null;
            }

            return doc;
        }
        catch (Exception e)
        {
            lock (gate)
            {
                failures++;
                var delay = failures <= 5 ? TimeSpan.FromSeconds(Math.Min(30, 1 << (failures - 1))) : TimeSpan.FromSeconds(30);
                lastError = e;
                retryAt = clock.GetUtcNow() + delay;
                inflight = null;
            }

            throw new DependencyUnavailableException("identity provider unreachable", e);
        }
    }

    private async Task<DiscoveryDocument> FetchAsync()
    {
        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(5));
        using var client = clients.CreateClient(HttpClientName);
        using var response = await client.GetAsync(discovery, HttpCompletionOption.ResponseHeadersRead, timeout.Token).ConfigureAwait(false);
        if (!response.IsSuccessStatusCode)
        {
            throw new DependencyUnavailableException("discovery: status " + (int)response.StatusCode);
        }

        await using var body = await response.Content.ReadAsStreamAsync(timeout.Token).ConfigureAwait(false);
        using var json = await JsonDocument.ParseAsync(new BoundedStream(body, 1 << 20), default, timeout.Token).ConfigureAwait(false);
        var root = json.RootElement;
        string Text(string name) => root.ValueKind == JsonValueKind.Object && root.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() ?? string.Empty : string.Empty;
        var doc = new DiscoveryDocument(Text("issuer"), Text("authorization_endpoint"), Text("token_endpoint"), Text("revocation_endpoint"), Text("jwks_uri"));

        // OpenID Connect Discovery § 4.3: the document must name this very issuer.
        return doc.Issuer != issuer || doc.AuthorizationEndpoint.Length == 0 || doc.TokenEndpoint.Length == 0
            ? throw new DependencyUnavailableException("discovery document does not match the configured issuer")
            : doc;
    }
}

/// <summary>A read-only stream that fails beyond a size: answers of the provider are read within a bound.</summary>
internal sealed class BoundedStream(Stream inner, long limit) : Stream
{
    private long read;

    public override bool CanRead => true;

    public override bool CanSeek => false;

    public override bool CanWrite => false;

    public override long Length => throw new NotSupportedException();

    public override long Position { get => read; set => throw new NotSupportedException(); }

    public override int Read(byte[] buffer, int offset, int count) => Count(inner.Read(buffer, offset, count));

    public override async ValueTask<int> ReadAsync(Memory<byte> buffer, CancellationToken cancellationToken = default) =>
        Count(await inner.ReadAsync(buffer, cancellationToken).ConfigureAwait(false));

    public override Task<int> ReadAsync(byte[] buffer, int offset, int count, CancellationToken cancellationToken) =>
        ReadAsync(buffer.AsMemory(offset, count), cancellationToken).AsTask();

    public override void Flush()
    {
    }

    public override long Seek(long offset, SeekOrigin origin) => throw new NotSupportedException();

    public override void SetLength(long value) => throw new NotSupportedException();

    public override void Write(byte[] buffer, int offset, int count) => throw new NotSupportedException();

    private int Count(int n)
    {
        read += n;
        return read > limit ? throw new IOException("answer larger than " + limit + " bytes") : n;
    }
}
