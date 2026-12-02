using Api.Modules.Notes.Applications.Ports;
using Api.Modules.Notes.Domains;
using Api.Modules.Users.Applications.Shared;
using Api.SharedKernel;

namespace Api.Modules.Notes.Applications.UseCases;

/// <summary>Removes a note of the caller.</summary>
/// <param name="Issuer">Issuer of the caller.</param>
/// <param name="Subject">Subject of the caller.</param>
/// <param name="Id">Id of the note, as given in the path.</param>
internal sealed record DeleteNoteUseCaseCommand(string Issuer, string Subject, string Id);

/// <summary>Handles <see cref="DeleteNoteUseCaseCommand"/>: another owner's note is not found.</summary>
internal sealed class DeleteNoteUseCaseHandler(INoteStore store, IAccountDirectory accounts)
{
    /// <summary>Runs the use case.</summary>
    public async Task<Result<Unit>> HandleAsync(DeleteNoteUseCaseCommand command, CancellationToken cancellationToken)
    {
        if (Note.ParseId(command.Id) is not { } id)
        {
            return Error.NotFound;
        }

        var owner = await accounts.OwnerIdAsync(command.Issuer, command.Subject, cancellationToken).ConfigureAwait(false);
        if (!owner.IsSuccess)
        {
            return owner.Error;
        }

        return await store.DeleteAsync(owner.Value, id, cancellationToken).ConfigureAwait(false) ? default(Unit) : Error.NotFound;
    }
}
