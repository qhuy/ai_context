using System.Security.Cryptography;
using Api.Platform.Database;
using Npgsql;

namespace Api.Tests.TestSupport;

/// <summary>
/// Gives each integration test its own PostgreSQL schema, migrated from
/// scratch and dropped at the end (DAT-2: real database, isolated,
/// replayable). The database is TEST_DATABASE_URL; without it the tests are
/// skipped, unless REQUIRE_DB=1 (set by `make test`) makes them fail.
/// </summary>
public sealed class TestDatabase : IAsyncDisposable
{
    private readonly string baseUrl;
    private readonly string schema;

    private TestDatabase(string baseUrl, string schema, string url, Database database)
    {
        this.baseUrl = baseUrl;
        this.schema = schema;
        Url = url;
        Database = database;
    }

    /// <summary>Gets the URL whose search_path is the schema of the test.</summary>
    public string Url { get; }

    /// <summary>Gets the pool on the schema of the test.</summary>
    public Database Database { get; }

    /// <summary>The TEST_DATABASE_URL, or a skip (a failure with REQUIRE_DB=1).</summary>
    public static string BaseUrl()
    {
        var url = Environment.GetEnvironmentVariable("TEST_DATABASE_URL");
        if (string.IsNullOrEmpty(url))
        {
            if (Environment.GetEnvironmentVariable("REQUIRE_DB") == "1")
            {
                Assert.Fail("TEST_DATABASE_URL is required (REQUIRE_DB=1): start the database with `make infra-db`");
            }

            Assert.Skip("TEST_DATABASE_URL not set: integration test skipped");
        }

        return url!;
    }

    /// <summary>A new migrated schema.</summary>
    public static async Task<TestDatabase> CreateAsync()
    {
        var baseUrl = BaseUrl();
        var schema = "test_" + Convert.ToHexStringLower(RandomNumberGenerator.GetBytes(6));
        await using (var admin = new Database(baseUrl, 1))
        await using (var connection = await admin.DataSource.OpenConnectionAsync())
        await using (var create = new NpgsqlCommand("CREATE SCHEMA " + schema, connection))
        {
            await create.ExecuteNonQueryAsync();
        }

        var url = baseUrl + (baseUrl.Contains('?', StringComparison.Ordinal) ? "&" : "?") + "search_path=" + schema;
        var database = new Database(url);
        await new Migrator(database.DataSource).ApplyAsync(CancellationToken.None);
        return new TestDatabase(baseUrl, schema, url, database);
    }

    /// <summary>Runs a statement on the schema of the test (assertions).</summary>
    public async Task<long> ScalarAsync(string sql)
    {
        await using var connection = await Database.DataSource.OpenConnectionAsync();
        await using var command = new NpgsqlCommand(sql, connection);
        return Convert.ToInt64(await command.ExecuteScalarAsync(), System.Globalization.CultureInfo.InvariantCulture);
    }

    /// <inheritdoc/>
    public async ValueTask DisposeAsync()
    {
        await Database.DisposeAsync();
        await using var admin = new Database(baseUrl, 1);
        await using var connection = await admin.DataSource.OpenConnectionAsync();
        await using var drop = new NpgsqlCommand("DROP SCHEMA " + schema + " CASCADE", connection);
        await drop.ExecuteNonQueryAsync();
    }
}
