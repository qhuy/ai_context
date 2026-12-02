using System.Net.Sockets;
using Api.Platform.Database;
using Api.Platform.Logging;
using Api.Tests.TestSupport;
using Microsoft.Extensions.Logging;
using Npgsql;

namespace Api.Tests.Platform;

public sealed class DatabaseTests
{
    [Fact]
    public void TranslatesTheUrl()
    {
        var c = new NpgsqlConnectionStringBuilder(DatabaseUrl.ToConnectionString(
            "postgres://app:p%40ss@db.example:6543/app%20db?sslmode=require&connect_timeout=2&search_path=s1&application_name=api&pool_max_conns=4", 10));
        Assert.Equal("app", c.Username);
        Assert.Equal("p@ss", c.Password);
        Assert.Equal("db.example", c.Host);
        Assert.Equal(6543, c.Port);
        Assert.Equal("app db", c.Database);
        Assert.Equal(SslMode.Require, c.SslMode);
        Assert.Equal(2, c.Timeout);
        Assert.Equal("s1", c.SearchPath);
        Assert.Equal("api", c.ApplicationName);
        Assert.Equal(4, c.MaxPoolSize);
        Assert.Equal(5432, new NpgsqlConnectionStringBuilder(DatabaseUrl.ToConnectionString("postgresql://localhost/app", 3)).Port);
    }

    [Theory]
    [InlineData("mysql://localhost/app")]
    [InlineData("postgres://localhost/app?sslmode=maybe")]
    [InlineData("postgres://localhost/app?connect_timeout=soon")]
    [InlineData("postgres://localhost/app?pool_max_conns=-1")]
    [InlineData("postgres://localhost/app?options=-c%20x")]
    public void RefusesWhatItCannotTranslate(string url)
    {
        var e = Assert.Throws<ArgumentException>(() => DatabaseUrl.ToConnectionString(url, 1));
        Assert.DoesNotContain("localhost", e.Message, StringComparison.Ordinal);
    }

    [Fact]
    public void ClassifiesUnreachableDatabases()
    {
        Assert.True(Database.IsUnavailable(new NpgsqlException("x", new SocketException())));
        Assert.True(Database.IsUnavailable(new TimeoutException()));
        Assert.True(Database.IsUnavailable(new InvalidOperationException("wrapped", new SocketException())));
        Assert.False(Database.IsUnavailable(new InvalidOperationException("bug")));
    }

    [Fact]
    public async Task PingTellsWhetherTheDatabaseAnswers()
    {
        await using var down = new Database("postgres://app:x@127.0.0.1:1/app?connect_timeout=1");
        Assert.False(await down.PingAsync(CancellationToken.None));
        await using var db = await TestDatabase.CreateAsync();
        Assert.True(await db.Database.PingAsync(CancellationToken.None));
    }

    [Fact]
    public async Task TransactionCommitsOrRollsBack()
    {
        await using var db = await TestDatabase.CreateAsync();
        await db.Database.InTransactionAsync(async (c, t) =>
        {
            await using var insert = new NpgsqlCommand("INSERT INTO users (issuer, subject) VALUES ('i', 'kept')", c, t);
            return await insert.ExecuteNonQueryAsync();
        }, CancellationToken.None);
        await Assert.ThrowsAsync<InvalidOperationException>(() => db.Database.InTransactionAsync<int>(async (c, t) =>
        {
            await using var insert = new NpgsqlCommand("INSERT INTO users (issuer, subject) VALUES ('i', 'lost')", c, t);
            await insert.ExecuteNonQueryAsync();
            throw new InvalidOperationException("rolled back");
        }, CancellationToken.None));
        Assert.Equal(1, await db.ScalarAsync("SELECT count(*) FROM users"));
    }

    [Fact]
    public async Task MigrationsAreVersionedAndReplayable()
    {
        var versions = Migrator.Scripts().Select(s => s.Version).ToList();
        Assert.Equal(["0001_users", "0002_web_sessions"], versions.Take(2));
        Assert.Equal(versions.Order(StringComparer.Ordinal), versions);
        await using var db = await TestDatabase.CreateAsync();
        Assert.Empty(await new Migrator(db.Database.DataSource).ApplyAsync(CancellationToken.None));
        Assert.Equal(Migrator.Scripts().Count, await db.ScalarAsync("SELECT count(*) FROM schema_migrations"));
    }

    [Fact]
    public async Task MigrateCommandLogsWhatItApplied()
    {
        await using var db = await TestDatabase.CreateAsync();
        var output = new StringWriter();
        var config = Api.Platform.Configuration.AppConfig.LoadMigration(n => n == "DATABASE_URL" ? db.Url : null);
        var applied = await Program.MigrateAsync(config, Log.Standalone(output, "info"), CancellationToken.None);
        Assert.Empty(applied);
        Assert.Contains("\"count\":0", output.ToString(), StringComparison.Ordinal);
    }

    [Fact]
    public async Task LogEventsKeepTheRequestIdInsideATransaction()
    {
        await using var db = await TestDatabase.CreateAsync();
        var output = new StringWriter();
        var scopes = new LoggerExternalScopeProvider();
        using (scopes.Push(new RequestScope("req-tx")))
        {
            await db.Database.InTransactionAsync(async (c, t) =>
            {
                await using var select = new NpgsqlCommand("SELECT 1", c, t);
                await select.ExecuteScalarAsync();
                output.Write(JsonLogFormatter.Format(DateTimeOffset.UtcNow, LogLevel.Information, "inside", null, null, scopes));
                return 0;
            }, CancellationToken.None);
        }

        Assert.Contains("\"request_id\":\"req-tx\"", output.ToString(), StringComparison.Ordinal);
    }
}
