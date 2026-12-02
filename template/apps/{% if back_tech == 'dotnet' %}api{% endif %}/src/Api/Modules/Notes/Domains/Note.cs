using Api.SharedKernel;

namespace Api.Modules.Notes.Domains;

/// <summary>
/// A note of the example module (D8, ARC-4): the model of a module that
/// crosses every layer, scoped to its owner. `make remove-example` removes
/// it; README.md copies it into a new module.
/// </summary>
internal sealed class Note
{
    /// <summary>Longest title (contract: NoteCreate, NoteUpdate).</summary>
    public const int MaxTitle = 200;

    /// <summary>Longest body.</summary>
    public const int MaxBody = 10_000;

    private Note(Guid id, string title, string body, DateTime createdAt, DateTime updatedAt)
    {
        Id = id;
        Title = title;
        Body = body;
        CreatedAt = createdAt;
        UpdatedAt = updatedAt;
    }

    /// <summary>Gets the id.</summary>
    public Guid Id { get; }

    /// <summary>Gets the title.</summary>
    public string Title { get; }

    /// <summary>Gets the body.</summary>
    public string Body { get; }

    /// <summary>Gets the creation time (UTC).</summary>
    public DateTime CreatedAt { get; }

    /// <summary>Gets the last change (UTC).</summary>
    public DateTime UpdatedAt { get; }

    /// <summary>A new note: a title of 1 to 200 characters, a body of at most 10 000 (empty when absent).</summary>
    public static Result<NoteDraft> Draft(string? title, string? body)
    {
        var errors = new List<FieldError>(TextRules.Length("title", title, 1, MaxTitle));
        if (title is null)
        {
            errors.Add(new FieldError("title", "required"));
        }

        errors.AddRange(TextRules.Length("body", body, 0, MaxBody));
        return errors.Count > 0 ? Error.Invalid(errors) : new NoteDraft(title!, body ?? string.Empty);
    }

    /// <summary>A change of at least one field, each within its bounds.</summary>
    public static Result<NoteChange> Change(string? title, string? body)
    {
        var errors = new List<FieldError>(TextRules.Length("title", title, 1, MaxTitle));
        errors.AddRange(TextRules.Length("body", body, 0, MaxBody));
        if (title is null && body is null)
        {
            errors.Add(new FieldError(string.Empty, "at least one of title and body"));
        }

        return errors.Count > 0 ? Error.Invalid(errors) : new NoteChange(title, body);
    }

    /// <summary>The id of a note given in a path: a canonical 8-4-4-4-12 UUID, else null (not found).</summary>
    public static Guid? ParseId(string? id) => id is { Length: 36 } && Guid.TryParseExact(id, "D", out var parsed) ? parsed : null;

    /// <summary>Restores a note read from the store.</summary>
    public static Note Restore(Guid id, string title, string body, DateTime createdAt, DateTime updatedAt) =>
        new(id, title, body, DateTime.SpecifyKind(createdAt, DateTimeKind.Utc), DateTime.SpecifyKind(updatedAt, DateTimeKind.Utc));

}

/// <summary>A valid new note.</summary>
/// <param name="Title">Title.</param>
/// <param name="Body">Body.</param>
internal sealed record NoteDraft(string Title, string Body);

/// <summary>A valid change; null leaves a field as it is.</summary>
/// <param name="Title">New title.</param>
/// <param name="Body">New body.</param>
internal sealed record NoteChange(string? Title, string? Body);
