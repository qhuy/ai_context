package web

import (
	"bytes"
	"context"
	"encoding/json"
	"log/slog"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"api/internal/platform/logging"
)

type denyAll struct{}

func (denyAll) Protect(_ Access, _ http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusUnauthorized) })
}

type observed struct{ calls []string }

func (o *observed) Observe(method, route string, status int) {
	o.calls = append(o.calls, method+" "+route+" "+http.StatusText(status))
}

func newChain(t *testing.T, logs *bytes.Buffer, obs Observer) (http.Handler, *Router) {
	t.Helper()
	rt := NewRouter(denyAll{})
	ok := func(w http.ResponseWriter, r *http.Request) {
		JSON(w, http.StatusOK, map[string]string{"id": r.PathValue("id")})
	}
	rt.Handle(
		Route{Method: http.MethodGet, Path: "/healthz", Access: Public(), Handler: ok},
		Route{Method: http.MethodGet, Path: "/v1/items/{id}", Access: Public(), Handler: ok},
		Route{Method: http.MethodPost, Path: "/v1/items/{id}", Access: Role("user"), Handler: ok},
		Route{Method: http.MethodGet, Path: "/panic", Access: Public(), Handler: func(http.ResponseWriter, *http.Request) { panic("boom secret") }},
	)
	log := logging.New(logs, "info")
	return Chain(ChainConfig{Log: log, AllowedOrigins: []string{"http://localhost:3000"}, Metrics: obs}, rt), rt
}

func call(h http.Handler, method, path string, header ...string) *httptest.ResponseRecorder {
	req := httptest.NewRequest(method, path, nil)
	for i := 0; i+1 < len(header); i += 2 {
		req.Header.Set(header[i], header[i+1])
	}
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

func TestRouting(t *testing.T) {
	var logs bytes.Buffer
	obs := &observed{}
	h, rt := newChain(t, &logs, obs)
	if r := call(h, "GET", "/v1/items/42"); r.Code != 200 || !strings.Contains(r.Body.String(), `"id":"42"`) {
		t.Fatalf("path value: %d %s", r.Code, r.Body)
	}
	if r := call(h, "HEAD", "/v1/items/42"); r.Code != 200 {
		t.Fatalf("HEAD is served by GET: %d", r.Code)
	}
	if r := call(h, "POST", "/v1/items/42"); r.Code != 401 {
		t.Fatalf("protected route without the guard: %d", r.Code)
	}
	for _, p := range []string{"/nope", "/v1/items", "/v1/items/", "/v1/items/42/x", "/v1//items/42", "/healthz/"} {
		if r := call(h, "GET", p); r.Code != 404 || r.Header().Get("Content-Type") != "application/problem+json" {
			t.Errorf("%s: %d %s", p, r.Code, r.Header().Get("Content-Type"))
		}
	}
	r := call(h, "DELETE", "/v1/items/42")
	if r.Code != 405 || r.Header().Get("Allow") != "GET, HEAD, POST" || !strings.Contains(r.Body.String(), "method_not_allowed") {
		t.Fatalf("405: %d %q %s", r.Code, r.Header().Get("Allow"), r.Body)
	}
	if !strings.Contains(strings.Join(obs.calls, ";"), "GET /v1/items/{id} OK") || !strings.Contains(strings.Join(obs.calls, ";"), "GET unmatched Not Found") {
		t.Fatalf("metrics labels use the route pattern: %v", obs.calls)
	}
	want := []string{"GET /healthz", "HEAD /healthz", "GET /panic", "HEAD /panic", "GET /v1/items/{id}", "HEAD /v1/items/{id}", "POST /v1/items/{id}"}
	var got []string
	for _, r := range rt.Inventory() {
		got = append(got, r.Method+" "+r.Path)
	}
	if strings.Join(got, ",") != strings.Join(want, ",") {
		t.Fatalf("inventory: %v", got)
	}
	file := filepath.Join(t.TempDir(), "routes.jsonl")
	if err := rt.WriteInventory(file); err != nil {
		t.Fatal(err)
	}
	raw, _ := os.ReadFile(file)
	lines := strings.Split(strings.TrimSpace(string(raw)), "\n")
	var first map[string]string
	if len(lines) != len(want) || json.Unmarshal([]byte(lines[0]), &first) != nil || first["path"] != "/healthz" {
		t.Fatalf("routes file: %s", raw)
	}
}

func TestRegistrationRefusesMistakes(t *testing.T) {
	for name, routes := range map[string][]Route{
		"no access rule": {{Method: "GET", Path: "/x", Handler: func(http.ResponseWriter, *http.Request) {}}},
		"twice":          {{Method: "GET", Path: "/x", Access: Public()}, {Method: "GET", Path: "/x", Access: Public()}},
	} {
		func() {
			defer func() {
				if recover() == nil {
					t.Errorf("%s: registration accepted", name)
				}
			}()
			NewRouter(denyAll{}).Handle(routes...)
		}()
	}
}

func TestChainHeadersCORSAndRecovery(t *testing.T) {
	var logs bytes.Buffer
	h, _ := newChain(t, &logs, nil)
	r := call(h, "GET", "/healthz", "Origin", "http://localhost:3000", "X-Request-Id", "abc-123")
	for k, v := range map[string]string{"X-Content-Type-Options": "nosniff", "X-Frame-Options": "DENY", "Referrer-Policy": "no-referrer",
		"Access-Control-Allow-Origin": "http://localhost:3000", "Access-Control-Allow-Credentials": "true", "X-Request-Id": "abc-123", "Cache-Control": "no-store",
		"Content-Disposition": `attachment; filename="api.json"`} {
		if r.Header().Get(k) != v {
			t.Errorf("%s = %q, want %q", k, r.Header().Get(k), v)
		}
	}
	if r := call(h, "GET", "/healthz", "Origin", "https://evil.example", "X-Request-Id", "bad id with spaces"); r.Header().Get("Access-Control-Allow-Origin") != "" ||
		r.Header().Get("X-Request-Id") == "bad id with spaces" || len(r.Header().Get("X-Request-Id")) != 36 {
		t.Fatalf("other origin granted or unsafe request id kept: %v", r.Header())
	}
	pre := call(h, "OPTIONS", "/v1/items/1", "Origin", "http://localhost:3000", "Access-Control-Request-Method", "PATCH")
	if pre.Code != 204 || pre.Header().Get("Access-Control-Allow-Methods") != "GET, POST, PATCH, DELETE" || !strings.Contains(pre.Header().Get("Access-Control-Allow-Headers"), "X-CSRF-Token") {
		t.Fatalf("preflight: %d %v", pre.Code, pre.Header())
	}
	if pre := call(h, "OPTIONS", "/v1/items/1", "Origin", "https://evil.example", "Access-Control-Request-Method", "PATCH"); pre.Header().Get("Access-Control-Allow-Methods") != "" {
		t.Fatal("preflight of another origin granted")
	}
	panicked := call(h, "GET", "/panic")
	if panicked.Code != 500 || strings.Contains(panicked.Body.String(), "boom") || !strings.Contains(panicked.Body.String(), "internal_error") {
		t.Fatalf("panic: %d %s", panicked.Code, panicked.Body)
	}
	if !strings.Contains(logs.String(), `"msg":"request"`) || !strings.Contains(logs.String(), "panic while serving") {
		t.Fatalf("access log or panic not logged: %s", logs.String())
	}
	big := httptest.NewRequest("POST", "/v1/items/1", strings.NewReader("x"))
	big.ContentLength = 1 << 20
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, big)
	if rec.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("announced body over 64 KiB: %d", rec.Code)
	}
}

func TestLimiterBlocksProgressively(t *testing.T) {
	l := NewLimiter(3, time.Minute, "X-Forwarded-For")
	now := time.Unix(1000, 0)
	l.now = func() time.Time { return now }
	for i := range 3 {
		if ok, _ := l.Allow("a"); !ok {
			t.Fatalf("call %d refused within the burst", i)
		}
	}
	ok, first := l.Allow("a")
	_, second := l.Allow("a")
	_, third := l.Allow("a")
	if ok || first < 1 || second <= first || third <= second {
		t.Fatalf("refusals must block longer and longer: %d %d %d", first, second, third)
	}
	if ok, _ := l.Allow("b"); !ok {
		t.Fatal("another client has its own budget")
	}
	now = now.Add(10 * time.Minute)
	if ok, _ := l.Allow("a"); !ok {
		t.Fatal("the budget comes back after the window and the block")
	}
	req := httptest.NewRequest("GET", "/", nil)
	req.RemoteAddr = "10.0.0.1:1234"
	req.Header.Set("X-Forwarded-For", "6.6.6.6, 203.0.113.7")
	if ip := l.ClientIP(req); ip != "203.0.113.7" {
		t.Fatalf("trusted proxy header: the last value is the one the proxy appended, got %s", ip)
	}
	if ip := NewLimiter(1, time.Minute, "").ClientIP(req); ip != "10.0.0.1" {
		t.Fatalf("without a trusted header, the peer address: %s", ip)
	}
	rec := httptest.NewRecorder()
	tight := NewLimiter(1, time.Minute, "")
	tight.Limit(rec, req)
	rec = httptest.NewRecorder()
	if tight.Limit(rec, req) || rec.Code != 429 || rec.Header().Get("Retry-After") == "" {
		t.Fatalf("429 with Retry-After: %d %v", rec.Code, rec.Header())
	}
	for i := range maxClients + 10 {
		l.Allow(string(rune(i)))
	}
	if len(l.clients) > maxClients {
		t.Fatalf("the limiter memory is bounded: %d clients", len(l.clients))
	}
}

func TestServerStopsGracefully(t *testing.T) {
	ln, err := (&net.ListenConfig{}).Listen(context.Background(), "tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	done := make(chan error, 1)
	s := NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(204) }), slog.New(slog.DiscardHandler), time.Second)
	go func() { done <- s.Serve(ctx, ln) }()
	resp, err := http.Get("http://" + ln.Addr().String())
	if err != nil || resp.StatusCode != 204 {
		t.Fatalf("serve: %v", err)
	}
	_ = resp.Body.Close()
	cancel()
	select {
	case err := <-done:
		if err != nil {
			t.Fatalf("graceful stop: %v", err)
		}
	case <-time.After(3 * time.Second):
		t.Fatal("the server did not stop")
	}
	if s.srv.ReadHeaderTimeout == 0 || s.srv.ReadTimeout == 0 || s.srv.WriteTimeout == 0 || s.srv.IdleTimeout == 0 {
		t.Fatal("every server timeout is set")
	}
}

// TestServerStopIsBoundedByTheGrace: a request still running when the grace
// period ends is cancelled (its context ends, so its SQL query is cancelled)
// and its connection closed: the stop never waits beyond the grace period.
func TestServerStopIsBoundedByTheGrace(t *testing.T) {
	ln, err := (&net.ListenConfig{}).Listen(context.Background(), "tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	started, cancelled := make(chan struct{}), make(chan struct{})
	blocked := http.HandlerFunc(func(_ http.ResponseWriter, r *http.Request) {
		close(started)
		<-r.Context().Done() // a query waiting for a lock, until its context ends
		close(cancelled)
	})
	ctx, cancel := context.WithCancel(context.Background())
	done := make(chan error, 1)
	s := NewServer(blocked, slog.New(slog.DiscardHandler), 300*time.Millisecond)
	go func() { done <- s.Serve(ctx, ln) }()
	go func() {
		if resp, err := http.Get("http://" + ln.Addr().String()); err == nil {
			_ = resp.Body.Close()
		}
	}()
	<-started
	began := time.Now()
	cancel()
	select {
	case <-cancelled:
	case <-time.After(2 * time.Second):
		t.Fatal("the request still running after the grace period was not cancelled")
	}
	select {
	case err := <-done:
		if err == nil {
			t.Fatal("a stop that cancelled requests must report it")
		}
	case <-time.After(2 * time.Second):
		t.Fatal("the server did not stop")
	}
	if took := time.Since(began); took > time.Second {
		t.Fatalf("stop took %s, grace 300ms", took)
	}
}

// TestServerClosesFreshConnectionsAtStop: a connection accepted without any
// request must not delay the stop (net/http waits five seconds for it).
func TestServerClosesFreshConnectionsAtStop(t *testing.T) {
	ln, err := (&net.ListenConfig{}).Listen(context.Background(), "tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	done := make(chan error, 1)
	s := NewServer(http.NotFoundHandler(), slog.New(slog.DiscardHandler), 8*time.Second)
	go func() { done <- s.Serve(ctx, ln) }()
	conn, err := (&net.Dialer{}).DialContext(ctx, "tcp", ln.Addr().String())
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = conn.Close() }()
	for range 100 { // until the server has accepted it
		s.mu.Lock()
		n := len(s.fresh)
		s.mu.Unlock()
		if n == 1 {
			break
		}
		time.Sleep(5 * time.Millisecond) // polling the server state
	}
	began := time.Now()
	cancel()
	if err := <-done; err != nil {
		t.Fatal(err)
	}
	if took := time.Since(began); took > time.Second {
		t.Fatalf("stop took %s: a connection without request kept the server waiting", took)
	}
}

func TestWrapLimitsAPublicRoute(t *testing.T) {
	h := NewLimiter(2, time.Minute, "").Wrap(func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusOK) })
	codes := []int{}
	for range 3 {
		rec := httptest.NewRecorder()
		h(rec, httptest.NewRequest("GET", "/healthz", nil))
		codes = append(codes, rec.Code)
	}
	if codes[0] != 200 || codes[1] != 200 || codes[2] != 429 {
		t.Fatalf("budget of 2, then 429: %v", codes)
	}
}

// TestEveryAnswerIsLoggedAndCounted: answers written before the router (a
// panic, a body too large, a CORS preflight) get their own access log line,
// with their request id and status, and their metric.
func TestEveryAnswerIsLoggedAndCounted(t *testing.T) {
	var logs bytes.Buffer
	obs := &observed{}
	h, _ := newChain(t, &logs, obs)
	call(h, "GET", "/panic", "X-Request-Id", "rid-panic")
	big := httptest.NewRequest("POST", "/v1/items/1", strings.NewReader("x"))
	big.ContentLength = 1 << 20
	big.Header.Set("X-Request-Id", "rid-big")
	h.ServeHTTP(httptest.NewRecorder(), big)
	call(h, "OPTIONS", "/v1/items/1", "Origin", "http://localhost:3000", "Access-Control-Request-Method", "PATCH", "X-Request-Id", "rid-preflight")
	want := map[string]float64{"rid-panic": 500, "rid-big": 413, "rid-preflight": 204}
	for _, line := range strings.Split(strings.TrimSpace(logs.String()), "\n") {
		var e map[string]any
		if json.Unmarshal([]byte(line), &e) != nil || e["msg"] != "request" {
			continue
		}
		if status, ok := want[e["request_id"].(string)]; ok && e["status"] == status {
			delete(want, e["request_id"].(string))
		}
	}
	if len(want) != 0 {
		t.Fatalf("answers without their access log line: %v\n%s", want, logs.String())
	}
	if len(obs.calls) != 3 {
		t.Fatalf("each answer is counted once: %v", obs.calls)
	}
}

// TestRouterRefusesUndeclaredQueryParameters (SEC-1, ASVS V5.1.1): a query
// parameter that the route does not declare, a repeated one or an unreadable
// query string is refused with 400 bad_request, after the access rule.
func TestRouterRefusesUndeclaredQueryParameters(t *testing.T) {
	ok := func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusNoContent) }
	rt := NewRouter(denyAll{})
	rt.Handle(
		Route{Method: http.MethodGet, Path: "/list", Access: Public(), Query: []string{"limit", "cursor"}, Handler: ok},
		Route{Method: http.MethodGet, Path: "/plain", Access: Public(), Handler: ok},
		Route{Method: http.MethodGet, Path: "/private", Access: Role("user"), Handler: ok},
	)
	for target, want := range map[string]int{
		"/plain": 204, "/plain?debug=1": 400, "/list": 204, "/list?limit=1&cursor=a": 204,
		"/list?debug=1": 400, "/list?limit=1&limit=100": 400, "/list?limit=1;x=2": 400, "/list?limit=%zz": 400,
		"/private?debug=1": 401,
	} {
		r := call(rt, "GET", target)
		if r.Code != want {
			t.Errorf("%s: %d, want %d", target, r.Code, want)
		}
		if want == 400 && !strings.Contains(r.Body.String(), `"code":"bad_request"`) {
			t.Errorf("%s: %s, want the code bad_request", target, r.Body)
		}
	}
}
