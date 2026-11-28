package auth

import (
	"context"
	"errors"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"api/internal/platform/db"
)

// Postgres stores sign-ins in progress and web sessions in PostgreSQL, so a
// restart of the back never ends a session (PRF-5).
type Postgres struct {
	pool *pgxpool.Pool
	q    *Queries
}

// NewPostgres returns the session store of pool.
func NewPostgres(pool *pgxpool.Pool) *Postgres {
	return &Postgres{pool: pool, q: New(pool)}
}

// SaveLogin stores a sign-in in progress, after removing the expired ones.
func (p *Postgres) SaveLogin(ctx context.Context, stateHash []byte, req LoginRequest, expires time.Time) error {
	if err := p.q.DeleteExpiredLoginRequests(ctx); err != nil {
		return db.Err(err)
	}
	return db.Err(p.q.CreateLoginRequest(ctx, CreateLoginRequestParams{
		StateHash: stateHash, CodeVerifier: req.CodeVerifier, Nonce: req.Nonce, ExpiresAt: expires,
	}))
}

// TakeLogin reads and deletes a sign-in in progress.
func (p *Postgres) TakeLogin(ctx context.Context, stateHash []byte) (LoginRequest, error) {
	row, err := p.q.TakeLoginRequest(ctx, stateHash)
	if err != nil {
		return LoginRequest{}, db.Err(err)
	}
	return LoginRequest(row), nil
}

// CreateSession stores a new session, after removing the expired ones.
func (p *Postgres) CreateSession(ctx context.Context, s Session) error {
	if err := p.q.DeleteExpiredSessions(ctx); err != nil {
		return db.Err(err)
	}
	return db.Err(p.q.CreateSession(ctx, CreateSessionParams{
		IDHash: s.IDHash, CsrfToken: s.CSRFToken, Issuer: s.Identity.Issuer, Subject: s.Identity.Subject,
		Roles: nonNil(s.Identity.Roles), RefreshToken: s.RefreshToken, AccessExpiresAt: s.AccessExpires, ExpiresAt: s.Expires,
		LastSeenAt: s.LastSeen,
	}))
}

// Session reads a session, expired or not (FromRequest decides and deletes
// an ended one).
func (p *Postgres) Session(ctx context.Context, idHash []byte) (Session, error) {
	row, err := p.q.GetSession(ctx, idHash)
	if err != nil {
		return Session{}, db.Err(err)
	}
	return row.session(), nil
}

// RefreshSession locks the session row for the time of change (concurrent
// requests of one session wait instead of spending its refresh token twice).
func (p *Postgres) RefreshSession(ctx context.Context, idHash []byte, change func(Session) (Session, error)) (Session, error) {
	var out Session
	err := db.WithTx(ctx, p.pool, func(tx pgx.Tx) error {
		q := p.q.WithTx(tx)
		row, err := q.LockSession(ctx, idHash)
		if err != nil {
			return db.Err(err)
		}
		next, err := change(GetSessionRow(row).session())
		if errors.Is(err, ErrSessionEnded) {
			if delErr := q.DeleteSession(ctx, idHash); delErr != nil {
				return db.Err(delErr)
			}
			out = Session{}
			return nil
		}
		if err != nil {
			return err
		}
		out = next
		return db.Err(q.UpdateSessionTokens(ctx, UpdateSessionTokensParams{
			IDHash: idHash, Roles: nonNil(next.Identity.Roles), RefreshToken: next.RefreshToken, AccessExpiresAt: next.AccessExpires,
		}))
	})
	if err == nil && out.IDHash == nil {
		return Session{}, ErrSessionEnded
	}
	return out, err
}

// TouchSession records the last activity of a session.
func (p *Postgres) TouchSession(ctx context.Context, idHash []byte, at time.Time) error {
	return db.Err(p.q.TouchSession(ctx, TouchSessionParams{IDHash: idHash, LastSeenAt: at}))
}

// DeleteSession removes a session (sign-out).
func (p *Postgres) DeleteSession(ctx context.Context, idHash []byte) error {
	return db.Err(p.q.DeleteSession(ctx, idHash))
}

func (r GetSessionRow) session() Session {
	return Session{
		IDHash: r.IDHash, CSRFToken: r.CsrfToken, RefreshToken: r.RefreshToken,
		Identity:      Identity{Issuer: r.Issuer, Subject: r.Subject, Roles: r.Roles, ViaSession: true},
		AccessExpires: r.AccessExpiresAt, Expires: r.ExpiresAt, LastSeen: r.LastSeenAt,
	}
}

func nonNil(v []string) []string {
	if v == nil {
		return []string{}
	}
	return v
}
