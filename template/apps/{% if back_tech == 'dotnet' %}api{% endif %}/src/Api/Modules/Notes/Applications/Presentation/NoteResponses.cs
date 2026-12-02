using System.Globalization;
using Api.Modules.Notes.Applications.Ports;
using Api.Modules.Notes.Domains;

namespace Api.Modules.Notes.Applications.Presentation;

/// <summary>The Note schema of the contract, distinct from the domain type.</summary>
/// <param name="Id">Id.</param>
/// <param name="Title">Title.</param>
/// <param name="Body">Body.</param>
/// <param name="CreatedAt">Creation time.</param>
/// <param name="UpdatedAt">Last change.</param>
public sealed record NoteResponse(string Id, string Title, string Body, string CreatedAt, string UpdatedAt)
{
    private const string TimeFormat = "yyyy-MM-dd'T'HH:mm:ss.FFFFFFF'Z'";

    /// <summary>The answer of a note.</summary>
    internal static NoteResponse Of(Note note) => Of(note.Id, note.Title, note.Body, note.CreatedAt, note.UpdatedAt);

    /// <summary>The answer of a note read by a query.</summary>
    internal static NoteResponse Of(NoteView note) => Of(note.Id, note.Title, note.Body, note.CreatedAt, note.UpdatedAt);

    private static NoteResponse Of(Guid id, string title, string body, DateTime createdAt, DateTime updatedAt) => new(id.ToString("D"), title, body,
        createdAt.ToString(TimeFormat, CultureInfo.InvariantCulture), updatedAt.ToString(TimeFormat, CultureInfo.InvariantCulture));
}

/// <summary>The NotePage schema: one page and the cursor of the next one (null on the last page).</summary>
/// <param name="Items">Notes of the page.</param>
/// <param name="NextCursor">Cursor of the next page.</param>
public sealed record NotePageResponse(IReadOnlyList<NoteResponse> Items, string? NextCursor);

/// <summary>Input of POST /v1/notes, read strictly at the boundary.</summary>
/// <param name="Title">Title.</param>
/// <param name="Body">Body.</param>
public sealed record CreateNoteRequest(string? Title, string? Body);

/// <summary>Input of PATCH /v1/notes/{id}.</summary>
/// <param name="Title">New title.</param>
/// <param name="Body">New body.</param>
public sealed record UpdateNoteRequest(string? Title, string? Body);
