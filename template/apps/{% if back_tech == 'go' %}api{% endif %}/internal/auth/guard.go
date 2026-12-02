package auth

import (
	"context"
	"crypto/subtle"
	"errors"
	"log/slog"
	"net/http"
	"strings"

	"api/internal/platform/apperr"
	"api/internal/platform/problem"
	"api/internal/platform/web"
)

// Security log events (stack-auth.md): written by the request that causes
// them, with its request id, never with a token or a personal value.
const (
	EventLoginSucceeded = "auth.login.succeeded"
	EventLoginFailed    = "auth.login.failed"
	EventTokenRefreshed = "auth.token.refreshed" //nolint:gosec // an event name, not a credential
	EventSessionRevoked = "auth.session.revoked"
	EventAccessDenied   = "auth.access.denied"
)

func securityEvent(ctx context.Context, log *slog.Logger, name string, attrs ...any) {
	log.InfoContext(ctx, "security", append([]any{"event", name}, attrs...)...)
}

// Guard authenticates the caller of every protected route and enforces its
// access rule: deny by default, roles read from the token (web.Guard).
type Guard struct {
	verifier *Verifier
	audience string
	sessions *Sessions
	log      *slog.Logger
}

// NewGuard returns the guard of the API; sessions resolves the web cookie.
func NewGuard(verifier *Verifier, audience string, sessions *Sessions, log *slog.Logger) *Guard {
	return &Guard{verifier: verifier, audience: audience, sessions: sessions, log: log}
}

// Protect wraps next: an anonymous caller or an invalid token gets 401, a
// change through the session cookie without its CSRF token gets 403
// csrf_failed, a caller without the role gets 403 forbidden.
func (g *Guard) Protect(access web.Access, next http.Handler) http.Handler {
	role := access.RequiredRole()
	if role == "" {
		panic("auth: a protected route needs a role")
	}
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		id, sess, err := g.authenticate(r)
		switch {
		case errors.Is(err, ErrInvalidToken):
			g.deny(w, r, problem.Unauthenticated, "invalid token")
			return
		case err != nil:
			problem.Respond(w, r, g.log, err)
			return
		case id == nil:
			g.deny(w, r, problem.Unauthenticated, "no credentials")
			return
		}
		if sess != nil && changesState(r.Method) && !sameSecret(r.Header.Get("X-CSRF-Token"), sess.CSRFToken) {
			g.deny(w, r, problem.CSRFFailed, "csrf token missing or wrong")
			return
		}
		if !id.HasRole(role) {
			g.deny(w, r, problem.Forbidden, "role missing")
			return
		}
		next.ServeHTTP(w, r.WithContext(WithIdentity(r.Context(), *id)))
	})
}

// authenticate: a bearer token wins over the cookie. A present but invalid
// token is ErrInvalidToken; no credentials at all is a nil identity.
func (g *Guard) authenticate(r *http.Request) (*Identity, *Session, error) {
	if header := r.Header.Get("Authorization"); header != "" {
		scheme, token, found := strings.Cut(header, " ")
		if !found || !strings.EqualFold(scheme, "Bearer") || token == "" {
			return nil, nil, ErrInvalidToken
		}
		id, err := g.verifier.Access(r.Context(), strings.TrimSpace(token), g.audience)
		if err != nil {
			g.log.DebugContext(r.Context(), "bearer token refused", "reason", err.Error())
			return nil, nil, ErrInvalidToken
		}
		return &id, nil, nil
	}
	sess, err := g.sessions.FromRequest(r)
	if err != nil || sess == nil {
		return nil, nil, err
	}
	return &sess.Identity, sess, nil
}

func (g *Guard) deny(w http.ResponseWriter, r *http.Request, code, reason string) {
	status := http.StatusForbidden
	if code == problem.Unauthenticated {
		status = http.StatusUnauthorized
	}
	securityEvent(r.Context(), g.log, EventAccessDenied, "status", status, "code", code, "reason", reason)
	problem.Write(w, code)
}

func changesState(method string) bool {
	return method != http.MethodGet && method != http.MethodHead && method != http.MethodOptions
}

// sameSecret compares two secrets in constant time; an empty one never matches.
func sameSecret(got, want string) bool {
	return got != "" && want != "" && subtle.ConstantTimeCompare([]byte(got), []byte(want)) == 1
}

// isNotFound reports a missing row (no session, no sign-in in progress).
func isNotFound(err error) bool { return errors.Is(err, apperr.ErrNotFound) }
