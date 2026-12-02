using Api.Platform.Logging;

namespace Api.Auth;

/// <summary>
/// The security log (stack-auth.md, AUT-7): events written by the request
/// that causes them, with its request id, never with a token or a personal value.
/// </summary>
public static class SecurityLog
{
    /// <summary>A web sign-in succeeded.</summary>
    public const string LoginSucceeded = "auth.login.succeeded";

    /// <summary>A web sign-in failed.</summary>
    public const string LoginFailed = "auth.login.failed";

    /// <summary>The refresh token of a session was used and replaced.</summary>
    public const string TokenRefreshed = "auth.token.refreshed";

    /// <summary>A session was closed and its refresh token revoked.</summary>
    public const string SessionRevoked = "auth.session.revoked";

    /// <summary>A request was refused (401 or 403).</summary>
    public const string AccessDenied = "auth.access.denied";

    /// <summary>Writes a security event.</summary>
    public static void Event(ILogger logger, string name, params (string Key, object? Value)[] attributes) =>
        Log.Event(logger, LogLevel.Information, "security", [("event", name), .. attributes]);
}
