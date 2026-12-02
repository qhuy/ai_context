using Api.Modules.Notes.Applications.Ports;
using Api.Modules.Notes.Domains;
using Api.Modules.Users.Applications.Shared;
using Api.SharedKernel;

namespace Api.Modules.Notes.Applications.UseCases;

/// <summary>Adds a note of the caller.</summary>
/// <param name="Issuer">Issuer of the caller.</param>
/// <param name="Subject">Subject of the caller.</param>
/// <param name="Title">Title, required.</param>
/// <param name="Body">Body, empty when absent.</param>
internal sealed record CreateNoteUseCaseCommand(string Issuer, string Subject, string? Title, string? Body);

/// <summary>The note created.</summary>
/// <param name="Note">The note.</param>
internal sealed record CreateNoteUseCaseResult(Note Note);

/// <summary>Handles <see cref="CreateNoteUseCaseCommand"/>: the input is checked before any write.</summary>
internal sealed class CreateNoteUseCaseHandler(INoteStore store, IAccountDirectory accounts)
{
    /// <summary>Runs the use case.</summary>
    public async Task<Result<CreateNoteUseCaseResult>> HandleAsync(CreateNoteUseCaseCommand command, CancellationToken cancellationToken)
    {
        var draft = Note.Draft(command.Title, command.Body);
        if (!draft.IsSuccess)
        {
            return draft.Error;
        }

        var owner = await accounts.OwnerIdAsync(command.Issuer, command.Subject, cancellationToken).ConfigureAwait(false);
        if (!owner.IsSuccess)
        {
            return owner.Error;
        }

        return new CreateNoteUseCaseResult(await store.CreateAsync(owner.Value, draft.Value, cancellationToken).ConfigureAwait(false));
    }
}
