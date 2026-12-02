using Api.Modules.Users.Applications.Ports;
using Api.Modules.Users.Domains;
using Api.SharedKernel;

namespace Api.Modules.Users.Applications.UseCases;

/// <summary>Deletes the account of the caller and all its data (PRV-1).</summary>
/// <param name="Issuer">Issuer of the token.</param>
/// <param name="Subject">Subject of the token.</param>
internal sealed record DeleteUserUseCaseCommand(string Issuer, string Subject);

/// <summary>Handles <see cref="DeleteUserUseCaseCommand"/>.</summary>
internal sealed class DeleteUserUseCaseHandler(IUserStore store)
{
    /// <summary>Runs the use case.</summary>
    public async Task<Result<Unit>> HandleAsync(DeleteUserUseCaseCommand command, CancellationToken cancellationToken)
    {
        var key = AccountKey.Create(command.Issuer, command.Subject);
        if (!key.IsSuccess)
        {
            return key.Error;
        }

        await store.DeleteAsync(key.Value, cancellationToken).ConfigureAwait(false);
        return default(Unit);
    }
}
