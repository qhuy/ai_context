using Api.Platform.Database;
using Dapper;

namespace Api.Auth;

/// <summary>A sign-in in progress, keyed by the hash of its state.</summary>
/// <param name="CodeVerifier">PKCE verifier.</param>
/// <param name="Nonce">nonce of the ID token.</param>
public sealed record LoginRequest(string CodeVerifier, string Nonce);

/// <summary>A web session, keyed by the hash of its cookie value. The refresh token of the provider stays here, on the server.</summary>
/// <param name="IdHash">SHA-256 of the cookie value.</param>
/// <param name="CsrfToken">CSRF token of the session.</param>
/// <param name="Identity">The caller.</param>
/// <param name="RefreshToken">Refresh token of the provider.</param>
/// <param name="AccessExpires">When the access token must be refreshed.</param>
/// <param name="Expires">Absolute end of the session.</param>
/// <param name="LastSeen">Last activity (idle lifetime).</param>
public sealed record Session(byte[] IdHash, string CsrfToken, Identity Identity, string RefreshToken, DateTimeOffset AccessExpires, DateTimeOffset Expires, DateTimeOffset LastSeen);

/// <summary>Outcome of a change made on a locked session.</summary>
public enum SessionChangeOutcome
{
    /// <summary>The session was changed and saved.</summary>
    Saved,

    /// <summary>The change ended the session, which was deleted.</summary>
    Ended,

    /// <summary>No live session has this hash.</summary>
    NotFound,
}

/// <summary>Storage of sign-ins in progress and web sessions (PRF-5: nothing in memory).</summary>
public interface ISessionStore
{
    /// <summary>Stores a sign-in in progress, after removing the expired ones.</summary>
    Task SaveLoginAsync(byte[] stateHash, LoginRequest request, DateTimeOffset expires, CancellationToken cancellationToken);

    /// <summary>Reads and deletes a sign-in in progress; null when unknown or expired.</summary>
    Task<LoginRequest?> TakeLoginAsync(byte[] stateHash, CancellationToken cancellationToken);

    /// <summary>Stores a new session, after removing the expired ones.</summary>
    Task CreateSessionAsync(Session session, CancellationToken cancellationToken);

    /// <summary>Reads a session, expired or not (WebSessions decides whether it is still live); null when there is none.</summary>
    Task<Session?> SessionAsync(byte[] idHash, CancellationToken cancellationToken);

    /// <summary>
    /// Runs <paramref name="change"/> on the locked session (refresh, sign-out)
    /// and saves its result; a null result ends and deletes the session.
    /// Concurrent requests of one session wait instead of spending its refresh token twice.
    /// </summary>
    Task<(SessionChangeOutcome Outcome, Session? Session)> ChangeSessionAsync(byte[] idHash, Func<Session, Task<Session?>> change, CancellationToken cancellationToken);

    /// <summary>Records the last activity of a session.</summary>
    Task TouchSessionAsync(byte[] idHash, DateTimeOffset at, CancellationToken cancellationToken);

    /// <summary>Removes a session.</summary>
    Task DeleteSessionAsync(byte[] idHash, CancellationToken cancellationToken);
}

/// <summary>The session store on PostgreSQL (migration 0002_web_sessions): a restart of the back never ends a session (PRF-5).</summary>
public sealed class PostgresSessionStore(Database database) : ISessionStore
{
    private const string DeleteExpiredLogins = "DELETE FROM login_requests WHERE expires_at < now()";
    private const string InsertLogin = "INSERT INTO login_requests (state_hash, code_verifier, nonce, expires_at) VALUES (@StateHash, @CodeVerifier, @Nonce, @ExpiresAt)";
    private const string TakeLogin = "DELETE FROM login_requests WHERE state_hash = @StateHash AND expires_at > now() RETURNING code_verifier AS CodeVerifier, nonce AS Nonce";
    private const string DeleteExpiredSessions = "DELETE FROM web_sessions WHERE expires_at < now()";
    private const string InsertSession = "INSERT INTO web_sessions (id_hash, csrf_token, issuer, subject, roles, refresh_token, access_expires_at, expires_at, last_seen_at) "
        + "VALUES (@IdHash, @CsrfToken, @Issuer, @Subject, @Roles, @RefreshToken, @AccessExpiresAt, @ExpiresAt, @LastSeenAt)";
    private const string Columns = "id_hash AS IdHash, csrf_token AS CsrfToken, issuer AS Issuer, subject AS Subject, roles AS Roles, refresh_token AS RefreshToken, "
        + "access_expires_at AS AccessExpiresAt, expires_at AS ExpiresAt, last_seen_at AS LastSeenAt";
    private const string GetSession = "SELECT " + Columns + " FROM web_sessions WHERE id_hash = @IdHash";
    private const string LockSession = "SELECT " + Columns + " FROM web_sessions WHERE id_hash = @IdHash AND expires_at > now() FOR UPDATE";
    private const string UpdateTokens = "UPDATE web_sessions SET roles = @Roles, refresh_token = @RefreshToken, access_expires_at = @AccessExpiresAt WHERE id_hash = @IdHash";
    private const string Touch = "UPDATE web_sessions SET last_seen_at = GREATEST(last_seen_at, @LastSeenAt) WHERE id_hash = @IdHash";
    private const string Delete = "DELETE FROM web_sessions WHERE id_hash = @IdHash";

    /// <inheritdoc/>
    public async Task SaveLoginAsync(byte[] stateHash, LoginRequest request, DateTimeOffset expires, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(request);
        await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        await connection.ExecuteAsync(new CommandDefinition(DeleteExpiredLogins, cancellationToken: cancellationToken)).ConfigureAwait(false);
        await connection.ExecuteAsync(new CommandDefinition(InsertLogin, new { StateHash = stateHash, request.CodeVerifier, request.Nonce, ExpiresAt = expires.UtcDateTime }, cancellationToken: cancellationToken)).ConfigureAwait(false);
    }

    /// <inheritdoc/>
    public async Task<LoginRequest?> TakeLoginAsync(byte[] stateHash, CancellationToken cancellationToken)
    {
        await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        var row = await connection.QuerySingleOrDefaultAsync<LoginRow>(new CommandDefinition(TakeLogin, new { StateHash = stateHash }, cancellationToken: cancellationToken)).ConfigureAwait(false);
        return row is null ? null : new LoginRequest(row.CodeVerifier, row.Nonce);
    }

    /// <inheritdoc/>
    public async Task CreateSessionAsync(Session session, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(session);
        await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        await connection.ExecuteAsync(new CommandDefinition(DeleteExpiredSessions, cancellationToken: cancellationToken)).ConfigureAwait(false);
        await connection.ExecuteAsync(new CommandDefinition(InsertSession, new
        {
            session.IdHash,
            session.CsrfToken,
            session.Identity.Issuer,
            session.Identity.Subject,
            Roles = session.Identity.Roles.ToArray(),
            session.RefreshToken,
            AccessExpiresAt = session.AccessExpires.UtcDateTime,
            ExpiresAt = session.Expires.UtcDateTime,
            LastSeenAt = session.LastSeen.UtcDateTime,
        }, cancellationToken: cancellationToken)).ConfigureAwait(false);
    }

    /// <inheritdoc/>
    public async Task<Session?> SessionAsync(byte[] idHash, CancellationToken cancellationToken)
    {
        await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        var row = await connection.QuerySingleOrDefaultAsync<SessionRow>(new CommandDefinition(GetSession, new { IdHash = idHash }, cancellationToken: cancellationToken)).ConfigureAwait(false);
        return row?.ToSession();
    }

    /// <inheritdoc/>
    public Task<(SessionChangeOutcome Outcome, Session? Session)> ChangeSessionAsync(byte[] idHash, Func<Session, Task<Session?>> change, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(change);
        return database.InTransactionAsync<(SessionChangeOutcome, Session?)>(
            async (connection, transaction) =>
            {
                var row = await connection.QuerySingleOrDefaultAsync<SessionRow>(new CommandDefinition(LockSession, new { IdHash = idHash }, transaction, cancellationToken: cancellationToken)).ConfigureAwait(false);
                if (row is null)
                {
                    return (SessionChangeOutcome.NotFound, null);
                }

                var next = await change(row.ToSession()).ConfigureAwait(false);
                if (next is null)
                {
                    await connection.ExecuteAsync(new CommandDefinition(Delete, new { IdHash = idHash }, transaction, cancellationToken: cancellationToken)).ConfigureAwait(false);
                    return (SessionChangeOutcome.Ended, null);
                }

                await connection.ExecuteAsync(new CommandDefinition(UpdateTokens, new
                {
                    IdHash = idHash,
                    Roles = next.Identity.Roles.ToArray(),
                    next.RefreshToken,
                    AccessExpiresAt = next.AccessExpires.UtcDateTime,
                }, transaction, cancellationToken: cancellationToken)).ConfigureAwait(false);
                return (SessionChangeOutcome.Saved, next);
            },
            cancellationToken);
    }

    /// <inheritdoc/>
    public async Task TouchSessionAsync(byte[] idHash, DateTimeOffset at, CancellationToken cancellationToken)
    {
        await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        await connection.ExecuteAsync(new CommandDefinition(Touch, new { IdHash = idHash, LastSeenAt = at.UtcDateTime }, cancellationToken: cancellationToken)).ConfigureAwait(false);
    }

    /// <inheritdoc/>
    public async Task DeleteSessionAsync(byte[] idHash, CancellationToken cancellationToken)
    {
        await using var connection = await database.DataSource.OpenConnectionAsync(cancellationToken).ConfigureAwait(false);
        await connection.ExecuteAsync(new CommandDefinition(Delete, new { IdHash = idHash }, cancellationToken: cancellationToken)).ConfigureAwait(false);
    }

    private sealed record LoginRow(string CodeVerifier, string Nonce);

    private sealed class SessionRow
    {
        public byte[] IdHash { get; init; } = [];

        public string CsrfToken { get; init; } = string.Empty;

        public string Issuer { get; init; } = string.Empty;

        public string Subject { get; init; } = string.Empty;

        public string[] Roles { get; init; } = [];

        public string RefreshToken { get; init; } = string.Empty;

        public DateTime AccessExpiresAt { get; init; }

        public DateTime ExpiresAt { get; init; }

        public DateTime LastSeenAt { get; init; }

        public Session ToSession() => new(IdHash, CsrfToken, new Identity(Issuer, Subject, Roles, true), RefreshToken,
            Utc(AccessExpiresAt), Utc(ExpiresAt), Utc(LastSeenAt));

        private static DateTimeOffset Utc(DateTime t) => new(DateTime.SpecifyKind(t, DateTimeKind.Utc));
    }
}
