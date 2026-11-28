package auth

import (
	"context"
	"errors"
	"log/slog"
	"maps"
	"net/http"
	"net/url"
	"slices"
	"strconv"
	"strings"
	"time"

	"api/internal/platform/problem"
	"api/internal/platform/web"
)

// errCSRF: a sign-out without the CSRF token of its session.
var errCSRF = errors.New("csrf token missing or wrong")

// Accounts returns the account of a caller, shown by GET /auth/session; the
// users domain implements it, main.go wires it.
type Accounts interface {
	Profile(ctx context.Context, id Identity) (any, error)
}

// Handler serves the web sign-in: /auth/login, /auth/callback, /auth/logout
// and /auth/session (all public routes of the contract).
type Handler struct {
	sessions *Sessions
	accounts Accounts
	limits   Limits
	log      *slog.Logger
}

// Limits are the rate limiters of the web session: sign-in start, sign-in
// return (the sensitive endpoints), and the other public routes.
type Limits struct {
	Login, Callback, Public *web.Limiter
}

// NewHandler returns the handlers of the web session.
func NewHandler(sessions *Sessions, accounts Accounts, limits Limits, log *slog.Logger) *Handler {
	return &Handler{sessions: sessions, accounts: accounts, limits: limits, log: log}
}

// Routes lists the routes of the web session, each one rate limited.
func (h *Handler) Routes() []web.Route {
	return []web.Route{
		{Method: http.MethodGet, Path: "/auth/login", Access: web.Public(), Handler: h.limits.Login.Wrap(h.startLogin)},
		{Method: http.MethodGet, Path: "/auth/callback", Access: web.Public(), Query: slices.Sorted(maps.Keys(callbackBounds())),
			Handler: h.limits.Callback.Wrap(h.finishLogin)},
		{Method: http.MethodPost, Path: "/auth/logout", Access: web.Public(), Handler: h.limits.Public.Wrap(h.logout)},
		{Method: http.MethodGet, Path: "/auth/session", Access: web.Public(), Handler: h.limits.Public.Wrap(h.session)},
	}
}

// startLogin starts Authorization Code + PKCE (S256) with state and nonce,
// bound to this browser by an HttpOnly cookie. max_age asks the provider for
// an authentication younger than SESSION_IDLE_TTL: a provider session still
// open after the back session ended for inactivity, or at its longest
// lifetime, signs nobody in without a new authentication (ASVS V3.3.2).
func (h *Handler) startLogin(w http.ResponseWriter, r *http.Request) {
	if r.URL.RawQuery != "" { // takes no parameter
		problem.Write(w, problem.BadRequest)
		return
	}
	s := h.sessions
	doc, err := s.provider.metadata(r.Context())
	if err != nil {
		h.log.WarnContext(r.Context(), "sign-in unavailable: identity provider unreachable", "error", err.Error())
		problem.Write(w, problem.Unavailable)
		return
	}
	state, verifier, nonce := randomToken(32), randomToken(32), randomToken(16)
	if err := s.store.SaveLogin(r.Context(), digest(state), LoginRequest{CodeVerifier: verifier, Nonce: nonce}, s.now().Add(loginTTL)); err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	q := url.Values{
		"response_type": {"code"}, "client_id": {s.cfg.ClientID}, "redirect_uri": {s.callbackURL()},
		"scope": {"openid"}, "state": {state}, "nonce": {nonce}, "max_age": {strconv.Itoa(int(s.cfg.IdleTTL / time.Second))},
		"code_challenge": {pkceChallenge(verifier)}, "code_challenge_method": {"S256"},
	}
	sep := "?"
	if strings.Contains(doc.Authorize, "?") {
		sep = "&"
	}
	s.setCookie(w, loginCookie, state, loginTTL)
	redirect(w, doc.Authorize+sep+q.Encode())
}

// callbackBounds: the only parameters /auth/callback accepts, and their
// maximum length (contract).
func callbackBounds() map[string]int {
	return map[string]int{"code": 2048, "state": 512, "iss": 2048, "session_state": 512}
}

// finishLogin checks the answer of the provider before anything else, then
// exchanges the code, checks both tokens and opens the session.
func (h *Handler) finishLogin(w http.ResponseWriter, r *http.Request) {
	s := h.sessions
	fail := func(reason string) {
		securityEvent(r.Context(), h.log, EventLoginFailed, "reason", reason)
		problem.Write(w, problem.BadRequest)
	}
	q, err := url.ParseQuery(r.URL.RawQuery)
	if err != nil {
		fail("malformed query")
		return
	}
	bounds := callbackBounds()
	for name, values := range q {
		limit, known := bounds[name]
		switch {
		case !known:
			fail("unknown parameter")
			return
		case len(values) != 1 || len(values[0]) > limit:
			fail("parameter repeated or too long")
			return
		}
	}
	if q.Has("iss") && q.Get("iss") != s.verifier.issuer { // RFC 9207
		fail("issuer mismatch")
		return
	}
	state, code := q.Get("state"), q.Get("code")
	c, err := r.Cookie(loginCookie)
	if state == "" || code == "" || err != nil || !sameSecret(c.Value, state) {
		fail("state not bound to this browser")
		return
	}
	pending, err := s.store.TakeLogin(r.Context(), digest(state))
	if isNotFound(err) {
		fail("unknown or expired state")
		return
	}
	if err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	doc, err := s.provider.metadata(r.Context())
	if err != nil {
		problem.Write(w, problem.Unavailable)
		return
	}
	t, err := s.tokenRequest(r.Context(), doc.Token, url.Values{
		"grant_type": {"authorization_code"}, "code": {code}, "redirect_uri": {s.callbackURL()},
		"client_id": {s.cfg.ClientID}, "code_verifier": {pending.CodeVerifier},
	})
	if errors.Is(err, errProviderRefused) {
		fail("code refused by the provider")
		return
	}
	if err != nil {
		h.log.WarnContext(r.Context(), "sign-in unavailable: token endpoint failed", "error", err.Error())
		problem.Write(w, problem.Unavailable)
		return
	}
	access, err := s.verifier.verify(r.Context(), t.Access, s.cfg.Audience)
	if err != nil {
		fail("access token refused")
		return
	}
	id := access.identity
	idToken, err := s.verifier.verify(r.Context(), t.ID, s.cfg.ClientID)
	if err != nil || !sameSecret(idToken.nonce, pending.Nonce) || idToken.identity.Subject != id.Subject {
		fail("id token refused")
		return
	}
	// OpenID Connect Core § 3.1.2.1 and § 3.1.3.7: a provider that honours
	// max_age states auth_time; an older authentication is refused. A token
	// without auth_time is accepted (the provider of the conformance suite
	// does not state it): the freshness then rests on the provider.
	if !idToken.authTime.IsZero() && s.now().Sub(idToken.authTime) > s.cfg.IdleTTL+clockSkew {
		fail("authentication older than max_age")
		return
	}
	sessionID := randomToken(32)
	id.ViaSession = true
	sess := Session{
		IDHash: digest(sessionID), CSRFToken: randomToken(32), Identity: id, RefreshToken: t.Refresh,
		AccessExpires: s.accessExpiry(t, access.expires), Expires: s.now().Add(s.cfg.TTL), LastSeen: s.now(),
	}
	if err := s.store.CreateSession(r.Context(), sess); err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	securityEvent(r.Context(), h.log, EventLoginSucceeded)
	s.setCookie(w, loginCookie, "", -1)
	s.setCookie(w, SessionCookie, sessionID, s.cfg.TTL)
	redirect(w, s.cfg.WebAppURL+"/")
}

// logout closes the session of the cookie (CSRF token required) and revokes
// its refresh token at the provider; without a session it only clears the cookie.
func (h *Handler) logout(w http.ResponseWriter, r *http.Request) {
	s := h.sessions
	if c, err := r.Cookie(SessionCookie); err == nil && c.Value != "" {
		// Under the lock of the session: a refresh in progress finishes first,
		// so the refresh token revoked is the current one, never its predecessor.
		_, err := s.store.RefreshSession(r.Context(), digest(c.Value), func(cur Session) (Session, error) {
			if !sameSecret(r.Header.Get("X-CSRF-Token"), cur.CSRFToken) {
				return cur, errCSRF
			}
			s.revoke(r.Context(), cur.RefreshToken)
			return cur, ErrSessionEnded
		})
		switch {
		case errors.Is(err, errCSRF):
			securityEvent(r.Context(), h.log, EventAccessDenied, "status", http.StatusForbidden, "code", problem.CSRFFailed, "reason", "csrf token missing or wrong")
			problem.Write(w, problem.CSRFFailed)
			return
		case errors.Is(err, ErrSessionEnded):
			securityEvent(r.Context(), h.log, EventSessionRevoked)
		case isNotFound(err):
		case err != nil:
			problem.Respond(w, r, h.log, err)
			return
		}
	}
	s.setCookie(w, SessionCookie, "", -1)
	w.WriteHeader(http.StatusNoContent)
}

type sessionResponse struct {
	Authenticated bool   `json:"authenticated"`
	CSRFToken     string `json:"csrfToken,omitempty"`
	User          any    `json:"user,omitempty"`
}

// session tells the page whether it is signed in, with the CSRF token to
// send back on changes; never a token nor the session value.
func (h *Handler) session(w http.ResponseWriter, r *http.Request) {
	sess, err := h.sessions.FromRequest(r)
	if err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	if sess == nil {
		web.JSON(w, http.StatusOK, sessionResponse{Authenticated: false})
		return
	}
	user, err := h.accounts.Profile(r.Context(), sess.Identity)
	if err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	web.JSON(w, http.StatusOK, sessionResponse{Authenticated: true, CSRFToken: sess.CSRFToken, User: user})
}

func (s *Sessions) callbackURL() string { return s.cfg.PublicBaseURL + "/auth/callback" }

// redirect answers 302 with Location and no body.
func redirect(w http.ResponseWriter, location string) {
	w.Header().Set("Location", location)
	w.WriteHeader(http.StatusFound)
}
