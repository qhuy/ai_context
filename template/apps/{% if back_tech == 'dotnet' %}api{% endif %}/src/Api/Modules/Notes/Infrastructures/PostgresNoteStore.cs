using Api.Modules.Notes.Applications.Ports;
using Api.Modules.Notes.Domains;
using Api.Platform.Paging;
using Dapper;

namespace Api.Modules.Notes.Infrastructures;

/// <summary>
/// Notes in PostgreSQL (migration 0003_notes), parameterised queries only
/// (SEC-2). Every query is scoped by owner_id: another user's note is never
/// read, changed or deleted (AUT-3).
/// </summary>
internal sealed class PostgresNoteStore(Platform.Database.Database database) : INoteStore
{
    private const string Columns = "id AS Id, title AS Title, body AS Body, created_at AS CreatedAt, updated_at AS UpdatedAt";
    private const string Create = "INSERT INTO notes (owner_id, title, body) VALUES (@Owner, @Title, @Body) RETURNING " + Columns;
    private const string Get = "SELECT " + Columns + " FROM notes WHERE id = @Id AND owner_id = @Owner";

    // The first page, in the contract order (created_at then id, descending),
    // read on notes_owner_created_id_idx (PRF-2).
    private const string ListFirst = "SELECT " + Columns + " FROM notes WHERE owner_id = @Owner ORDER BY created_at DESC, id DESC LIMIT @Size";

    // The page after a cursor (keyset pagination: no OFFSET, same index).
    private const string ListAfter = "SELECT " + Columns + " FROM notes WHERE owner_id = @Owner AND (created_at, id) < (@AfterCreatedAt, @AfterId) "
        + "ORDER BY created_at DESC, id DESC LIMIT @Size";

    private const string Update = "UPDATE notes SET title = COALESCE(@Title, title), body = COALESCE(@Body, body), updated_at = now() "
        + "WHERE id = @Id AND owner_id = @Owner RETURNING " + Columns;

    private const string Delete = "DELETE FROM notes WHERE id = @Id AND owner_id = @Owner";

    /// <inheritdoc/>
    public async Task<Note> CreateAsync(Guid owner, NoteDraft draft, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(draft);
        await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        var row = await connection.QuerySingleAsync<Row>(new CommandDefinition(Create, new { Owner = owner, draft.Title, draft.Body }, cancellationToken: cancellationToken)).ConfigureAwait(false);
        return row.ToNote();
    }

    /// <inheritdoc/>
    public async Task<NoteView?> GetAsync(Guid owner, Guid id, CancellationToken cancellationToken)
    {
        await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        return await connection.QuerySingleOrDefaultAsync<NoteView>(new CommandDefinition(Get, new { Id = id, Owner = owner }, cancellationToken: cancellationToken)).ConfigureAwait(false);
    }

    /// <inheritdoc/>
    public async Task<IReadOnlyList<NoteView>> ListAsync(Guid owner, PageRequest page, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(page);
        await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        var size = page.Limit + 1; // the extra row tells whether a next page exists
        var command = page.After is { } after
            ? new CommandDefinition(ListAfter, new { Owner = owner, AfterCreatedAt = after.CreatedAt, AfterId = after.Id, Size = size }, cancellationToken: cancellationToken)
            : new CommandDefinition(ListFirst, new { Owner = owner, Size = size }, cancellationToken: cancellationToken);
        return [.. await connection.QueryAsync<NoteView>(command).ConfigureAwait(false)];
    }

    /// <inheritdoc/>
    public async Task<Note?> UpdateAsync(Guid owner, Guid id, NoteChange change, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(change);
        await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        var row = await connection.QuerySingleOrDefaultAsync<Row>(new CommandDefinition(Update, new { change.Title, change.Body, Id = id, Owner = owner }, cancellationToken: cancellationToken)).ConfigureAwait(false);
        return row?.ToNote();
    }

    /// <inheritdoc/>
    public async Task<bool> DeleteAsync(Guid owner, Guid id, CancellationToken cancellationToken)
    {
        await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        return await connection.ExecuteAsync(new CommandDefinition(Delete, new { Id = id, Owner = owner }, cancellationToken: cancellationToken)).ConfigureAwait(false) > 0;
    }

    private sealed record Row(Guid Id, string Title, string Body, DateTime CreatedAt, DateTime UpdatedAt)
    {
        public Note ToNote() => Note.Restore(Id, Title, Body, CreatedAt, UpdatedAt);
    }
}
