using System.Buffers.Text;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Api.Platform.Errors;

namespace Api.Auth;

/// <summary>Settings of the web session.</summary>
/// <param name="ClientId">Public client of the web sign-in.</param>
/// <param name="Audience">Audience of the access tokens.</param>
/// <param name="PublicBaseUrl">Public address of the back.</param>
/// <param name="WebAppUrl">Address of the web front.</param>
/// <param name="Ttl">Absolute lifetime of a session.</param>
/// <param name="IdleTtl">A session unused for longer ends.</param>
public sealed record SessionSettings(string ClientId, string Audience, string PublicBaseUrl, string WebAppUrl, TimeSpan Ttl, TimeSpan IdleTtl)
{
    /// <summary>Gets the callback of the web sign-in.</summary>
    public string CallbackUrl => PublicBaseUrl + "/auth/callback";
}

/// <summary>The answer of the token endpoint.</summary>
/// <param name="Access">Access token.</param>
/// <param name="Id">ID token.</param>
/// <param name="Refresh">Refresh token.</param>
/// <param name="ExpiresIn">Lifetime announced, in seconds.</param>
public sealed record ProviderTokens(string Access, string Id, string Refresh, double ExpiresIn);

/// <summary>
/// The web session of the back (stack-auth.md, AUT-6): the browser only holds
/// an HttpOnly cookie; tokens stay on the server. The session lives in the
/// database (PRF-5) and never longer than its refresh token.
/// </summary>
public sealed class WebSessions(
    SessionSettings settings,
    IdentityProvider provider,
    TokenVerifier verifier,
    ISessionStore store,
    IHttpClientFactory clients,
    TimeProvider clock,
    ILogger<WebSessions> logger)
{
    /// <summary>Cookie of the session: the __Host- prefix pins it to this host, path / and Secure.</summary>
    public const string SessionCookie = "__Host-session";

    /// <summary>Cookie that binds a sign-in in progress to the browser that started it.</summary>
    public const string LoginCookie = "__Host-login";

    /// <summary>Lifetime of a sign-in in progress.</summary>
    public static readonly TimeSpan LoginTtl = TimeSpan.FromMinutes(10);

    /// <summary>Longest exchange with the provider, its whole answer included.</summary>
    public static readonly TimeSpan ProviderTimeout = TimeSpan.FromSeconds(10);

    /// <summary>Longest change of a session (refresh, sign-out): the wait for its lock and the exchange with the provider.</summary>
    public static readonly TimeSpan WorkTimeout = TimeSpan.FromSeconds(25);

    /// <summary>Gets the settings.</summary>
    public SessionSettings Settings => settings;

    /// <summary>Gets the provider.</summary>
    public IdentityProvider Provider => provider;

    /// <summary>Gets the token verifier.</summary>
    public TokenVerifier Verifier => verifier;

    /// <summary>Gets the store.</summary>
    public ISessionStore Store => store;

    /// <summary>Gets the clock.</summary>
    public TimeProvider Clock => clock;

    /// <summary>
    /// The live session of the cookie of the request, refreshed when its access
    /// token expired, or null when there is none (or it just ended).
    /// </summary>
    public async Task<Session?> FromRequestAsync(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        var cookie = context.Request.Cookies[SessionCookie];
        if (string.IsNullOrEmpty(cookie))
        {
            return null;
        }

        var ct = context.RequestAborted;
        var hash = Digest(cookie);
        var session = await store.SessionAsync(hash, ct).ConfigureAwait(false);
        if (session is null)
        {
            return null;
        }

        var now = clock.GetUtcNow();
        if (now > session.Expires || now - session.LastSeen > settings.IdleTtl)
        {
            // ASVS V3.3.2, decided here: an ended session is deleted as soon as its cookie comes back.
            Platform.Logging.Log.Event(logger, LogLevel.Information, "session ended: idle or absolute lifetime reached");
            await store.DeleteSessionAsync(hash, ct).ConfigureAwait(false);
            return null;
        }

        // Every request is activity: the idle time always counts from the last request.
        await store.TouchSessionAsync(hash, now, ct).ConfigureAwait(false);
        session = session with { LastSeen = now };
        if (now < session.AccessExpires)
        {
            return session;
        }

        // Not the token of the request: a browser that leaves after the provider
        // replaced the refresh token would lose the new one. Bounded in time.
        using var bound = new CancellationTokenSource(WorkTimeout);
        var (outcome, refreshed) = await store.ChangeSessionAsync(hash, current => RefreshAsync(current, bound.Token), bound.Token).ConfigureAwait(false);
        return outcome == SessionChangeOutcome.Saved ? refreshed : null;
    }

    /// <summary>
    /// Spends the refresh token of <paramref name="current"/> once and keeps its
    /// successor (rotation, required: a provider that gives none, or the same one,
    /// ends the session). A refusal of the provider, or a faulty new access
    /// token, ends the session (null).
    /// </summary>
    public async Task<Session?> RefreshAsync(Session current, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(current);
        if (clock.GetUtcNow() < current.AccessExpires)
        {
            return current; // refreshed by a concurrent request
        }

        if (current.RefreshToken.Length == 0)
        {
            return null;
        }

        var doc = await provider.MetadataAsync(cancellationToken).ConfigureAwait(false);
        var tokens = await TokenRequestAsync(doc.TokenEndpoint, new Dictionary<string, string>
        {
            ["grant_type"] = "refresh_token",
            ["refresh_token"] = current.RefreshToken,
            ["client_id"] = settings.ClientId,
        }, cancellationToken).ConfigureAwait(false);
        if (tokens is null)
        {
            Platform.Logging.Log.Event(logger, LogLevel.Information, "session ended: refresh refused");
            return null;
        }

        if (tokens.Refresh.Length == 0 || tokens.Refresh == current.RefreshToken)
        {
            // The protocol requires a new refresh token at each use (stack-auth.md).
            Platform.Logging.Log.Event(logger, LogLevel.Warning, "session ended: refresh token not rotated by the provider");
            await RevokeAsync(tokens.Refresh.Length > 0 ? tokens.Refresh : current.RefreshToken, cancellationToken).ConfigureAwait(false);
            return null;
        }

        var access = await verifier.VerifyAsync(tokens.Access, settings.Audience, cancellationToken).ConfigureAwait(false);
        if (access is null || access.Identity.Subject != current.Identity.Subject)
        {
            Platform.Logging.Log.Event(logger, LogLevel.Information, "session ended: refreshed access token refused");
            return null;
        }

        SecurityLog.Event(logger, SecurityLog.TokenRefreshed);
        return current with
        {
            Identity = access.Identity with { ViaSession = true },
            RefreshToken = tokens.Refresh,
            AccessExpires = AccessExpiry(tokens, access.Expires),
        };
    }

    /// <summary>
    /// When the session must refresh its access token: slightly before the
    /// provider says it expires, and never after the signed exp of the token
    /// itself (an expires_in absent or too long never extends the rights).
    /// </summary>
    public DateTimeOffset AccessExpiry(ProviderTokens tokens, DateTimeOffset signedExpiry)
    {
        ArgumentNullException.ThrowIfNull(tokens);
        var now = clock.GetUtcNow();
        var ttl = TimeSpan.FromSeconds(tokens.ExpiresIn);
        if (ttl <= TimeSpan.Zero || ttl > signedExpiry - now)
        {
            ttl = signedExpiry - now;
        }

        var margin = TimeSpan.FromTicks(Math.Clamp(ttl.Ticks / 10, 0, TimeSpan.FromSeconds(5).Ticks));
        return now + ttl - margin;
    }

    /// <summary>
    /// Posts a form to the token endpoint: the tokens, or null when the
    /// provider refused the grant or the client (400 or 401, RFC 6749 § 5.2).
    /// Any other answer, 429 included, says nothing of the grant: unavailable.
    /// </summary>
    /// <exception cref="DependencyUnavailableException">The provider cannot be reached, or answered badly.</exception>
    public async Task<ProviderTokens?> TokenRequestAsync(string endpoint, IReadOnlyDictionary<string, string> form, CancellationToken cancellationToken)
    {
        using var bound = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        bound.CancelAfter(ProviderTimeout); // the body included: HttpClient.Timeout ends with the headers
        try
        {
            using var client = clients.CreateClient(IdentityProvider.HttpClientName);
            using var request = new HttpRequestMessage(HttpMethod.Post, new Uri(endpoint)) { Content = new FormUrlEncodedContent(form) };
            request.Headers.Accept.ParseAdd("application/json");
            using var response = await client.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, bound.Token).ConfigureAwait(false);
            if (response.StatusCode is HttpStatusCode.BadRequest or HttpStatusCode.Unauthorized)
            {
                return null;
            }

            await using var body = await response.Content.ReadAsStreamAsync(bound.Token).ConfigureAwait(false);
            using var json = await JsonDocument.ParseAsync(new BoundedStream(body, 1 << 20), default, bound.Token).ConfigureAwait(false);
            var root = json.RootElement;
            string Text(string name) => root.ValueKind == JsonValueKind.Object && root.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() ?? string.Empty : string.Empty;
            var expiresIn = root.ValueKind == JsonValueKind.Object && root.TryGetProperty("expires_in", out var e) && e.ValueKind == JsonValueKind.Number && e.TryGetDouble(out var n) && n is > 0 and < 1e9 ? n : 0;
            var tokens = new ProviderTokens(Text("access_token"), Text("id_token"), Text("refresh_token"), expiresIn);
            return response.StatusCode == HttpStatusCode.OK && tokens.Access.Length > 0
                ? tokens
                : throw new DependencyUnavailableException("token endpoint: unexpected answer");
        }
        catch (Exception e) when (e is not DependencyUnavailableException && !cancellationToken.IsCancellationRequested)
        {
            throw new DependencyUnavailableException("token endpoint unreachable, or unexpected answer", e);
        }
    }

    /// <summary>Asks the provider to revoke a refresh token (RFC 7009); a failure is logged, the local session is closed anyway.</summary>
    public async Task RevokeAsync(string refresh, CancellationToken cancellationToken)
    {
        try
        {
            var doc = await provider.MetadataAsync(cancellationToken).ConfigureAwait(false);
            if (doc.RevocationEndpoint.Length == 0 || refresh.Length == 0)
            {
                Platform.Logging.Log.Event(logger, LogLevel.Warning, "refresh token not revoked at the provider: no revocation endpoint");
                return;
            }

            using var client = clients.CreateClient(IdentityProvider.HttpClientName);
            using var content = new FormUrlEncodedContent(new Dictionary<string, string>
            {
                ["token"] = refresh,
                ["token_type_hint"] = "refresh_token",
                ["client_id"] = settings.ClientId,
            });
            using var bound = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
            bound.CancelAfter(ProviderTimeout);
            using var response = await client.PostAsync(new Uri(doc.RevocationEndpoint), content, bound.Token).ConfigureAwait(false);
            if (response.StatusCode != HttpStatusCode.OK)
            {
                Platform.Logging.Log.Event(logger, LogLevel.Warning, "refresh token not revoked at the provider", ("status", (int)response.StatusCode));
            }
        }
        catch (Exception)
        {
            Platform.Logging.Log.Event(logger, LogLevel.Warning, "refresh token not revoked at the provider", ("error", "provider unreachable"));
        }
    }

    /// <summary>n random bytes from the cryptographic generator, base64url encoded.</summary>
    public static string RandomToken(int bytes) => Base64Url.EncodeToString(RandomNumberGenerator.GetBytes(bytes));

    /// <summary>SHA-256 of a cookie value: the database never holds the value.</summary>
    public static byte[] Digest(string value) => SHA256.HashData(Encoding.UTF8.GetBytes(value));

    /// <summary>S256 challenge of a PKCE verifier (RFC 7636).</summary>
    public static string PkceChallenge(string verifier) => Base64Url.EncodeToString(SHA256.HashData(Encoding.ASCII.GetBytes(verifier)));

    /// <summary>Sets an HttpOnly, Secure, SameSite=Lax cookie on path /; a negative lifetime deletes it.</summary>
    public static void SetCookie(HttpResponse response, string name, string value, TimeSpan maxAge)
    {
        ArgumentNullException.ThrowIfNull(response);
        response.Cookies.Append(name, value, new CookieOptions
        {
            Path = "/",
            HttpOnly = true,
            Secure = true,
            SameSite = SameSiteMode.Lax,
            MaxAge = maxAge < TimeSpan.Zero ? TimeSpan.Zero : maxAge,
            Expires = maxAge < TimeSpan.Zero ? DateTimeOffset.UnixEpoch : null,
        });
    }
}
