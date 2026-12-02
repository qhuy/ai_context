using System.Collections.Frozen;
using System.Globalization;
using Api.Platform.Errors;
using Api.Platform.Web;

namespace Api.Auth;

/// <summary>The account of a caller, shown by GET /auth/session; the users module implements it, Program.cs wires it.</summary>
public interface IAccountProfiles
{
    /// <summary>The account of <paramref name="identity"/>, in the User schema of the contract.</summary>
    Task<object> ProfileAsync(Identity identity, CancellationToken cancellationToken);
}

/// <summary>Rate limiters of the web session: sign-in start, sign-in return (the sensitive endpoints), and the other public routes.</summary>
/// <param name="Login">GET /auth/login.</param>
/// <param name="Callback">GET /auth/callback.</param>
/// <param name="Public">Other public routes.</param>
public sealed record AuthLimits(RateLimiter Login, RateLimiter Callback, RateLimiter Public);

/// <summary>
/// The web sign-in: GET /auth/login, GET /auth/callback, POST /auth/logout and
/// GET /auth/session, all public routes of the contract, each rate limited.
/// </summary>
public static class AuthEndpoints
{
    /// <summary>The only parameters /auth/callback accepts, and their maximum length (contract).</summary>
    public static IReadOnlyDictionary<string, int> CallbackBounds { get; } = new Dictionary<string, int>(StringComparer.Ordinal)
    {
        ["code"] = 2048,
        ["state"] = 512,
        ["iss"] = 2048,
        ["session_state"] = 512,
    }.ToFrozenDictionary(StringComparer.Ordinal);

    /// <summary>Declares the routes of the web session.</summary>
    public static void Map(RouteTable routes, AuthLimits limits)
    {
        ArgumentNullException.ThrowIfNull(routes);
        ArgumentNullException.ThrowIfNull(limits);
        routes.Add("GET", "/auth/login", Access.Public, StartLoginAsync, limits.Login);
        routes.Add("GET", "/auth/callback", Access.Public, FinishLoginAsync, limits.Callback, [.. CallbackBounds.Keys.Order(StringComparer.Ordinal)]);
        routes.Add("POST", "/auth/logout", Access.Public, LogoutAsync, limits.Public);
        routes.Add("GET", "/auth/session", Access.Public, SessionAsync, limits.Public);
    }

    /// <summary>
    /// Starts Authorization Code + PKCE (S256) with state and nonce, bound to
    /// this browser by an HttpOnly cookie. max_age asks the provider for an
    /// authentication younger than SESSION_IDLE_TTL (ASVS V3.3.2).
    /// </summary>
    internal static async Task<IResult> StartLoginAsync(HttpContext context, WebSessions sessions, ILogger<WebSessions> logger)
    {
        if (context.Request.QueryString.HasValue)
        {
            return Problems.Of(Problems.BadRequest);
        }

        DiscoveryDocument doc;
        try
        {
            doc = await sessions.Provider.MetadataAsync(context.RequestAborted).ConfigureAwait(false);
        }
        catch (DependencyUnavailableException)
        {
            Platform.Logging.Log.Event(logger, LogLevel.Warning, "sign-in unavailable: identity provider unreachable");
            return Problems.Of(Problems.Unavailable);
        }

        var state = WebSessions.RandomToken(32);
        var verifier = WebSessions.RandomToken(32);
        var nonce = WebSessions.RandomToken(16);
        await sessions.Store.SaveLoginAsync(WebSessions.Digest(state), new LoginRequest(verifier, nonce), sessions.Clock.GetUtcNow() + WebSessions.LoginTtl, context.RequestAborted).ConfigureAwait(false);
        var settings = sessions.Settings;
        var query = new Dictionary<string, string>
        {
            ["response_type"] = "code",
            ["client_id"] = settings.ClientId,
            ["redirect_uri"] = settings.CallbackUrl,
            ["scope"] = "openid",
            ["state"] = state,
            ["nonce"] = nonce,
            ["max_age"] = ((long)settings.IdleTtl.TotalSeconds).ToString(CultureInfo.InvariantCulture),
            ["code_challenge"] = WebSessions.PkceChallenge(verifier),
            ["code_challenge_method"] = "S256",
        };
        var separator = doc.AuthorizationEndpoint.Contains('?', StringComparison.Ordinal) ? "&" : "?";
        var encoded = string.Join("&", query.OrderBy(p => p.Key, StringComparer.Ordinal).Select(p => Uri.EscapeDataString(p.Key) + "=" + Uri.EscapeDataString(p.Value)));
        WebSessions.SetCookie(context.Response, WebSessions.LoginCookie, state, WebSessions.LoginTtl);
        return new RedirectResult(doc.AuthorizationEndpoint + separator + encoded);
    }

    /// <summary>Checks the answer of the provider before anything else, then exchanges the code, checks both tokens and opens the session.</summary>
    internal static async Task<IResult> FinishLoginAsync(HttpContext context, WebSessions sessions, ILogger<WebSessions> logger)
    {
        IResult Fail(string reason)
        {
            SecurityLog.Event(logger, SecurityLog.LoginFailed, ("reason", reason));
            return Problems.Of(Problems.BadRequest);
        }

        var query = context.Request.Query;
        foreach (var (name, values) in query)
        {
            if (!CallbackBounds.TryGetValue(name, out var limit))
            {
                return Fail("unknown parameter");
            }

            if (values.Count != 1 || values[0]!.Length > limit)
            {
                return Fail("parameter repeated or too long");
            }
        }

        var ct = context.RequestAborted;
        if (query.TryGetValue("iss", out var iss) && iss.ToString() != sessions.Verifier.Issuer)
        {
            return Fail("issuer mismatch"); // RFC 9207
        }

        var state = query["state"].ToString();
        var code = query["code"].ToString();
        var bound = context.Request.Cookies[WebSessions.LoginCookie];
        if (state.Length == 0 || code.Length == 0 || !AccessAuthorizationHandler.SameSecret(bound, state))
        {
            return Fail("state not bound to this browser");
        }

        var pending = await sessions.Store.TakeLoginAsync(WebSessions.Digest(state), ct).ConfigureAwait(false);
        if (pending is null)
        {
            return Fail("unknown or expired state");
        }

        ProviderTokens? tokens;
        try
        {
            var doc = await sessions.Provider.MetadataAsync(ct).ConfigureAwait(false);
            tokens = await sessions.TokenRequestAsync(doc.TokenEndpoint, new Dictionary<string, string>
            {
                ["grant_type"] = "authorization_code",
                ["code"] = code,
                ["redirect_uri"] = sessions.Settings.CallbackUrl,
                ["client_id"] = sessions.Settings.ClientId,
                ["code_verifier"] = pending.CodeVerifier,
            }, ct).ConfigureAwait(false);
        }
        catch (DependencyUnavailableException)
        {
            Platform.Logging.Log.Event(logger, LogLevel.Warning, "sign-in unavailable: token endpoint failed");
            return Problems.Of(Problems.Unavailable);
        }

        if (tokens is null)
        {
            return Fail("code refused by the provider");
        }

        var access = await sessions.Verifier.VerifyAsync(tokens.Access, sessions.Settings.Audience, ct).ConfigureAwait(false);
        if (access is null)
        {
            return Fail("access token refused");
        }

        var idToken = await sessions.Verifier.VerifyAsync(tokens.Id, sessions.Settings.ClientId, ct).ConfigureAwait(false);
        if (idToken is null || !AccessAuthorizationHandler.SameSecret(idToken.Nonce, pending.Nonce) || idToken.Identity.Subject != access.Identity.Subject)
        {
            return Fail("id token refused");
        }

        // OpenID Connect Core § 3.1.2.1 and § 3.1.3.7: a provider that honours
        // max_age states auth_time; an older authentication is refused. A token
        // without auth_time is accepted: the freshness then rests on the provider.
        var now = sessions.Clock.GetUtcNow();
        if (idToken.AuthTime is { } authTime && now - authTime > sessions.Settings.IdleTtl + TokenVerifier.ClockSkew)
        {
            return Fail("authentication older than max_age");
        }

        var sessionId = WebSessions.RandomToken(32);
        var session = new Session(WebSessions.Digest(sessionId), WebSessions.RandomToken(32), access.Identity with { ViaSession = true }, tokens.Refresh,
            sessions.AccessExpiry(tokens, access.Expires), now + sessions.Settings.Ttl, now);
        await sessions.Store.CreateSessionAsync(session, ct).ConfigureAwait(false);
        SecurityLog.Event(logger, SecurityLog.LoginSucceeded);
        WebSessions.SetCookie(context.Response, WebSessions.LoginCookie, string.Empty, TimeSpan.FromSeconds(-1));
        WebSessions.SetCookie(context.Response, WebSessions.SessionCookie, sessionId, sessions.Settings.Ttl);
        return new RedirectResult(sessions.Settings.WebAppUrl + "/");
    }

    /// <summary>
    /// Closes the session of the cookie (CSRF token required) and revokes its
    /// refresh token at the provider, under the lock of the session: a refresh
    /// in progress finishes first, so the token revoked is the current one.
    /// Without a session it only clears the cookie.
    /// </summary>
    internal static async Task<IResult> LogoutAsync(HttpContext context, WebSessions sessions, ILogger<WebSessions> logger)
    {
        var cookie = context.Request.Cookies[WebSessions.SessionCookie];
        if (!string.IsNullOrEmpty(cookie))
        {
            var ct = context.RequestAborted;
            var hash = WebSessions.Digest(cookie);
            var current = await sessions.Store.SessionAsync(hash, ct).ConfigureAwait(false);
            if (current is not null && current.Expires > sessions.Clock.GetUtcNow() && !AccessAuthorizationHandler.SameSecret(context.Request.Headers["X-CSRF-Token"].ToString(), current.CsrfToken))
            {
                SecurityLog.Event(logger, SecurityLog.AccessDenied, ("status", StatusCodes.Status403Forbidden), ("code", Problems.CsrfFailed), ("reason", "csrf token missing or wrong"));
                return Problems.Of(Problems.CsrfFailed);
            }

            // Not the token of the request: a browser that leaves meanwhile is still signed out.
            using var bound = new CancellationTokenSource(WebSessions.WorkTimeout);
            var (outcome, _) = await sessions.Store.ChangeSessionAsync(
                hash,
                async locked =>
                {
                    await sessions.RevokeAsync(locked.RefreshToken, bound.Token).ConfigureAwait(false);
                    return null;
                },
                bound.Token).ConfigureAwait(false);
            if (outcome == SessionChangeOutcome.Ended)
            {
                SecurityLog.Event(logger, SecurityLog.SessionRevoked);
            }
        }

        WebSessions.SetCookie(context.Response, WebSessions.SessionCookie, string.Empty, TimeSpan.FromSeconds(-1));
        return JsonResults.NoContent();
    }

    /// <summary>Tells the page whether it is signed in, with the CSRF token to send back on changes; never a token nor the session value.</summary>
    internal static async Task<IResult> SessionAsync(HttpContext context, WebSessions sessions, IAccountProfiles accounts)
    {
        var session = await sessions.FromRequestAsync(context).ConfigureAwait(false);
        if (session is null)
        {
            return JsonResults.Ok(new SessionResponse(false, null, null));
        }

        var user = await accounts.ProfileAsync(session.Identity, context.RequestAborted).ConfigureAwait(false);
        return JsonResults.Ok(new SessionResponse(true, session.CsrfToken, user));
    }

    private sealed record SessionResponse(
        bool Authenticated,
        [property: System.Text.Json.Serialization.JsonIgnore(Condition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingNull)] string? CsrfToken,
        [property: System.Text.Json.Serialization.JsonIgnore(Condition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingNull)] object? User);

    /// <summary>302 with Location and no body.</summary>
    private sealed class RedirectResult(string location) : IResult
    {
        public Task ExecuteAsync(HttpContext httpContext)
        {
            httpContext.Response.StatusCode = StatusCodes.Status302Found;
            httpContext.Response.Headers.Location = location;
            return Task.CompletedTask;
        }
    }
}
