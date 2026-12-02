using Api.Modules.Notes.Domains;
using Api.Platform.Paging;

namespace Api.Modules.Notes.Applications.Ports;

/// <summary>
/// A note as the queries read it (CQRS read side): a DTO filled by the store,
/// never the Note aggregate, which only the commands load.
/// </summary>
/// <param name="Id">Id.</param>
/// <param name="Title">Title.</param>
/// <param name="Body">Body.</param>
/// <param name="CreatedAt">Creation time (UTC).</param>
/// <param name="UpdatedAt">Last change (UTC).</param>
internal sealed record NoteView(Guid Id, string Title, string Body, DateTime CreatedAt, DateTime UpdatedAt);

/// <summary>Storage of notes, every operation scoped by owner; Infrastructures/PostgresNoteStore implements it.</summary>
internal interface INoteStore
{
    /// <summary>Inserts a note of <paramref name="owner"/>.</summary>
    Task<Note> CreateAsync(Guid owner, NoteDraft draft, CancellationToken cancellationToken);

    /// <summary>A note of <paramref name="owner"/>, read as a DTO (query side); another owner's note is null.</summary>
    Task<NoteView?> GetAsync(Guid owner, Guid id, CancellationToken cancellationToken);

    /// <summary>Up to Limit + 1 notes in the contract order, after the cursor of <paramref name="page"/>, in one query, read as DTOs.</summary>
    Task<IReadOnlyList<NoteView>> ListAsync(Guid owner, PageRequest page, CancellationToken cancellationToken);

    /// <summary>Changes a note of <paramref name="owner"/>; null when there is none.</summary>
    Task<Note?> UpdateAsync(Guid owner, Guid id, NoteChange change, CancellationToken cancellationToken);

    /// <summary>Removes a note of <paramref name="owner"/>; false when there is none.</summary>
    Task<bool> DeleteAsync(Guid owner, Guid id, CancellationToken cancellationToken);
}
