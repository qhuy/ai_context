using Api.Modules.Notes.Applications.Ports;
using Api.Modules.Notes.Domains;
using Api.Modules.Users.Applications.Shared;
using Api.SharedKernel;

namespace Api.Modules.Notes.Applications.UseCases;

/// <summary>Changes at least one field of a note of the caller.</summary>
/// <param name="Issuer">Issuer of the caller.</param>
/// <param name="Subject">Subject of the caller.</param>
/// <param name="Id">Id of the note, as given in the path.</param>
/// <param name="Title">New title, or null.</param>
/// <param name="Body">New body, or null.</param>
internal sealed record UpdateNoteUseCaseCommand(string Issuer, string Subject, string Id, string? Title, string? Body);

/// <summary>The note changed.</summary>
/// <param name="Note">The note.</param>
internal sealed record UpdateNoteUseCaseResult(Note Note);

/// <summary>Handles <see cref="UpdateNoteUseCaseCommand"/>.</summary>
internal sealed class UpdateNoteUseCaseHandler(INoteStore store, IAccountDirectory accounts)
{
    /// <summary>Runs the use case.</summary>
    public async Task<Result<UpdateNoteUseCaseResult>> HandleAsync(UpdateNoteUseCaseCommand command, CancellationToken cancellationToken)
    {
        var change = Note.Change(command.Title, command.Body);
        if (!change.IsSuccess)
        {
            return change.Error;
        }

        if (Note.ParseId(command.Id) is not { } id)
        {
            return Error.NotFound;
        }

        var owner = await accounts.OwnerIdAsync(command.Issuer, command.Subject, cancellationToken).ConfigureAwait(false);
        if (!owner.IsSuccess)
        {
            return owner.Error;
        }

        var note = await store.UpdateAsync(owner.Value, id, change.Value, cancellationToken).ConfigureAwait(false);
        return note is null ? Error.NotFound : new UpdateNoteUseCaseResult(note);
    }
}
