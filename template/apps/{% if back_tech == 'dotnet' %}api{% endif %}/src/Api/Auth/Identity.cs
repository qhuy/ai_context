using System.Security.Claims;

namespace Api.Auth;

/// <summary>
/// The authenticated caller. Issuer and subject identify the user; roles come
/// from the roles claim of the access token only (never realm_access).
/// </summary>
/// <param name="Issuer">Issuer of the token.</param>
/// <param name="Subject">Subject of the token.</param>
/// <param name="Roles">Roles read from the token.</param>
/// <param name="ViaSession">True when the caller came with the web session cookie.</param>
public sealed record Identity(string Issuer, string Subject, IReadOnlyList<string> Roles, bool ViaSession)
{
    private const string IssuerClaim = "iss";
    private const string SubjectClaim = "sub";
    private const string RoleClaim = "roles";
    private const string SessionClaim = "api.via_session";

    /// <summary>Tells whether the caller holds <paramref name="role"/>.</summary>
    public bool HasRole(string role) => Roles.Contains(role, StringComparer.Ordinal);

    /// <summary>The principal of this identity.</summary>
    public ClaimsPrincipal ToPrincipal(string scheme)
    {
        var claims = new List<Claim> { new(IssuerClaim, Issuer), new(SubjectClaim, Subject) };
        claims.AddRange(Roles.Select(r => new Claim(RoleClaim, r)));
        if (ViaSession)
        {
            claims.Add(new Claim(SessionClaim, "true"));
        }

        return new ClaimsPrincipal(new ClaimsIdentity(claims, scheme, SubjectClaim, RoleClaim));
    }

    /// <summary>The identity of an authenticated principal, or null.</summary>
    public static Identity? From(ClaimsPrincipal? principal)
    {
        if (principal?.Identity is not { IsAuthenticated: true })
        {
            return null;
        }

        var issuer = principal.FindFirst(IssuerClaim)?.Value;
        var subject = principal.FindFirst(SubjectClaim)?.Value;
        if (string.IsNullOrEmpty(issuer) || string.IsNullOrEmpty(subject))
        {
            return null;
        }

        return new Identity(issuer, subject, [.. principal.FindAll(RoleClaim).Select(c => c.Value)], principal.HasClaim(SessionClaim, "true"));
    }

    /// <summary>The caller of a protected route (set by the access rule before the handler runs).</summary>
    public static Identity Of(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        return From(context.User) ?? throw new InvalidOperationException("no caller: the route is not protected by an access rule");
    }
}
