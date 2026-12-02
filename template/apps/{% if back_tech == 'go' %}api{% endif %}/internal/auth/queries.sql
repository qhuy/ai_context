-- Queries of the web session, compiled by sqlc (parameterised, SEC-2).

-- name: CreateLoginRequest :exec
INSERT INTO login_requests (state_hash, code_verifier, nonce, expires_at)
VALUES ($1, $2, $3, $4);

-- name: DeleteExpiredLoginRequests :exec
DELETE FROM login_requests WHERE expires_at < now();

-- name: TakeLoginRequest :one
-- A sign-in state is used once: it is deleted as it is read.
DELETE FROM login_requests
WHERE state_hash = $1 AND expires_at > now()
RETURNING code_verifier, nonce;

-- name: CreateSession :exec
INSERT INTO web_sessions (id_hash, csrf_token, issuer, subject, roles, refresh_token, access_expires_at, expires_at, last_seen_at)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9);

-- name: GetSession :one
-- Expired or not: Sessions.FromRequest decides, and deletes an ended session.
SELECT id_hash, csrf_token, issuer, subject, roles, refresh_token, access_expires_at, expires_at, last_seen_at
FROM web_sessions
WHERE id_hash = $1;

-- name: LockSession :one
-- Taken in a transaction before a refresh: concurrent requests of one session
-- never spend its refresh token twice.
SELECT id_hash, csrf_token, issuer, subject, roles, refresh_token, access_expires_at, expires_at, last_seen_at
FROM web_sessions
WHERE id_hash = $1 AND expires_at > now()
FOR UPDATE;

-- name: UpdateSessionTokens :exec
UPDATE web_sessions
SET roles = $2, refresh_token = $3, access_expires_at = $4
WHERE id_hash = $1;

-- name: TouchSession :exec
-- The last activity of a session (idle lifetime), written at each request;
-- GREATEST keeps concurrent requests from moving it back.
UPDATE web_sessions SET last_seen_at = GREATEST(last_seen_at, $2) WHERE id_hash = $1;

-- name: DeleteSession :exec
DELETE FROM web_sessions WHERE id_hash = $1;

-- name: DeleteExpiredSessions :exec
DELETE FROM web_sessions WHERE expires_at < now();
