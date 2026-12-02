using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.JsonWebTokens;

namespace Api.Auth;

/// <summary>
/// The authentication schemes of the API: a bearer token, checked by
/// JwtBearer at every request, wins over the session cookie of the web
/// sign-in. A present but invalid token is refused; no credentials at all is
/// an anonymous caller.
/// </summary>
public static class BearerAuthentication
{
    /// <summary>The scheme of the API: chooses the bearer token or the session cookie.</summary>
    public const string ApiScheme = "Api";

    /// <summary>Key of HttpContext.Items marking a refused bearer token (reason of the 401).</summary>
    public const string InvalidTokenItem = "api.invalid_token";

    /// <summary>Configures JwtBearer with the parameters of <paramref name="verifier"/>.</summary>
    public static void Configure(JwtBearerOptions options, TokenVerifier verifier, string audience)
    {
        ArgumentNullException.ThrowIfNull(options);
        ArgumentNullException.ThrowIfNull(verifier);
        options.MapInboundClaims = false;
        options.RequireHttpsMetadata = false; // no metadata: the keys come from KeySet
        options.RefreshOnIssuerKeyNotFound = false;
        options.SaveToken = false;
        options.IncludeErrorDetails = false;
        options.TokenValidationParameters = verifier.Parameters(audience);
        options.Events = new JwtBearerEvents
        {
            OnMessageReceived = async context =>
            {
                var header = context.Request.Headers.Authorization.ToString();
                var space = header.IndexOf(' ', StringComparison.Ordinal);
                var token = space > 0 && header[..space].Equals("Bearer", StringComparison.OrdinalIgnoreCase) ? header[(space + 1)..].Trim() : string.Empty;
                var kid = token.Length > 0 ? TokenVerifier.KeyIdOf(token) : null;
                if (kid is null)
                {
                    context.HttpContext.Items[InvalidTokenItem] = true;
                    context.Fail("malformed bearer token");
                    return;
                }

                await verifier.Keys.EnsureAsync(kid, context.HttpContext.RequestAborted).ConfigureAwait(false);
                context.Token = token;
            },
            OnTokenValidated = context =>
            {
                var verified = context.SecurityToken is JsonWebToken jwt ? verifier.Claims(jwt) : null;
                if (verified is null)
                {
                    context.HttpContext.Items[InvalidTokenItem] = true;
                    context.Fail("required claims missing");
                    return Task.CompletedTask;
                }

                context.Principal = verified.Identity.ToPrincipal(JwtBearerDefaults.AuthenticationScheme);
                return Task.CompletedTask;
            },
            OnAuthenticationFailed = context =>
            {
                context.HttpContext.Items[InvalidTokenItem] = true;
                return Task.CompletedTask;
            },
            OnChallenge = _ => Task.CompletedTask,
            OnForbidden = _ => Task.CompletedTask,
        };
    }

    /// <summary>The scheme that authenticates a request: the bearer token when an Authorization header is present, else the session cookie.</summary>
    public static string Select(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        return context.Request.Headers.Authorization.Count > 0 ? JwtBearerDefaults.AuthenticationScheme : SessionAuthenticationHandler.SchemeName;
    }

    /// <summary>Configures the policy scheme of the API.</summary>
    public static void ConfigureSelector(PolicySchemeOptions options)
    {
        ArgumentNullException.ThrowIfNull(options);
        options.ForwardDefaultSelector = Select;
    }
}
