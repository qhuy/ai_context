-- Queries of the users domain, compiled by sqlc (parameterised, SEC-2).

-- name: RegisterUser :one
-- Registers the caller at its first valid request; returns the account of the
-- issuer and subject pair whether it was just created or already there.
WITH inserted AS (
    INSERT INTO users (issuer, subject)
    VALUES (sqlc.arg(issuer), sqlc.arg(subject))
    ON CONFLICT (issuer, subject) DO NOTHING
    RETURNING id, created_at
)
SELECT id, created_at FROM inserted
UNION ALL
SELECT id, created_at FROM users
WHERE issuer = sqlc.arg(issuer) AND subject = sqlc.arg(subject)
LIMIT 1;

-- name: DeleteUser :execrows
-- Deletes the account; its notes go with it (foreign key ON DELETE CASCADE).
DELETE FROM users WHERE issuer = sqlc.arg(issuer) AND subject = sqlc.arg(subject);
