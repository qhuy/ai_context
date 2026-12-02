using System.Security.Cryptography;
using System.Text;
using Api.Platform.Errors;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Authorization.Policy;

namespace Api.Auth;

/// <summary>The access rule of a protected route: an authenticated caller holding <see cref="Role"/>.</summary>
/// <param name="Role">The role required.</param>
public sealed record AccessRequirement(string Role) : IAuthorizationRequirement;

/// <summary>
/// Enforces the access rule of every protected route, on the server, per
/// endpoint (AUT-2, AUT-3): an anonymous caller or an invalid token is
/// refused, a change through the session cookie without its CSRF token is
/// refused, a caller without the role is refused; roles are read from the token.
/// </summary>
public sealed class AccessAuthorizationHandler : AuthorizationHandler<AccessRequirement>
{
    /// <inheritdoc/>
    protected override Task HandleRequirementAsync(AuthorizationHandlerContext context, AccessRequirement requirement)
    {
        ArgumentNullException.ThrowIfNull(context);
        ArgumentNullException.ThrowIfNull(requirement);
        var identity = Identity.From(context.User);
        if (identity is null)
        {
            context.Fail(new AuthorizationFailureReason(this, Problems.Unauthenticated));
        }
        else if (identity.ViaSession && context.Resource is HttpContext http && ChangesState(http.Request.Method)
            && (http.Items[SessionAuthenticationHandler.SessionItem] is not Session session
                || !SameSecret(http.Request.Headers["X-CSRF-Token"].ToString(), session.CsrfToken)))
        {
            context.Fail(new AuthorizationFailureReason(this, Problems.CsrfFailed));
        }
        else if (!identity.HasRole(requirement.Role))
        {
            context.Fail(new AuthorizationFailureReason(this, Problems.Forbidden));
        }
        else
        {
            context.Succeed(requirement);
        }

        return Task.CompletedTask;
    }

    /// <summary>Tells whether a method changes state (CSRF protected).</summary>
    public static bool ChangesState(string method) => !HttpMethods.IsGet(method) && !HttpMethods.IsHead(method) && !HttpMethods.IsOptions(method);

    /// <summary>Compares two secrets in constant time; an empty one never matches.</summary>
    public static bool SameSecret(string? got, string? want) =>
        !string.IsNullOrEmpty(got) && !string.IsNullOrEmpty(want)
        && CryptographicOperations.FixedTimeEquals(Encoding.UTF8.GetBytes(got), Encoding.UTF8.GetBytes(want));
}

/// <summary>
/// Answers a refused request in the single error format: 401 unauthenticated
/// (with the Bearer challenge), 403 csrf_failed or 403 forbidden, and writes
/// the security event auth.access.denied.
/// </summary>
public sealed class AccessResultHandler(ILogger<AccessResultHandler> logger) : IAuthorizationMiddlewareResultHandler
{
    /// <inheritdoc/>
    public Task HandleAsync(RequestDelegate next, HttpContext context, AuthorizationPolicy policy, PolicyAuthorizationResult authorizeResult)
    {
        ArgumentNullException.ThrowIfNull(next);
        ArgumentNullException.ThrowIfNull(context);
        ArgumentNullException.ThrowIfNull(authorizeResult);
        if (authorizeResult.Succeeded)
        {
            return next(context);
        }

        var reasons = authorizeResult.AuthorizationFailure?.FailureReasons.Select(r => r.Message).ToList() ?? [];
        string code, reason;
        if (authorizeResult.Challenged || reasons.Contains(Problems.Unauthenticated))
        {
            code = Problems.Unauthenticated;
            reason = context.Items.ContainsKey(BearerAuthentication.InvalidTokenItem) ? "invalid token" : "no credentials";
        }
        else if (reasons.Contains(Problems.CsrfFailed))
        {
            code = Problems.CsrfFailed;
            reason = "csrf token missing or wrong";
        }
        else
        {
            code = Problems.Forbidden;
            reason = "role missing";
        }

        var status = code == Problems.Unauthenticated ? StatusCodes.Status401Unauthorized : StatusCodes.Status403Forbidden;
        SecurityLog.Event(logger, SecurityLog.AccessDenied, ("status", status), ("code", code), ("reason", reason));
        return Problems.WriteAsync(context, code);
    }
}
