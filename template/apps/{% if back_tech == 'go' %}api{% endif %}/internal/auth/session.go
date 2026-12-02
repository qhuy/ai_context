package auth

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"net/url"
	"strings"
	"time"

	"api/internal/platform/apperr"
)

// Cookie names: the __Host- prefix pins them to this host, path / and Secure.
const (
	SessionCookie = "__Host-session"
	loginCookie   = "__Host-login"
	loginTTL      = 10 * time.Minute
)

// SessionConfig configures the web session.
type SessionConfig struct {
	ClientID      string
	Audience      string
	PublicBaseURL string
	WebAppURL     string
	TTL           time.Duration // absolute lifetime of a session
	IdleTTL       time.Duration // a session unused for longer ends
}

// Sessions carries the web session of the back (stack-auth.md, AUT-6): the
// browser only holds an HttpOnly cookie; tokens stay on the server.
type Sessions struct {
	cfg      SessionConfig
	provider *Provider
	verifier *Verifier
	store    SessionStore
	client   *http.Client
	log      *slog.Logger
	now      func() time.Time
}

// NewSessions returns the web session service.
func NewSessions(cfg SessionConfig, provider *Provider, verifier *Verifier, store SessionStore, client *http.Client, log *slog.Logger) *Sessions {
	return &Sessions{cfg: cfg, provider: provider, verifier: verifier, store: store, client: client, log: log, now: time.Now}
}

// tokens is the answer of the token endpoint.
type tokens struct {
	Access    string  `json:"access_token"`
	ID        string  `json:"id_token"`
	Refresh   string  `json:"refresh_token"`
	ExpiresIn float64 `json:"expires_in"`
}

// errProviderRefused: the identity provider answered, and refused.
var errProviderRefused = errors.New("identity provider refused the request")

// FromRequest returns the live session of the cookie of r, refreshed when its
// access token expired, or nil when there is none (or it just ended).
func (s *Sessions) FromRequest(r *http.Request) (*Session, error) {
	c, err := r.Cookie(SessionCookie)
	if err != nil || c.Value == "" {
		return nil, nil //nolint:nilerr // no cookie: an anonymous caller, not an error
	}
	hash := digest(c.Value)
	sess, err := s.store.Session(r.Context(), hash)
	if isNotFound(err) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	now := s.now()
	if now.After(sess.Expires) || now.Sub(sess.LastSeen) > s.cfg.IdleTTL { // ASVS V3.3.2, decided here
		s.log.InfoContext(r.Context(), "session ended: idle or absolute lifetime reached")
		if err := s.store.DeleteSession(r.Context(), hash); err != nil {
			return nil, err
		}
		return nil, nil
	}
	// Every request is activity (ASVS V3.3.2): the idle time always counts
	// from the last request, never from an older one.
	if err := s.store.TouchSession(r.Context(), hash, now); err != nil {
		return nil, err
	}
	sess.LastSeen = now
	if now.Before(sess.AccessExpires) {
		return &sess, nil
	}
	sess, err = s.store.RefreshSession(r.Context(), hash, func(cur Session) (Session, error) {
		return s.refresh(r, cur)
	})
	if errors.Is(err, ErrSessionEnded) || isNotFound(err) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &sess, nil
}

// refresh spends the refresh token of cur once and keeps its successor
// (rotation). A refusal of the provider, or a faulty new access token, ends
// the session: it never lives longer than its refresh token.
func (s *Sessions) refresh(r *http.Request, cur Session) (Session, error) {
	if s.now().Before(cur.AccessExpires) { // refreshed by a concurrent request
		return cur, nil
	}
	if cur.RefreshToken == "" {
		return cur, ErrSessionEnded
	}
	doc, err := s.provider.metadata(r.Context())
	if err != nil {
		return cur, fmt.Errorf("%w: %w", apperr.ErrUnavailable, err)
	}
	t, err := s.tokenRequest(r.Context(), doc.Token, url.Values{
		"grant_type": {"refresh_token"}, "refresh_token": {cur.RefreshToken}, "client_id": {s.cfg.ClientID},
	})
	if errors.Is(err, errProviderRefused) {
		s.log.InfoContext(r.Context(), "session ended: refresh refused")
		return cur, ErrSessionEnded
	}
	if err != nil {
		return cur, fmt.Errorf("%w: %w", apperr.ErrUnavailable, err)
	}
	access, err := s.verifier.verify(r.Context(), t.Access, s.cfg.Audience)
	if err != nil || access.identity.Subject != cur.Identity.Subject {
		s.log.InfoContext(r.Context(), "session ended: refreshed access token refused")
		return cur, ErrSessionEnded
	}
	id := access.identity
	id.ViaSession = true
	cur.Identity = id
	if t.Refresh != "" {
		cur.RefreshToken = t.Refresh
	}
	cur.AccessExpires = s.accessExpiry(t, access.expires)
	securityEvent(r.Context(), s.log, EventTokenRefreshed)
	return cur, nil
}

// accessExpiry is when the session must refresh its access token: slightly
// before the provider says it expires, and never after the signed exp of the
// token itself (an expires_in absent or too long never extends the rights).
func (s *Sessions) accessExpiry(t tokens, signed time.Time) time.Time {
	ttl := time.Duration(t.ExpiresIn * float64(time.Second))
	if ttl <= 0 || ttl > signed.Sub(s.now()) {
		ttl = signed.Sub(s.now())
	}
	return s.now().Add(ttl - min(max(ttl/10, 0), 5*time.Second))
}

// tokenRequest posts form to the token endpoint of the provider.
func (s *Sessions) tokenRequest(ctx context.Context, endpoint string, form url.Values) (tokens, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, strings.NewReader(form.Encode()))
	if err != nil {
		return tokens{}, fmt.Errorf("token request: %w", err)
	}
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	req.Header.Set("Accept", "application/json")
	resp, err := s.client.Do(req)
	if err != nil {
		return tokens{}, fmt.Errorf("token endpoint: %w", err)
	}
	defer func() { _ = resp.Body.Close() }()
	body, err := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	if err != nil {
		return tokens{}, fmt.Errorf("token endpoint: %w", err)
	}
	if resp.StatusCode >= 400 && resp.StatusCode < 500 {
		return tokens{}, errProviderRefused
	}
	var t tokens
	if resp.StatusCode != http.StatusOK || json.Unmarshal(body, &t) != nil || t.Access == "" {
		return tokens{}, fmt.Errorf("token endpoint: unexpected answer (status %d)", resp.StatusCode)
	}
	return t, nil
}

// revoke asks the provider to revoke a refresh token (RFC 7009); a failure
// is logged, the local session is closed anyway.
func (s *Sessions) revoke(ctx context.Context, refresh string) {
	doc, err := s.provider.metadata(ctx)
	if err != nil || doc.Revocation == "" || refresh == "" {
		s.log.WarnContext(ctx, "refresh token not revoked at the provider: no revocation endpoint")
		return
	}
	form := url.Values{"token": {refresh}, "token_type_hint": {"refresh_token"}, "client_id": {s.cfg.ClientID}}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, doc.Revocation, strings.NewReader(form.Encode()))
	if err != nil {
		return
	}
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	resp, err := s.client.Do(req)
	if err != nil {
		s.log.WarnContext(ctx, "refresh token not revoked at the provider", "error", "provider unreachable")
		return
	}
	_, _ = io.Copy(io.Discard, io.LimitReader(resp.Body, 1<<16))
	_ = resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		s.log.WarnContext(ctx, "refresh token not revoked at the provider", "status", resp.StatusCode)
	}
}

// randomToken returns n random bytes, base64url encoded.
func randomToken(n int) string {
	b := make([]byte, n)
	_, _ = rand.Read(b) // crypto/rand never fails (Go 1.24+)
	return base64.RawURLEncoding.EncodeToString(b)
}

// digest is the SHA-256 of a cookie value: the database never holds the value.
func digest(v string) []byte {
	sum := sha256.Sum256([]byte(v))
	return sum[:]
}

// pkceChallenge is the S256 challenge of verifier (RFC 7636).
func pkceChallenge(verifier string) string {
	sum := sha256.Sum256([]byte(verifier))
	return base64.RawURLEncoding.EncodeToString(sum[:])
}

func (s *Sessions) setCookie(w http.ResponseWriter, name, value string, maxAge time.Duration) {
	c := &http.Cookie{Name: name, Value: value, Path: "/", HttpOnly: true, Secure: true, SameSite: http.SameSiteLaxMode}
	if maxAge < 0 {
		c.MaxAge = -1
	} else {
		c.MaxAge = int(maxAge.Seconds())
	}
	http.SetCookie(w, c)
}
