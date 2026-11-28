-- Example module notes (core/starter-go-api, ARC-4, D8): removed by
-- `make remove-example`. Every note belongs to one user and goes with it
-- (PRV-1: account deletion is effective). The index serves the only list order
-- (owner, created_at then id, descending: keyset pagination, PRF-2).
-- +goose Up
CREATE TABLE notes (
    id         uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id   uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    title      text        NOT NULL CHECK (char_length(title) BETWEEN 1 AND 200),
    body       text        NOT NULL DEFAULT '' CHECK (char_length(body) <= 10000),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX notes_owner_created_id_idx ON notes (owner_id, created_at DESC, id DESC);

-- +goose Down
DROP TABLE notes;
