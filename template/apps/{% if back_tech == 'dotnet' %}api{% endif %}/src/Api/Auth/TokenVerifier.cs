using System.Buffers.Text;
using System.Collections.Immutable;
using System.Text.Json;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;

namespace Api.Auth;

/// <summary>The checked claims of a token.</summary>
/// <param name="Identity">The caller.</param>
/// <param name="Nonce">nonce of an ID token, or empty.</param>
/// <param name="Expires">Signed expiry.</param>
/// <param name="AuthTime">auth_time, or null when the token has none.</param>
public sealed record VerifiedToken(Identity Identity, string Nonce, DateTimeOffset Expires, DateTimeOffset? AuthTime);

/// <summary>
/// Checks the JWTs of the issuer with Microsoft.IdentityModel, the library of
/// JwtBearer: signature by a published key, issuer and audience compared
/// exactly, expiry, not-before, issued-at, and the required claims (iss, aud,
/// sub, exp, iat). The same parameters serve the bearer tokens of the API
/// (JwtBearer) and the tokens of the web session.
/// </summary>
public sealed class TokenVerifier
{
    /// <summary>Clock skew tolerated on exp, nbf and iat.</summary>
    public static readonly TimeSpan ClockSkew = TimeSpan.FromSeconds(30);

    private static readonly ImmutableArray<string> AllowedAlgorithms = [SecurityAlgorithms.EcdsaSha256, SecurityAlgorithms.RsaSha256];
    private readonly JsonWebTokenHandler handler = new() { MapInboundClaims = false };
    private readonly TimeProvider clock;

    /// <summary>Initializes a new instance of the <see cref="TokenVerifier"/> class.</summary>
    public TokenVerifier(string issuer, KeySet keys, TimeProvider clock)
    {
        Issuer = issuer;
        Keys = keys;
        this.clock = clock;
    }

    /// <summary>Gets the issuer, exactly.</summary>
    public string Issuer { get; }

    /// <summary>Gets the published keys.</summary>
    public KeySet Keys { get; }

    /// <summary>
    /// Asymmetric signatures only (stack-auth.md): none, HS* and any algorithm
    /// outside this list are refused before any key is looked up. EdDSA is not
    /// supported by Microsoft.IdentityModel.
    /// </summary>
    public static IReadOnlyList<string> Algorithms => AllowedAlgorithms;

    /// <summary>The validation parameters of the tokens for <paramref name="audience"/>.</summary>
    public TokenValidationParameters Parameters(string audience) => new()
    {
        ValidateIssuer = true,
        IssuerValidator = (issuer, _, _) => string.Equals(issuer, Issuer, StringComparison.Ordinal)
            ? issuer
            : throw new SecurityTokenInvalidIssuerException("issuer mismatch"),
        ValidateAudience = true,
        AudienceValidator = (audiences, _, _) => audiences.Contains(audience, StringComparer.Ordinal),
        ValidateLifetime = true,
        RequireExpirationTime = true,
        LifetimeValidator = (notBefore, expires, _, _) =>
        {
            var now = clock.GetUtcNow().UtcDateTime;
            return expires is not null && now < expires.Value.ToUniversalTime() + ClockSkew
                && (notBefore is null || now + ClockSkew >= notBefore.Value.ToUniversalTime());
        },
        RequireSignedTokens = true,
        ValidAlgorithms = AllowedAlgorithms,
        TryAllIssuerSigningKeys = false,
        IssuerSigningKeyResolver = (_, token, kid, _) => token is JsonWebToken jwt && Keys.Resolve(kid, jwt.Alg) is { } key ? [key] : [],
        ValidateIssuerSigningKey = false,
        NameClaimType = "sub",
        RoleClaimType = "roles",
    };

    /// <summary>The kid of a well-formed token whose algorithm is allowed, or null.</summary>
    public static string? KeyIdOf(string raw)
    {
        try
        {
            var jwt = new JsonWebToken(raw);
            return AllowedAlgorithms.Contains(jwt.Alg, StringComparer.Ordinal) && !string.IsNullOrEmpty(jwt.Kid) ? jwt.Kid : null;
        }
        catch (Exception)
        {
            return null; // text of the caller: whatever the parser throws, it is not a token
        }
    }

    /// <summary>Checks a token for <paramref name="audience"/>; null when it is refused (the reason stays out of every answer).</summary>
    public async Task<VerifiedToken?> VerifyAsync(string raw, string audience, CancellationToken cancellationToken)
    {
        var kid = KeyIdOf(raw);
        if (kid is null)
        {
            return null;
        }

        await Keys.EnsureAsync(kid, cancellationToken).ConfigureAwait(false);
        var result = await handler.ValidateTokenAsync(raw, Parameters(audience)).ConfigureAwait(false);
        return result.IsValid && result.SecurityToken is JsonWebToken jwt ? Claims(jwt) : null;
    }

    /// <summary>
    /// The required claims of a token whose signature, issuer, audience and
    /// lifetime are already checked: sub, iat (not in the future), roles an
    /// array (only its strings count), nonce and auth_time when present.
    /// </summary>
    public VerifiedToken? Claims(JsonWebToken token)
    {
        ArgumentNullException.ThrowIfNull(token);
        using var payload = JsonDocument.Parse(Base64Url.DecodeFromChars(token.EncodedPayload));
        var root = payload.RootElement;
        if (!root.TryGetProperty("sub", out var sub) || sub.ValueKind != JsonValueKind.String || string.IsNullOrEmpty(sub.GetString())
            || !root.TryGetProperty("iat", out var iat) || iat.ValueKind != JsonValueKind.Number
            || sub.GetString()!.Contains('\0', StringComparison.Ordinal) // PostgreSQL cannot hold it
            || Time(iat) is not { } issuedAt || issuedAt > clock.GetUtcNow() + ClockSkew
            || !root.TryGetProperty("exp", out var exp) || exp.ValueKind != JsonValueKind.Number || Time(exp) is not { } expires)
        {
            return null;
        }

        var roles = new List<string>();
        if (root.TryGetProperty("roles", out var list))
        {
            if (list.ValueKind != JsonValueKind.Array)
            {
                return null;
            }

            roles.AddRange(list.EnumerateArray().Where(r => r.ValueKind == JsonValueKind.String && r.GetString() is { Length: > 0 }).Select(r => r.GetString()!));
        }

        var nonce = root.TryGetProperty("nonce", out var n) && n.ValueKind == JsonValueKind.String ? n.GetString() ?? string.Empty : string.Empty;
        DateTimeOffset? authTime = null;
        if (root.TryGetProperty("auth_time", out var at))
        {
            authTime = at.ValueKind == JsonValueKind.Number ? Time(at) : null;
            if (authTime is null)
            {
                return null; // stated but unreadable: never taken for absent
            }
        }

        return new VerifiedToken(new Identity(Issuer, sub.GetString()!, roles, false), nonce, expires, authTime);
    }

    /// <summary>The instant of a NumericDate, or null beyond what a date can hold.</summary>
    private static DateTimeOffset? Time(JsonElement date) =>
        date.TryGetDouble(out var seconds) && seconds is >= 0 and <= 253402300799 ? DateTimeOffset.FromUnixTimeSeconds((long)seconds) : null;
}
