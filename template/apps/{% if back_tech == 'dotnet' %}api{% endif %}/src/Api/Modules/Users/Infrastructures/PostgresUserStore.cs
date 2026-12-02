using Api.Modules.Users.Applications.Ports;
using Api.Modules.Users.Domains;
using Dapper;

namespace Api.Modules.Users.Infrastructures;

/// <summary>Accounts in PostgreSQL (migration 0001_users), parameterised queries only (SEC-2).</summary>
internal sealed class PostgresUserStore(Platform.Database.Database database) : IUserStore
{
    // Registers the caller at its first valid request; returns the account of
    // the issuer and subject pair whether it was just created or already there.
    private const string Register = """
        WITH inserted AS (
            INSERT INTO users (issuer, subject)
            VALUES (@Issuer, @Subject)
            ON CONFLICT (issuer, subject) DO NOTHING
            RETURNING id, created_at
        )
        SELECT id AS Id, created_at AS CreatedAt FROM inserted
        UNION ALL
        SELECT id, created_at FROM users
        WHERE issuer = @Issuer AND subject = @Subject
        LIMIT 1
        """;

    // Deletes the account; its notes go with it (foreign key ON DELETE CASCADE).
    private const string Delete = "DELETE FROM users WHERE issuer = @Issuer AND subject = @Subject";

    /// <inheritdoc/>
    public async Task<User> RegisterAsync(AccountKey key, CancellationToken cancellationToken)
    {
        // Two first requests of one new user may race: the loser reads the winner's row on its second try.
        for (var attempt = 0; ; attempt++)
        {
            await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
            var row = await connection.QuerySingleOrDefaultAsync<Row>(new CommandDefinition(Register, new { key.Issuer, key.Subject }, cancellationToken: cancellationToken)).ConfigureAwait(false);
            if (row is not null)
            {
                return User.Restore(row.Id, key, row.CreatedAt);
            }

            if (attempt == 1)
            {
                throw new InvalidOperationException("account neither created nor found");
            }
        }
    }

    /// <inheritdoc/>
    public async Task DeleteAsync(AccountKey key, CancellationToken cancellationToken)
    {
        await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        await connection.ExecuteAsync(new CommandDefinition(Delete, new { key.Issuer, key.Subject }, cancellationToken: cancellationToken)).ConfigureAwait(false);
    }

    private sealed record Row(Guid Id, DateTime CreatedAt);
}
