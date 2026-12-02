package auth

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"sync"
	"testing"
	"time"

	"api/internal/platform/db"
	"api/internal/platform/dbtest"
	"api/internal/platform/logging"
	"api/internal/platform/oidctest"
	"api/internal/platform/web"
)

// harness is a back reduced to the auth package: the four /auth routes and a
// protected echo route, on a real database and the test provider.
type harness struct {
	t        *testing.T
	idp      *oidctest.Provider
	srv      *httptest.Server
	sessions *Sessions
	logs     *bytes.Buffer
	logMu    *sync.Mutex
	clock    *time.Duration // shift of the clock of the back
}

type fakeAccounts struct{}

func (fakeAccounts) Profile(_ context.Context, id Identity) (any, error) {
	return map[string]any{"subject": id.Subject, "roles": id.Roles}, nil
}

type lockedWriter struct {
	mu *sync.Mutex
	b  *bytes.Buffer
}

func (w lockedWriter) Write(p []byte) (int, error) {
	w.mu.Lock()
	defer w.mu.Unlock()
	return w.b.Write(p)
}

func newHarness(t *testing.T, store SessionStore, configure ...func(*oidctest.Provider)) *harness {
	t.Helper()
	h := &harness{t: t, idp: oidctest.New(t, "app-api", "app"), logs: &bytes.Buffer{}, logMu: &sync.Mutex{}, clock: new(time.Duration)}
	for _, c := range configure {
		c(h.idp)
	}
	log := logging.New(lockedWriter{h.logMu, h.logs}, "debug")
	if store == nil {
		store = NewPostgres(dbtest.Pool(t))
	}
	verifier, _ := newVerifier(h.idp)
	provider := NewProvider(h.idp.Issuer, "", http.DefaultClient)
	mux := http.NewServeMux()
	h.srv = httptest.NewServer(mux)
	t.Cleanup(h.srv.Close)
	h.sessions = NewSessions(SessionConfig{ClientID: "app", Audience: "app-api", PublicBaseURL: h.srv.URL,
		WebAppURL: "http://localhost:3000", TTL: time.Hour, IdleTTL: 30 * time.Minute}, provider, verifier, store, http.DefaultClient, log)
	clock := func() time.Time { return time.Now().Add(*h.clock) }
	h.sessions.now, verifier.now, h.idp.Now = clock, clock, clock
	router := web.NewRouter(NewGuard(verifier, "app-api", h.sessions, log))
	router.Handle(NewHandler(h.sessions, fakeAccounts{}, Limits{Login: web.NewLimiter(50, time.Minute, ""),
		Callback: web.NewLimiter(50, time.Minute, ""), Public: web.NewLimiter(300, time.Minute, "")}, log).Routes()...)
	echo := func(w http.ResponseWriter, r *http.Request) {
		id, _ := FromContext(r.Context())
		web.JSON(w, http.StatusOK, map[string]any{"subject": id.Subject, "session": id.ViaSession})
	}
	router.Handle(web.Route{Method: http.MethodGet, Path: "/v1/echo", Access: web.Role("user"), Handler: echo},
		web.Route{Method: http.MethodPost, Path: "/v1/echo", Access: web.Role("user"), Handler: echo})
	mux.Handle("/", web.Chain(web.ChainConfig{Log: log}, router))
	return h
}

func (h *harness) log() string {
	h.logMu.Lock()
	defer h.logMu.Unlock()
	return h.logs.String()
}

type answer struct {
	status int
	header http.Header
	body   []byte
}

func (a answer) json(t *testing.T) map[string]any {
	t.Helper()
	var v map[string]any
	if err := json.Unmarshal(a.body, &v); err != nil {
		t.Fatalf("not JSON (%d): %s", a.status, a.body)
	}
	return v
}

func (a answer) cookie(name string) *http.Cookie {
	for _, c := range (&http.Response{Header: a.header}).Cookies() {
		if c.Name == name {
			return c
		}
	}
	return nil
}

// do sends a request without following redirections.
func (h *harness) do(method, target string, body io.Reader, edit ...func(*http.Request)) answer {
	h.t.Helper()
	if !strings.HasPrefix(target, "http") {
		target = h.srv.URL + target
	}
	req, err := http.NewRequest(method, target, body)
	if err != nil {
		h.t.Fatal(err)
	}
	for _, e := range edit {
		e(req)
	}
	client := &http.Client{CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	resp, err := client.Do(req)
	if err != nil {
		h.t.Fatal(err)
	}
	defer func() { _ = resp.Body.Close() }()
	raw, _ := io.ReadAll(resp.Body)
	return answer{resp.StatusCode, resp.Header, raw}
}

func withCookie(c ...*http.Cookie) func(*http.Request) {
	return func(r *http.Request) {
		for _, k := range c {
			r.AddCookie(k)
		}
	}
}

func withHeader(k, v string) func(*http.Request) { return func(r *http.Request) { r.Header.Set(k, v) } }

// login runs the whole web sign-in and returns the session cookie.
func (h *harness) login(subject string, roles ...string) *http.Cookie {
	h.t.Helper()
	h.idp.SignInAs(subject, roles...)
	start := h.do("GET", "/auth/login", nil)
	if start.status != http.StatusFound {
		h.t.Fatalf("/auth/login: %d %s", start.status, start.body)
	}
	loginCookie := start.cookie("__Host-login")
	at := h.do("GET", start.header.Get("Location"), nil)
	if at.status != http.StatusFound {
		h.t.Fatalf("provider: %d %s", at.status, at.body)
	}
	back := h.do("GET", at.header.Get("Location"), nil, withCookie(loginCookie))
	if back.status != http.StatusFound || back.header.Get("Location") != "http://localhost:3000/" {
		h.t.Fatalf("/auth/callback: %d %s", back.status, back.body)
	}
	s := back.cookie(SessionCookie)
	if s == nil || !s.HttpOnly || !s.Secure || s.SameSite != http.SameSiteLaxMode || s.Path != "/" {
		h.t.Fatalf("session cookie must be HttpOnly, Secure, SameSite=Lax, Path=/: %+v", s)
	}
	return s
}

func (h *harness) csrf(session *http.Cookie) string {
	h.t.Helper()
	info := h.do("GET", "/auth/session", nil, withCookie(session)).json(h.t)
	token, _ := info["csrfToken"].(string)
	if info["authenticated"] != true || token == "" {
		h.t.Fatalf("/auth/session: %v", info)
	}
	return token
}

func TestWebSessionLifecycle(t *testing.T) {
	h := newHarness(t, nil)
	session := h.login("alice", "user")
	csrf := h.csrf(session)
	if csrf == session.Value {
		t.Fatal("the CSRF token must differ from the session")
	}
	if got := h.do("GET", "/v1/echo", nil, withCookie(session)).json(t); got["subject"] != "alice" || got["session"] != true {
		t.Fatalf("cookie not accepted: %v", got)
	}
	if r := h.do("POST", "/v1/echo", nil, withCookie(session)); r.status != http.StatusForbidden || !strings.Contains(string(r.body), "csrf_failed") {
		t.Fatalf("change without CSRF token: %d %s", r.status, r.body)
	}
	if r := h.do("POST", "/v1/echo", nil, withCookie(session), withHeader("X-CSRF-Token", "forged")); r.status != http.StatusForbidden {
		t.Fatalf("change with a forged CSRF token: %d", r.status)
	}
	if r := h.do("POST", "/v1/echo", nil, withCookie(session), withHeader("X-CSRF-Token", csrf)); r.status != http.StatusOK {
		t.Fatalf("change with the CSRF token: %d %s", r.status, r.body)
	}
	if r := h.do("POST", "/auth/logout", nil, withCookie(session)); r.status != http.StatusForbidden {
		t.Fatalf("logout without CSRF token: %d", r.status)
	}
	if r := h.do("POST", "/auth/logout", nil, withCookie(session), withHeader("X-CSRF-Token", csrf)); r.status != http.StatusNoContent {
		t.Fatalf("logout: %d %s", r.status, r.body)
	}
	if len(h.idp.Revoked()) != 1 {
		t.Fatalf("logout must revoke the refresh token at the provider: %v", h.idp.Revoked())
	}
	if r := h.do("GET", "/v1/echo", nil, withCookie(session)); r.status != http.StatusUnauthorized {
		t.Fatalf("session still open after logout: %d", r.status)
	}
	if r := h.do("POST", "/auth/logout", nil); r.status != http.StatusNoContent {
		t.Fatalf("logout without session: %d", r.status)
	}
	for _, event := range []string{EventLoginSucceeded, EventSessionRevoked, EventAccessDenied} {
		if !strings.Contains(h.log(), `"event":"`+event+`"`) {
			t.Errorf("security event %s not logged", event)
		}
	}
	if strings.Contains(h.log(), session.Value) || strings.Contains(h.log(), csrf) {
		t.Fatal("a session value or a CSRF token reached the log")
	}
}

func TestWebSessionRefreshRotatesAndEnds(t *testing.T) {
	h := newHarness(t, nil)
	session := h.login("bob", "user")
	*h.clock = 10 * time.Minute // the access token of the session expired
	if r := h.do("GET", "/v1/echo", nil, withCookie(session)); r.status != http.StatusOK {
		t.Fatalf("refresh did not keep the session: %d %s", r.status, r.body)
	}
	if !strings.Contains(h.log(), EventTokenRefreshed) {
		t.Fatal("refresh not logged")
	}
	*h.clock = 20 * time.Minute
	h.idp.RefuseRefresh = true
	if r := h.do("GET", "/v1/echo", nil, withCookie(session)); r.status != http.StatusUnauthorized {
		t.Fatalf("a refused refresh must end the session: %d", r.status)
	}
	if info := h.do("GET", "/auth/session", nil, withCookie(session)).json(t); info["authenticated"] != false {
		t.Fatalf("ended session still reported: %v", info)
	}
}

func TestConcurrentRequestsRefreshOnce(t *testing.T) {
	h := newHarness(t, nil)
	session := h.login("carol", "user")
	*h.clock = 10 * time.Minute
	var wg sync.WaitGroup
	statuses := make([]int, 8)
	for i := range statuses {
		wg.Add(1)
		go func() {
			defer wg.Done()
			statuses[i] = h.do("GET", "/v1/echo", nil, withCookie(session)).status
		}()
	}
	wg.Wait()
	for i, s := range statuses {
		if s != http.StatusOK {
			t.Fatalf("request %d: %d (a refresh token was spent twice?)", i, s)
		}
	}
	if n := strings.Count(h.log(), EventTokenRefreshed); n != 1 {
		t.Fatalf("one expired session, eight requests: %d refreshes, want 1", n)
	}
}

func TestSessionSurvivesARestart(t *testing.T) {
	url := dbtest.URL(t)
	first := newHarness(t, NewPostgres(dbtest.Open(t, url, db.Options{})))
	session := first.login("dave", "user")
	// A new back on the same database: nothing of the session lives in memory.
	second := newHarness(t, NewPostgres(dbtest.Open(t, url, db.Options{})))
	second.idp = first.idp
	second.sessions.provider = first.sessions.provider
	second.sessions.verifier = first.sessions.verifier
	if r := second.do("GET", "/auth/session", nil, withCookie(session)); r.json(t)["authenticated"] != true {
		t.Fatalf("session lost by a restart: %s", r.body)
	}
}

func TestCallbackRefusals(t *testing.T) {
	h := newHarness(t, nil)
	start := h.do("GET", "/auth/login", nil)
	loginCookie := start.cookie("__Host-login")
	location, _ := url.Parse(start.header.Get("Location"))
	q := location.Query()
	if q.Get("scope") != "openid" || q.Get("code_challenge_method") != "S256" || q.Get("nonce") == "" || len(q.Get("state")) > 512 {
		t.Fatalf("not an OpenID Connect Authorization Code + PKCE request: %s", location)
	}
	at := h.do("GET", location.String(), nil)
	callback, _ := url.Parse(at.header.Get("Location"))
	bad := func(name string, edit func(url.Values), cookies ...*http.Cookie) {
		t.Helper()
		v := callback.Query()
		edit(v)
		r := h.do("GET", "/auth/callback?"+v.Encode(), nil, withCookie(cookies...))
		if r.status != http.StatusBadRequest || r.cookie(SessionCookie) != nil {
			t.Errorf("%s: want 400 without session, got %d %s", name, r.status, r.body)
		}
	}
	bad("no browser cookie", func(url.Values) {})
	bad("forged state", func(v url.Values) { v.Set("state", "forged") }, loginCookie)
	bad("unknown parameter", func(v url.Values) { v.Set("debug", "1") }, loginCookie)
	bad("other issuer", func(v url.Values) { v.Set("iss", "https://evil.example") }, loginCookie)
	bad("code too long", func(v url.Values) { v.Set("code", strings.Repeat("c", 2049)) }, loginCookie)
	bad("repeated code", func(v url.Values) { v["code"] = []string{"a", "b"} }, loginCookie)
	bad("no code", func(v url.Values) { v.Del("code") }, loginCookie)
	if r := h.do("GET", "/auth/login?next=/admin", nil); r.status != http.StatusBadRequest {
		t.Errorf("/auth/login takes no parameter: %d", r.status)
	}
	// The real callback still works once, then its state is spent.
	if r := h.do("GET", callback.String(), nil, withCookie(loginCookie)); r.status != http.StatusFound {
		t.Fatalf("valid callback: %d %s", r.status, r.body)
	}
	if r := h.do("GET", callback.String(), nil, withCookie(loginCookie)); r.status != http.StatusBadRequest {
		t.Fatalf("a state is used once: %d", r.status)
	}
	if !strings.Contains(h.log(), EventLoginFailed) {
		t.Fatal("failed sign-ins not logged")
	}
}

func TestGuardRefusals(t *testing.T) {
	h := newHarness(t, nil)
	cases := []struct {
		name   string
		header string
		status int
	}{
		{"anonymous", "", http.StatusUnauthorized},
		{"basic scheme", "Basic YWxpY2U6cHc=", http.StatusUnauthorized},
		{"empty bearer", "Bearer ", http.StatusUnauthorized},
		{"bad token", "Bearer not-a-token", http.StatusUnauthorized},
		{"no role", "Bearer " + h.idp.Access("erin"), http.StatusForbidden},
		{"other role", "Bearer " + h.idp.Access("erin", "admin"), http.StatusForbidden},
		{"valid", "Bearer " + h.idp.Access("erin", "user"), http.StatusOK},
		{"scheme case", "bearer " + h.idp.Access("erin", "user"), http.StatusOK},
	}
	for _, c := range cases {
		r := h.do("GET", "/v1/echo", nil, withHeader("Authorization", c.header), withHeader("X-Request-Id", "rid-"+strings.ReplaceAll(c.name, " ", "-")))
		if r.status != c.status {
			t.Errorf("%s: %d, want %d", c.name, r.status, c.status)
		}
		if r.status == http.StatusUnauthorized && r.header.Get("WWW-Authenticate") != `Bearer realm="api"` {
			t.Errorf("%s: 401 without the Bearer challenge", c.name)
		}
	}
	if !strings.Contains(h.log(), `"event":"auth.access.denied"`) || !strings.Contains(h.log(), `"request_id":"rid-no-role"`) {
		t.Fatal("refusals must be logged with the request id of the refused request")
	}
	if strings.Contains(h.log(), h.idp.Access("erin", "user")[:40]) {
		t.Fatal("a token reached the log")
	}
	// Bearer tokens never need the CSRF token.
	if r := h.do("POST", "/v1/echo", nil, withHeader("Authorization", "Bearer "+h.idp.Access("erin", "user"))); r.status != http.StatusOK {
		t.Fatalf("bearer change: %d", r.status)
	}
}

func TestProviderUnreachable(t *testing.T) {
	h := newHarness(t, nil)
	h.sessions.provider = NewProvider("http://127.0.0.1:1", "", http.DefaultClient)
	if r := h.do("GET", "/auth/login", nil); r.status != http.StatusServiceUnavailable {
		t.Fatalf("sign-in with the provider down: %d", r.status)
	}
}

// TestSessionHonoursTheSignedExpiry: the session refreshes when the signed
// exp of its access token is reached, whatever expires_in announces (absent,
// or longer than the token lives).
func TestSessionHonoursTheSignedExpiry(t *testing.T) {
	for name, reported := range map[string]time.Duration{"expires_in longer": time.Hour, "expires_in absent": -1} {
		t.Run(name, func(t *testing.T) {
			h := newHarness(t, nil)
			h.idp.AccessTTL = time.Minute
			h.idp.ReportedExpiresIn = reported
			session := h.login("frank", "user")
			*h.clock = 2 * time.Minute // past the signed exp, before what expires_in says
			if r := h.do("GET", "/v1/echo", nil, withCookie(session)); r.status != http.StatusOK {
				t.Fatalf("refresh after the signed expiry: %d %s", r.status, r.body)
			}
			if n := strings.Count(h.log(), EventTokenRefreshed); n != 1 {
				t.Fatalf("the session kept an expired access token: %d refresh", n)
			}
		})
	}
}

// TestLogoutRevokesTheCurrentRefreshToken: a logout that races with a
// refresh revokes the refresh token the refresh just obtained, never only its
// predecessor (both go through the locked session).
func TestLogoutRevokesTheCurrentRefreshToken(t *testing.T) {
	h := newHarness(t, nil)
	session := h.login("grace", "user")
	csrf := h.csrf(session)
	*h.clock = 10 * time.Minute
	h.idp.ResponseDelay = 300 * time.Millisecond
	done := make(chan int)
	go func() { done <- h.do("GET", "/v1/echo", nil, withCookie(session)).status }()
	time.Sleep(100 * time.Millisecond) // the refresh is in progress at the provider
	if r := h.do("POST", "/auth/logout", nil, withCookie(session), withHeader("X-CSRF-Token", csrf)); r.status != http.StatusNoContent {
		t.Fatalf("logout: %d %s", r.status, r.body)
	}
	<-done
	if n := h.idp.LiveRefreshTokens(); n != 0 {
		t.Fatalf("%d refresh token still valid at the provider after logout", n)
	}
}

// TestSessionEndsWhenIdleOrTooOld: the back itself ends a session idle for
// longer than its idle lifetime, or older than its absolute lifetime (ASVS
// V3.3.2), whatever the identity provider still accepts.
func TestSessionEndsWhenIdleOrTooOld(t *testing.T) {
	h := newHarness(t, nil)
	h.idp.AccessTTL = time.Hour
	active := h.login("henry", "user")
	idle := h.login("iris", "user")
	for _, step := range []time.Duration{20 * time.Minute, 40 * time.Minute} { // active every 20 min
		*h.clock = step
		if r := h.do("GET", "/v1/echo", nil, withCookie(active)); r.status != http.StatusOK {
			t.Fatalf("an active session ended at %s: %d", step, r.status)
		}
	}
	if r := h.do("GET", "/v1/echo", nil, withCookie(idle)); r.status != http.StatusUnauthorized {
		t.Fatalf("a session idle for 40 min must be ended: %d", r.status)
	}
	*h.clock = 61 * time.Minute // past the absolute lifetime of the harness (1 h)
	if r := h.do("GET", "/v1/echo", nil, withCookie(active)); r.status != http.StatusUnauthorized {
		t.Fatalf("a session older than its absolute lifetime must be ended: %d", r.status)
	}
}

// TestSignInAsksForARecentAuthentication (ASVS V3.3.2): every sign-in asks
// the provider for an authentication younger than SESSION_IDLE_TTL
// (max_age), so a provider session still open after the back session ended
// does not open a new one without the user authenticating again; an ID
// token whose auth_time is older is refused.
func TestSignInAsksForARecentAuthentication(t *testing.T) {
	h := newHarness(t, nil)
	h.login("fresh-user", "user")
	signIn := func() answer {
		t.Helper()
		start := h.do("GET", "/auth/login", nil)
		location, _ := url.Parse(start.header.Get("Location"))
		if got := location.Query().Get("max_age"); got != "1800" {
			t.Fatalf("max_age of the authorization request = %q, want 1800 (SESSION_IDLE_TTL)", got)
		}
		at := h.do("GET", location.String(), nil)
		return h.do("GET", at.header.Get("Location"), nil, withCookie(start.cookie("__Host-login")))
	}

	// Within max_age, the provider session signs the user in again at once.
	if r := signIn(); r.status != http.StatusFound || r.cookie(SessionCookie) == nil || h.idp.Reauthentications() != 0 {
		t.Fatalf("sign-in within max_age: %d, reauthentications %d", r.status, h.idp.Reauthentications())
	}
	// The back session ended by inactivity, the provider session is still open:
	// the provider must authenticate the user again.
	*h.clock += 31 * time.Minute
	if r := signIn(); r.status != http.StatusFound || r.cookie(SessionCookie) == nil {
		t.Fatalf("sign-in after the back session ended: %d %s", r.status, r.body)
	}
	if h.idp.Reauthentications() != 1 {
		t.Fatalf("the provider was not asked to authenticate the user again (%d)", h.idp.Reauthentications())
	}
	// A provider that ignores max_age: the stale auth_time is refused.
	h.idp.IgnoreMaxAge = true
	*h.clock += 31 * time.Minute
	if r := signIn(); r.status != http.StatusBadRequest || r.cookie(SessionCookie) != nil {
		t.Fatalf("an authentication older than max_age opened a session: %d", r.status)
	}
	if !strings.Contains(h.log(), "authentication older than max_age") {
		t.Fatal("refusal of a stale authentication not logged")
	}
	// Without auth_time the freshness rests on the provider (documented in
	// docs/security-baseline.md): the sign-in is accepted.
	h.idp.OmitAuthTime = true
	if r := signIn(); r.status != http.StatusFound || r.cookie(SessionCookie) == nil {
		t.Fatalf("sign-in with an ID token without auth_time: %d %s", r.status, r.body)
	}
}

// TestIssuerWithATrailingSlash: an issuer that ends with "/" is kept exactly
// (OpenID Connect Core § 3.1.3.7: iss matches it exactly); only the discovery
// address drops the slash (OpenID Connect Discovery § 4).
func TestIssuerWithATrailingSlash(t *testing.T) {
	h := newHarness(t, nil, func(p *oidctest.Provider) { p.Issuer = p.URL + "/" })
	session := h.login("slash-user", "user")
	if r := h.do("GET", "/v1/echo", nil, withCookie(session)); r.status != http.StatusOK {
		t.Fatalf("web session with an issuer ending with /: %d %s", r.status, r.body)
	}
	exact := h.idp.Token(h.idp.AccessClaims("slash-api", "user"))
	if r := h.do("GET", "/v1/echo", nil, withHeader("Authorization", "Bearer "+exact)); r.status != http.StatusOK {
		t.Fatalf("token whose iss is exactly the configured issuer: %d %s", r.status, r.body)
	}
	other := h.idp.AccessClaims("slash-api", "user")
	other["iss"] = h.idp.URL // the same address without the slash: another issuer
	if r := h.do("GET", "/v1/echo", nil, withHeader("Authorization", "Bearer "+h.idp.Token(other))); r.status != http.StatusUnauthorized {
		t.Fatalf("token of another issuer (no trailing slash) accepted: %d", r.status)
	}
}

// TestExpiredSessionIsDeletedWhenRead (docs/security-baseline.md, inventory):
// presenting the cookie of an expired session deletes its row, refresh token
// included, without waiting for a new sign-in to purge it.
func TestExpiredSessionIsDeletedWhenRead(t *testing.T) {
	pool := dbtest.Pool(t)
	h := newHarness(t, NewPostgres(pool))
	now := time.Now()
	hash := digest("expired-session-cookie")
	err := h.sessions.store.CreateSession(context.Background(), Session{IDHash: hash, CSRFToken: "c",
		Identity: Identity{Issuer: h.idp.Issuer, Subject: "expired-user"}, RefreshToken: "refresh-of-an-expired-session",
		AccessExpires: now.Add(-time.Hour), Expires: now.Add(-time.Minute), LastSeen: now.Add(-2 * time.Minute)})
	if err != nil {
		t.Fatal(err)
	}
	info := h.do("GET", "/auth/session", nil, withCookie(&http.Cookie{Name: SessionCookie, Value: "expired-session-cookie"})).json(t)
	if info["authenticated"] != false {
		t.Fatalf("an expired session was accepted: %v", info)
	}
	var left int
	if err := pool.QueryRow(context.Background(), "SELECT count(*) FROM web_sessions WHERE id_hash = $1", hash).Scan(&left); err != nil {
		t.Fatal(err)
	}
	if left != 0 {
		t.Fatal("the expired session (and its refresh token) is still stored after its cookie was read")
	}
}

// TestRegularActivityKeepsTheSessionOpen (ASVS V3.3.2): with an idle time of
// one minute and a long access token, a request every 20 seconds keeps the
// session open for minutes; one minute and more without a request ends it.
func TestRegularActivityKeepsTheSessionOpen(t *testing.T) {
	pool := dbtest.Pool(t)
	h := newHarness(t, NewPostgres(pool), func(p *oidctest.Provider) { p.AccessTTL = time.Hour })
	h.sessions.cfg.IdleTTL = time.Minute
	session := h.login("active-user", "user")
	for i := range 12 { // four minutes of activity
		*h.clock += 20 * time.Second
		if r := h.do("GET", "/v1/echo", nil, withCookie(session)); r.status != http.StatusOK {
			t.Fatalf("request %d, 20 s after the previous one: %d (an active session ended)", i+1, r.status)
		}
	}
	*h.clock += 61 * time.Second
	if r := h.do("GET", "/v1/echo", nil, withCookie(session)); r.status != http.StatusUnauthorized {
		t.Fatalf("61 s without a request: %d, want the session ended", r.status)
	}
	var left int
	if err := pool.QueryRow(context.Background(), "SELECT count(*) FROM web_sessions WHERE subject = 'active-user'").Scan(&left); err != nil || left != 0 {
		t.Fatalf("the idle session is still stored: %d %v", left, err)
	}
}
