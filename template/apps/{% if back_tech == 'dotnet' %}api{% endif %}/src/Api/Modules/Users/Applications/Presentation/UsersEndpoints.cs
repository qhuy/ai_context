using System.Globalization;
using Api.Auth;
using Api.Modules.Users.Applications.UseCases;
using Api.Modules.Users.Domains;
using Api.Platform.Errors;
using Api.Platform.Web;

namespace Api.Modules.Users.Applications.Presentation;

/// <summary>The User schema of the contract, distinct from the domain type: changing the storage never changes the API.</summary>
/// <param name="Id">Account id.</param>
/// <param name="Issuer">Issuer of the identity.</param>
/// <param name="Subject">Subject of the identity.</param>
/// <param name="Roles">Roles of the caller, read from its token.</param>
/// <param name="CreatedAt">Creation time.</param>
public sealed record UserResponse(string Id, string Issuer, string Subject, IReadOnlyList<string> Roles, string CreatedAt)
{
    /// <summary>The answer of an account.</summary>
    internal static UserResponse Of(User user, IReadOnlyList<string> roles) =>
        new(user.Id.ToString("D"), user.Key.Issuer, user.Key.Subject, roles, user.CreatedAt.ToString("yyyy-MM-dd'T'HH:mm:ss.FFFFFFF'Z'", CultureInfo.InvariantCulture));
}

/// <summary>Routes of the account: GET and DELETE /v1/me, both for the role user.</summary>
public static class UsersEndpoints
{
    /// <summary>Registers the use cases and handlers of the module.</summary>
    public static void AddUseCases(IServiceCollection services)
    {
        services.AddScoped<RegisterUserUseCaseHandler>();
        services.AddScoped<DeleteUserUseCaseHandler>();
        services.AddScoped<GetMeHandler>();
        services.AddScoped<DeleteMeHandler>();
    }

    /// <summary>Declares the routes of the module.</summary>
    public static void Map(RouteTable routes)
    {
        ArgumentNullException.ThrowIfNull(routes);
        var user = Access.ForRole("user");
        routes.Add("GET", "/v1/me", user, (HttpContext context, GetMeHandler handler) => handler.HandleAsync(context));
        routes.Add("DELETE", "/v1/me", user, (HttpContext context, DeleteMeHandler handler) => handler.HandleAsync(context));
    }
}

/// <summary>GET /v1/me: the account of the caller, registered at its first request.</summary>
internal sealed class GetMeHandler(RegisterUserUseCaseHandler register)
{
    /// <summary>Handles the request.</summary>
    public async Task<IResult> HandleAsync(HttpContext context)
    {
        var caller = Identity.Of(context);
        var result = await register.HandleAsync(new RegisterUserUseCaseCommand(caller.Issuer, caller.Subject), context.RequestAborted).ConfigureAwait(false);
        return result.IsSuccess ? JsonResults.Ok(UserResponse.Of(result.Value.User, caller.Roles)) : Problems.From(result.Error);
    }
}

/// <summary>DELETE /v1/me: deletes the account of the caller and its data.</summary>
internal sealed class DeleteMeHandler(DeleteUserUseCaseHandler delete)
{
    /// <summary>Handles the request.</summary>
    public async Task<IResult> HandleAsync(HttpContext context)
    {
        var caller = Identity.Of(context);
        var result = await delete.HandleAsync(new DeleteUserUseCaseCommand(caller.Issuer, caller.Subject), context.RequestAborted).ConfigureAwait(false);
        return result.IsSuccess ? JsonResults.NoContent() : Problems.From(result.Error);
    }
}

/// <summary>The account shown by GET /auth/session (Auth.IAccountProfiles).</summary>
internal sealed class UserProfiles(RegisterUserUseCaseHandler register) : IAccountProfiles
{
    /// <inheritdoc/>
    public async Task<object> ProfileAsync(Identity identity, CancellationToken cancellationToken)
    {
        var result = await register.HandleAsync(new RegisterUserUseCaseCommand(identity.Issuer, identity.Subject), cancellationToken).ConfigureAwait(false);
        return result.IsSuccess
            ? UserResponse.Of(result.Value.User, identity.Roles)
            : throw new InvalidOperationException("the session carries no identity");
    }
}
