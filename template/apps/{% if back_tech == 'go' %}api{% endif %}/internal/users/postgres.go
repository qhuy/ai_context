package users

import (
	"context"
	"errors"

	"github.com/jackc/pgx/v5/pgxpool"

	"api/internal/platform/apperr"
	"api/internal/platform/db"
)

// Postgres stores accounts in PostgreSQL (queries in queries.sql, sqlc).
type Postgres struct {
	q *Queries
}

// NewPostgres returns the account store of pool.
func NewPostgres(pool *pgxpool.Pool) *Postgres {
	return &Postgres{q: New(pool)}
}

// Register inserts the account when missing and returns it. Two first
// requests of one new user may race: the loser reads the winner's row on its
// second try.
func (p *Postgres) Register(ctx context.Context, issuer, subject string) (User, error) {
	var err error
	for range 2 {
		var row RegisterUserRow
		row, err = p.q.RegisterUser(ctx, RegisterUserParams{Issuer: issuer, Subject: subject})
		if err == nil {
			return User{ID: row.ID, Issuer: issuer, Subject: subject, CreatedAt: row.CreatedAt}, nil
		}
		if err = db.Err(err); !errors.Is(err, apperr.ErrNotFound) {
			return User{}, err
		}
	}
	return User{}, err
}

// Delete removes the account; its data goes with it (ON DELETE CASCADE).
func (p *Postgres) Delete(ctx context.Context, issuer, subject string) error {
	_, err := p.q.DeleteUser(ctx, DeleteUserParams{Issuer: issuer, Subject: subject})
	return db.Err(err)
}
