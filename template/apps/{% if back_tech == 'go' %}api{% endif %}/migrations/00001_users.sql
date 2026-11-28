-- Users (core/starter-go-api, AUT-4): registered at their first valid request,
-- identified by the issuer and subject of their token. Minimal personal data
-- (PRV-1): no email, no name, no password (D4).
-- +goose Up
CREATE TABLE users (
    id         uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
    issuer     text        NOT NULL,
    subject    text        NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT users_identity_key UNIQUE (issuer, subject)
);

-- +goose Down
DROP TABLE users;
