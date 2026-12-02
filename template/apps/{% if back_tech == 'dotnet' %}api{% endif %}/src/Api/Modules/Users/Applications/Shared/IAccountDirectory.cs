using Api.Modules.Users.Applications.UseCases;
using Api.SharedKernel;

namespace Api.Modules.Users.Applications.Shared;

/// <summary>
/// Public contract of the users module for the other modules: the account id
/// of a caller, for the modules whose data belongs to an account. A module
/// never reaches the use cases or the tables of another one.
/// </summary>
public interface IAccountDirectory
{
    /// <summary>The account id of the caller, registered at its first request.</summary>
    Task<Result<Guid>> OwnerIdAsync(string issuer, string subject, CancellationToken cancellationToken);
}

/// <summary>The account directory, on the use case that registers accounts.</summary>
internal sealed class AccountDirectory(RegisterUserUseCaseHandler register) : IAccountDirectory
{
    /// <inheritdoc/>
    public async Task<Result<Guid>> OwnerIdAsync(string issuer, string subject, CancellationToken cancellationToken)
    {
        var account = await register.HandleAsync(new RegisterUserUseCaseCommand(issuer, subject), cancellationToken).ConfigureAwait(false);
        return account.IsSuccess ? account.Value.User.Id : account.Error;
    }
}
