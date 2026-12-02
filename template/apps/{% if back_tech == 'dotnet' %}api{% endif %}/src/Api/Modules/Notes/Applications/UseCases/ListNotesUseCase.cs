using Api.Modules.Notes.Applications.Ports;
using Api.Modules.Users.Applications.Shared;
using Api.Platform.Paging;
using Api.SharedKernel;

namespace Api.Modules.Notes.Applications.UseCases;

/// <summary>Lists one page of the notes of the caller, newest first.</summary>
/// <param name="Issuer">Issuer of the caller.</param>
/// <param name="Subject">Subject of the caller.</param>
/// <param name="Page">The page asked.</param>
internal sealed record ListNotesUseCaseQuery(string Issuer, string Subject, PageRequest Page);

/// <summary>One page of notes.</summary>
/// <param name="Page">The page and the cursor of the next one.</param>
internal sealed record ListNotesUseCaseResult(Page<NoteView> Page);

/// <summary>Handles <see cref="ListNotesUseCaseQuery"/>: one query for the page (PRF-2), cursor pagination.</summary>
internal sealed class ListNotesUseCaseHandler(INoteStore store, IAccountDirectory accounts)
{
    /// <summary>Runs the use case.</summary>
    public async Task<Result<ListNotesUseCaseResult>> HandleAsync(ListNotesUseCaseQuery query, CancellationToken cancellationToken)
    {
        var owner = await accounts.OwnerIdAsync(query.Issuer, query.Subject, cancellationToken).ConfigureAwait(false);
        if (!owner.IsSuccess)
        {
            return owner.Error;
        }

        var rows = await store.ListAsync(owner.Value, query.Page, cancellationToken).ConfigureAwait(false);
        return new ListNotesUseCaseResult(CursorPage.Next(rows, query.Page.Limit, n => new Cursor(n.CreatedAt, n.Id)));
    }
}
