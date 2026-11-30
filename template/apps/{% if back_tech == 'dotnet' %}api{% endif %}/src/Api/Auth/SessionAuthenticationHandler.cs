using System.Text.Encodings.Web;
using Microsoft.AspNetCore.Authentication;
using Microsoft.Extensions.Options;

namespace Api.Auth;

/// <summary>Authenticates a request by the session cookie of the web sign-in (AUT-6).</summary>
public sealed class SessionAuthenticationHandler(
    IOptionsMonitor<AuthenticationSchemeOptions> options,
    ILoggerFactory logger,
    UrlEncoder encoder,
    WebSessions sessions)
    : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
{
    /// <summary>Name of the scheme.</summary>
    public const string SchemeName = "Session";

    /// <summary>Key of HttpContext.Items holding the live session of the request.</summary>
    public const string SessionItem = "api.session";

    /// <inheritdoc/>
    protected override async Task<AuthenticateResult> HandleAuthenticateAsync()
    {
        var session = await sessions.FromRequestAsync(Context).ConfigureAwait(false);
        if (session is null)
        {
            return AuthenticateResult.NoResult();
        }

        Context.Items[SessionItem] = session;
        return AuthenticateResult.Success(new AuthenticationTicket(session.Identity.ToPrincipal(SchemeName), SchemeName));
    }

    /// <inheritdoc/>
    protected override Task HandleChallengeAsync(AuthenticationProperties properties) => Task.CompletedTask;

    /// <inheritdoc/>
    protected override Task HandleForbiddenAsync(AuthenticationProperties properties) => Task.CompletedTask;
}
