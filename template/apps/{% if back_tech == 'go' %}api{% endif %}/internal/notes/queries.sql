-- Queries of the example module notes, compiled by sqlc (parameterised, SEC-2).
-- Every query is scoped by owner_id: another user's note is never read,
-- changed or deleted (AUT-3).

-- name: CreateNote :one
INSERT INTO notes (owner_id, title, body)
VALUES ($1, $2, $3)
RETURNING id, title, body, created_at, updated_at;

-- name: GetNote :one
SELECT id, title, body, created_at, updated_at
FROM notes
WHERE id = $1 AND owner_id = $2;

-- name: ListFirstNotes :many
-- The first page, in the contract order (created_at then id, descending), read
-- on notes_owner_created_id_idx (PRF-2).
SELECT id, title, body, created_at, updated_at
FROM notes
WHERE owner_id = $1
ORDER BY created_at DESC, id DESC
LIMIT $2;

-- name: ListNotesAfter :many
-- The page after a cursor (keyset pagination: no OFFSET, same index).
SELECT id, title, body, created_at, updated_at
FROM notes
WHERE owner_id = sqlc.arg(owner_id)
  AND (created_at, id) < (sqlc.arg(after_created_at)::timestamptz, sqlc.arg(after_id)::uuid)
ORDER BY created_at DESC, id DESC
LIMIT sqlc.arg(page_size);

-- name: UpdateNote :one
UPDATE notes
SET title = COALESCE(sqlc.narg(title), title),
    body = COALESCE(sqlc.narg(body), body),
    updated_at = now()
WHERE id = sqlc.arg(id) AND owner_id = sqlc.arg(owner_id)
RETURNING id, title, body, created_at, updated_at;

-- name: DeleteNote :execrows
DELETE FROM notes WHERE id = $1 AND owner_id = $2;
