using Api.Modules.Notes.Applications.Ports;
using Api.Modules.Notes.Domains;
using Api.Modules.Users.Applications.Shared;
using Api.SharedKernel;

namespace Api.Modules.Notes.Applications.UseCases;

/// <summary>Reads a note of the caller.</summary>
/// <param name="Issuer">Issuer of the caller.</param>
/// <param name="Subject">Subject of the caller.</param>
/// <param name="Id">Id of the note, as given in the path.</param>
internal sealed record GetNoteUseCaseQuery(string Issuer, string Subject, string Id);

/// <summary>The note read, as a DTO.</summary>
/// <param name="Note">The note.</param>
internal sealed record GetNoteUseCaseResult(NoteView Note);

/// <summary>Handles <see cref="GetNoteUseCaseQuery"/>: another owner's note is not found.</summary>
internal sealed class GetNoteUseCaseHandler(INoteStore store, IAccountDirectory accounts)
{
    /// <summary>Runs the use case.</summary>
    public async Task<Result<GetNoteUseCaseResult>> HandleAsync(GetNoteUseCaseQuery query, CancellationToken cancellationToken)
    {
        if (Note.ParseId(query.Id) is not { } id)
        {
            return Error.NotFound;
        }

        var owner = await accounts.OwnerIdAsync(query.Issuer, query.Subject, cancellationToken).ConfigureAwait(false);
        if (!owner.IsSuccess)
        {
            return owner.Error;
        }

        var note = await store.GetAsync(owner.Value, id, cancellationToken).ConfigureAwait(false);
        return note is null ? Error.NotFound : new GetNoteUseCaseResult(note);
    }
}
