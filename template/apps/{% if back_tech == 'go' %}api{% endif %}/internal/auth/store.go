package auth

import (
	"context"
	"errors"
	"time"
)

// LoginRequest is a sign-in in progress, keyed by the hash of its state.
type LoginRequest struct {
	CodeVerifier string
	Nonce        string
}

// Session is a web session, keyed by the hash of its cookie value. The
// refresh token of the identity provider stays here, on the server.
type Session struct {
	IDHash        []byte
	CSRFToken     string
	Identity      Identity
	RefreshToken  string
	AccessExpires time.Time
	Expires       time.Time // absolute end of the session
	LastSeen      time.Time // last activity (idle lifetime)
}

// ErrSessionEnded tells that the session cannot go on (refresh refused); the
// store deletes it.
var ErrSessionEnded = errors.New("session ended")

// LoginStore keeps sign-ins in progress; a state is taken once.
type LoginStore interface {
	SaveLogin(ctx context.Context, stateHash []byte, req LoginRequest, expires time.Time) error
	TakeLogin(ctx context.Context, stateHash []byte) (LoginRequest, error)
}

// SessionReader reads a session, expired or not (apperr.ErrNotFound when there
// is none): Sessions.FromRequest decides whether it is still live.
type SessionReader interface {
	Session(ctx context.Context, idHash []byte) (Session, error)
}

// SessionWriter creates, changes and deletes sessions. RefreshSession runs
// change on the locked session (refresh, sign-out) and saves its result; when
// change returns ErrSessionEnded the session is deleted.
type SessionWriter interface {
	CreateSession(ctx context.Context, s Session) error
	RefreshSession(ctx context.Context, idHash []byte, change func(Session) (Session, error)) (Session, error)
	TouchSession(ctx context.Context, idHash []byte, at time.Time) error
	DeleteSession(ctx context.Context, idHash []byte) error
}

// SessionStore is the whole session storage.
type SessionStore interface {
	LoginStore
	SessionReader
	SessionWriter
}
