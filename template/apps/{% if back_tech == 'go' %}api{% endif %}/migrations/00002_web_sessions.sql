-- Web sessions (core/starter-go-api, AUT-6, PRF-5): kept in the database so that
-- a restart never closes a session nor loses a sign-in in progress. The browser
-- only holds random values; the database only holds their SHA-256 hashes. The
-- refresh token of the identity provider never leaves the server.
-- +goose Up
CREATE TABLE login_requests (
    state_hash    bytea       PRIMARY KEY,
    code_verifier text        NOT NULL,
    nonce         text        NOT NULL,
    expires_at    timestamptz NOT NULL
);
CREATE INDEX login_requests_expires_at_idx ON login_requests (expires_at);

CREATE TABLE web_sessions (
    id_hash           bytea       PRIMARY KEY,
    csrf_token        text        NOT NULL,
    issuer            text        NOT NULL,
    subject           text        NOT NULL,
    roles             text[]      NOT NULL DEFAULT '{}',
    refresh_token     text        NOT NULL,
    access_expires_at timestamptz NOT NULL,
    expires_at        timestamptz NOT NULL,
    last_seen_at      timestamptz NOT NULL,
    created_at        timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX web_sessions_expires_at_idx ON web_sessions (expires_at);

-- +goose Down
DROP TABLE web_sessions;
DROP TABLE login_requests;
