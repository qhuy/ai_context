using System.Reflection;
using Npgsql;

namespace Api.Platform.Database;

/// <summary>
/// Versioned migrations (DAT-1): the SQL scripts of Migrations/, embedded in
/// the assembly at build time, applied in order by the migrate command, a
/// step separate from the start of the API. Each script runs in its own
/// transaction with its version; an advisory lock serialises two migrations
/// started at once. Applying them again does nothing.
/// </summary>
public sealed class Migrator(NpgsqlDataSource dataSource)
{
    private const long LockKey = 7_317_455_015_243_610_419;
    private const string CreateTable = "CREATE TABLE IF NOT EXISTS schema_migrations (version text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())";
    private const string Lock = "SELECT pg_advisory_lock(@key)";
    private const string Unlock = "SELECT pg_advisory_unlock(@key)";
    private const string Applied = "SELECT version FROM schema_migrations";
    private const string Record = "INSERT INTO schema_migrations (version) VALUES (@version)";

    /// <summary>Gets the embedded scripts, in version order: (version, SQL).</summary>
    public static IReadOnlyList<(string Version, string Sql)> Scripts()
    {
        var assembly = typeof(Migrator).Assembly;
        return [.. assembly.GetManifestResourceNames()
            .Where(n => n.StartsWith("Migrations/", StringComparison.Ordinal) && n.EndsWith(".sql", StringComparison.Ordinal))
            .Order(StringComparer.Ordinal)
            .Select(n => (Path.GetFileNameWithoutExtension(n), Read(assembly, n)))];
    }

    /// <summary>Applies the scripts not applied yet; returns their versions.</summary>
    public async Task<IReadOnlyList<string>> ApplyAsync(CancellationToken cancellationToken)
    {
        await using var connection = await dataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        await ExecuteAsync(connection, null, Lock, cancellationToken).ConfigureAwait(false);
        try
        {
            await ExecuteAsync(connection, null, CreateTable, cancellationToken).ConfigureAwait(false);
            var done = new HashSet<string>(StringComparer.Ordinal);
            await using (var read = new NpgsqlCommand(Applied, connection))
            await using (var reader = await read.ExecuteReaderAsync(cancellationToken).ConfigureAwait(false))
            {
                while (await reader.ReadAsync(cancellationToken).ConfigureAwait(false))
                {
                    done.Add(reader.GetString(0));
                }
            }

            var applied = new List<string>();
            foreach (var (version, sql) in Scripts().Where(s => !done.Contains(s.Version)))
            {
                await Database.InTransactionAsync(
                    connection,
                    async transaction =>
                    {
                        await ExecuteAsync(connection, transaction, sql, cancellationToken).ConfigureAwait(false);
                        await using var record = new NpgsqlCommand(Record, connection, transaction);
                        record.Parameters.AddWithValue("version", version);
                        return await record.ExecuteNonQueryAsync(cancellationToken).ConfigureAwait(false);
                    },
                    cancellationToken).ConfigureAwait(false);
                applied.Add(version);
            }

            return applied;
        }
        finally
        {
            await ExecuteAsync(connection, null, Unlock, CancellationToken.None).ConfigureAwait(false);
        }
    }

    private static async Task ExecuteAsync(NpgsqlConnection connection, NpgsqlTransaction? transaction, string sql, CancellationToken cancellationToken)
    {
        await using var command = new NpgsqlCommand(sql, connection, transaction);
        if (sql.Contains("@key", StringComparison.Ordinal))
        {
            command.Parameters.AddWithValue("key", LockKey);
        }

        await command.ExecuteNonQueryAsync(cancellationToken).ConfigureAwait(false);
    }

    private static string Read(Assembly assembly, string name)
    {
        using var stream = assembly.GetManifestResourceStream(name) ?? throw new InvalidOperationException("missing migration " + name);
        using var reader = new StreamReader(stream);
        return reader.ReadToEnd();
    }
}
