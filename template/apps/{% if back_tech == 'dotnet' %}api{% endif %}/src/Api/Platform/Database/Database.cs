using System.Data;
using System.Globalization;
using System.Net.Sockets;
using Npgsql;

namespace Api.Platform.Database;

/// <summary>
/// The PostgreSQL pool of the back, its single transaction helper and the
/// classification of driver failures. Expected outcomes (no row) are returned
/// by the stores; a database that cannot be reached is an infrastructure
/// failure, thrown and answered 503 by the recovery middleware.
/// </summary>
public sealed class Database : IAsyncDisposable
{
    /// <summary>Initializes a new instance of the <see cref="Database"/> class.</summary>
    /// <param name="url">postgres:// URL; never echoed (it holds the password).</param>
    /// <param name="maxConnections">Pool size, unless the URL sets pool_max_conns.</param>
    /// <param name="queryLog">Receives the events of the driver, one per query (tests count the queries of a call, PRF-2); null in production.</param>
    public Database(string url, int maxConnections = 10, Microsoft.Extensions.Logging.ILoggerFactory? queryLog = null)
    {
        var builder = new NpgsqlDataSourceBuilder(DatabaseUrl.ToConnectionString(url, maxConnections));
        if (queryLog is not null)
        {
            builder.UseLoggerFactory(queryLog);
        }

        DataSource = builder.Build();
    }

    /// <summary>Gets the pool. Opening it never connects: the back starts with the database down, /readyz reports it.</summary>
    public NpgsqlDataSource DataSource { get; }

    /// <summary>Tells whether the database answers within one second.</summary>
    public async Task<bool> PingAsync(CancellationToken cancellationToken)
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        timeout.CancelAfter(TimeSpan.FromSeconds(1));
        try
        {
            await using var connection = await DataSource.OpenConnectionAsync(timeout.Token).ConfigureAwait(false);
            await using var command = new NpgsqlCommand(PingSql, connection);
            await command.ExecuteScalarAsync(timeout.Token).ConfigureAwait(false);
            return true;
        }
        catch (Exception e) when (IsUnavailable(e) || e is OperationCanceledException)
        {
            return false;
        }
    }

    /// <summary>
    /// Runs <paramref name="work"/> in one transaction, committed when it returns
    /// and rolled back when it throws. It is the only way the back opens a transaction.
    /// </summary>
    public async Task<T> InTransactionAsync<T>(Func<NpgsqlConnection, NpgsqlTransaction, Task<T>> work, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(work);
        await using var connection = await DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        return await InTransactionAsync(connection, transaction => work(connection, transaction), cancellationToken).ConfigureAwait(false);
    }

    /// <summary>The same, on a connection already open (the migrator keeps its advisory lock on one connection).</summary>
    public static async Task<T> InTransactionAsync<T>(NpgsqlConnection connection, Func<NpgsqlTransaction, Task<T>> work, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(connection);
        ArgumentNullException.ThrowIfNull(work);
        await using var transaction = await connection.BeginTransactionAsync(IsolationLevel.ReadCommitted, cancellationToken).ConfigureAwait(false);
        var result = await work(transaction).ConfigureAwait(false);
        await transaction.CommitAsync(cancellationToken).ConfigureAwait(false);
        return result;
    }

    /// <summary>Tells whether <paramref name="error"/> means that the database cannot be reached.</summary>
    public static bool IsUnavailable(Exception error) => error switch
    {
        NpgsqlException { InnerException: SocketException or TimeoutException or IOException } => true,
        NpgsqlException { SqlState: null, IsTransient: true } => true,
        PostgresException { SqlState: "57P01" or "57P02" or "57P03" or "53300" } => true, // shutdown, crash, cannot connect now, too many connections
        SocketException or TimeoutException => true,
        _ => error.InnerException is not null && IsUnavailable(error.InnerException),
    };

    /// <inheritdoc/>
    public ValueTask DisposeAsync() => DataSource.DisposeAsync();

    private const string PingSql = "SELECT 1";
}

/// <summary>Translates a postgres:// URL into an Npgsql connection string.</summary>
public static class DatabaseUrl
{
    /// <summary>
    /// Connection string of <paramref name="url"/>: user, password, host, port,
    /// database, and the query parameters sslmode, connect_timeout, search_path,
    /// application_name and pool_max_conns. Any other parameter is refused.
    /// </summary>
    public static string ToConnectionString(string url, int maxConnections)
    {
        if (!Uri.TryCreate(url, UriKind.Absolute, out var uri) || uri.Scheme is not ("postgres" or "postgresql"))
        {
            throw new ArgumentException("DATABASE_URL cannot be parsed", nameof(url));
        }

        var builder = new NpgsqlConnectionStringBuilder
        {
            Host = uri.Host.Trim('[', ']'),
            Port = uri.IsDefaultPort || uri.Port < 0 ? 5432 : uri.Port,
            Database = Uri.UnescapeDataString(uri.AbsolutePath.TrimStart('/')),
            MaxPoolSize = maxConnections,
            Timeout = 3,
            ConnectionIdleLifetime = 300,
        };
        var userInfo = uri.UserInfo.Split(':', 2);
        if (userInfo[0].Length > 0)
        {
            builder.Username = Uri.UnescapeDataString(userInfo[0]);
        }

        if (userInfo.Length == 2)
        {
            builder.Password = Uri.UnescapeDataString(userInfo[1]);
        }

        foreach (var pair in uri.Query.TrimStart('?').Split('&', StringSplitOptions.RemoveEmptyEntries))
        {
            var kv = pair.Split('=', 2);
            var name = Uri.UnescapeDataString(kv[0]);
            var value = kv.Length == 2 ? Uri.UnescapeDataString(kv[1].Replace('+', ' ')) : string.Empty;
            switch (name)
            {
                case "sslmode":
                    builder.SslMode = value switch
                    {
                        "disable" => SslMode.Disable,
                        "allow" => SslMode.Allow,
                        "prefer" => SslMode.Prefer,
                        "require" => SslMode.Require,
                        "verify-ca" => SslMode.VerifyCA,
                        "verify-full" => SslMode.VerifyFull,
                        _ => throw new ArgumentException("DATABASE_URL: unknown sslmode", nameof(url)),
                    };
                    break;
                case "connect_timeout":
                    builder.Timeout = Number(name, value);
                    break;
                case "search_path":
                    builder.SearchPath = value;
                    break;
                case "application_name":
                    builder.ApplicationName = value;
                    break;
                case "pool_max_conns":
                    builder.MaxPoolSize = Number(name, value);
                    break;
                default:
                    throw new ArgumentException("DATABASE_URL: unsupported parameter " + name, nameof(url));
            }
        }

        return builder.ConnectionString;
    }

    private static int Number(string name, string value) =>
        int.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out var n) && n is >= 1 and <= 1000
            ? n
            : throw new ArgumentException($"DATABASE_URL: {name} must be a number between 1 and 1000", nameof(value));
}
