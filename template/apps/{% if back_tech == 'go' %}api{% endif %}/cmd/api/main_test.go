package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
	"sync"
	"syscall"
	"testing"
	"time"

	"api/internal/platform/config"
	"api/internal/platform/db"
	"api/internal/platform/dbtest"
	"api/internal/platform/oidctest"
)

// contractRoutes are the operations of apps/api/openapi.yaml (full profile),
// HEAD included for every GET.
var contractRoutes = []string{
	"GET /auth/callback", "HEAD /auth/callback", "GET /auth/login", "HEAD /auth/login", "POST /auth/logout",
	"GET /auth/session", "HEAD /auth/session", "GET /healthz", "HEAD /healthz", "GET /readyz", "HEAD /readyz",
	"DELETE /v1/me", "GET /v1/me", "HEAD /v1/me",
	// example:begin (make remove-example deletes this block)
	"GET /v1/notes", "HEAD /v1/notes", "POST /v1/notes",
	"DELETE /v1/notes/{id}", "GET /v1/notes/{id}", "HEAD /v1/notes/{id}", "PATCH /v1/notes/{id}",
	// example:end
}

func testConfig(t *testing.T, env map[string]string) config.Config {
	t.Helper()
	base := map[string]string{"DATABASE_URL": "postgres://app:x@127.0.0.1:1/app", "OIDC_ISSUER": "http://127.0.0.1:1",
		"OIDC_AUDIENCE": "app-api", "OIDC_CLIENT_ID": "app"}
	for k, v := range env {
		base[k] = v
	}
	cfg, err := config.Load(func(k string) string { return base[k] })
	if err != nil {
		t.Fatal(err)
	}
	return cfg
}

// TestSingleEntryPointWiresTheContract: build is the only composition point;
// it serves exactly the routes of the contract, and every route that is not
// public refuses an anonymous caller (deny by default, AUT-2).
func TestSingleEntryPointWiresTheContract(t *testing.T) {
	cfg := testConfig(t, nil)
	pool := dbtest.Open(t, cfg.DatabaseURL, db.Options{})
	a := build(cfg, slog.New(slog.DiscardHandler), pool)
	var got []string
	for _, r := range a.router.Inventory() {
		got = append(got, r.Method+" "+r.Path)
	}
	if strings.Join(got, ",") != strings.Join(sorted(contractRoutes), ",") {
		t.Fatalf("served routes differ from the contract:\n got  %v\n want %v", got, sorted(contractRoutes))
	}
	public := map[string]bool{"/healthz": true, "/readyz": true, "/auth/login": true, "/auth/callback": true, "/auth/logout": true, "/auth/session": true}
	for _, r := range a.router.Inventory() {
		if public[r.Path] {
			continue
		}
		path := strings.Replace(r.Path, "{id}", "0b8f9e3a-1c2d-4e5f-8a9b-0c1d2e3f4a5b", 1)
		rec := httptest.NewRecorder()
		a.handler.ServeHTTP(rec, httptest.NewRequest(r.Method, path, nil))
		if rec.Code != http.StatusUnauthorized {
			t.Errorf("anonymous %s %s: %d, want 401", r.Method, r.Path, rec.Code)
		}
	}
	if a.metrics != nil {
		t.Fatal("metrics are off unless METRICS_ENABLED=true")
	}
	if a := build(testConfig(t, map[string]string{"METRICS_ENABLED": "true"}), slog.New(slog.DiscardHandler), pool); a.metrics == nil {
		t.Fatal("METRICS_ENABLED=true must enable the metrics")
	}
}

func TestRunRefusesABadConfigurationOrCommand(t *testing.T) {
	var out bytes.Buffer
	if err := run(context.Background(), nil, func(string) string { return "" }, &out); err == nil || !strings.Contains(err.Error(), "DATABASE_URL is required") {
		t.Fatalf("missing configuration: %v", err)
	}
	env := map[string]string{"DATABASE_URL": "postgres://app:x@127.0.0.1:1/app", "OIDC_ISSUER": "http://127.0.0.1:1", "OIDC_AUDIENCE": "a", "OIDC_CLIENT_ID": "c"}
	if err := run(context.Background(), []string{"drop-everything"}, func(k string) string { return env[k] }, &out); err == nil {
		t.Fatal("unknown command accepted")
	}
}

// TestMigrateNeedsOnlyTheDatabase: the migrate step of a deployment (README,
// Déployer) runs with DATABASE_URL alone, on an empty database, twice.
func TestMigrateNeedsOnlyTheDatabase(t *testing.T) {
	env := map[string]string{"DATABASE_URL": dbtest.URL(t)}
	for range 2 {
		var out bytes.Buffer
		if err := run(context.Background(), []string{"migrate"}, func(k string) string { return env[k] }, &out); err != nil {
			t.Fatalf("migrate with DATABASE_URL only: %v\n%s", err, out.String())
		}
		if !strings.Contains(out.String(), "migrations applied") {
			t.Fatalf("migrate output: %s", out.String())
		}
	}
	var out bytes.Buffer
	if err := run(context.Background(), []string{"migrate"}, func(string) string { return "" }, &out); err == nil || !strings.Contains(err.Error(), "DATABASE_URL is required") {
		t.Fatalf("migrate without DATABASE_URL: %v", err)
	}
}

func sorted(v []string) []string {
	out := append([]string(nil), v...)
	for i := range out {
		for j := i + 1; j < len(out); j++ {
			a, b := strings.SplitN(out[i], " ", 2), strings.SplitN(out[j], " ", 2)
			if a[1] > b[1] || (a[1] == b[1] && a[0] > b[0]) {
				out[i], out[j] = out[j], out[i]
			}
		}
	}
	return out
}

// process is the back started as a real process, as in production.
type process struct {
	t      *testing.T
	cmd    *exec.Cmd
	url    string
	stdout *bytes.Buffer
	mu     *sync.Mutex
	ready  time.Duration
	exited chan error
}

func buildBinary(t *testing.T) string {
	t.Helper()
	bin := filepath.Join(t.TempDir(), "api")
	if runtime.GOOS == "windows" {
		bin += ".exe" // os/exec finds a program there by its extension
	}
	cmd := exec.Command("go", "build", "-o", bin, ".")
	cmd.Env = append(os.Environ(), "CGO_ENABLED=0")
	if out, err := cmd.CombinedOutput(); err != nil {
		t.Fatalf("go build: %v\n%s", err, out)
	}
	return bin
}

func freePort(t *testing.T) int {
	t.Helper()
	ln, err := (&net.ListenConfig{}).Listen(context.Background(), "tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = ln.Close() }()
	return ln.Addr().(*net.TCPAddr).Port
}

func start(t *testing.T, bin string, env ...string) *process {
	t.Helper()
	port := freePort(t)
	p := &process{t: t, url: fmt.Sprintf("http://127.0.0.1:%d", port), stdout: &bytes.Buffer{}, mu: &sync.Mutex{}, exited: make(chan error, 1)}
	p.cmd = exec.Command(bin)
	p.cmd.Env = append(env, fmt.Sprintf("PORT=%d", port), "PUBLIC_BASE_URL="+p.url)
	p.cmd.Stdout = lockedBuffer{p.mu, p.stdout}
	p.cmd.Stderr = lockedBuffer{p.mu, p.stdout}
	began := time.Now()
	if err := p.cmd.Start(); err != nil {
		t.Fatal(err)
	}
	go func() { p.exited <- p.cmd.Wait() }()
	t.Cleanup(func() { _ = p.cmd.Process.Kill() })
	client := &http.Client{Timeout: time.Second}
	for time.Since(began) < 10*time.Second {
		if resp, err := client.Get(p.url + "/readyz"); err == nil {
			_ = resp.Body.Close()
			if resp.StatusCode == http.StatusOK {
				p.ready = time.Since(began)
				return p
			}
		}
		time.Sleep(2 * time.Millisecond) // polling an external process, finely enough to time a start
	}
	t.Fatalf("not ready within 10 s; output:\n%s", p.output())
	return nil
}

func (p *process) output() string {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.stdout.String()
}

// stop sends SIGTERM and returns how long the clean exit took.
func (p *process) stop() time.Duration {
	p.t.Helper()
	began := time.Now()
	_ = p.cmd.Process.Signal(syscall.SIGTERM)
	select {
	case err := <-p.exited:
		if err != nil {
			p.t.Fatalf("exit after SIGTERM: %v\n%s", err, p.output())
		}
	case <-time.After(10 * time.Second):
		p.t.Fatal("no exit 10 s after SIGTERM")
	}
	return time.Since(began)
}

type lockedBuffer struct {
	mu *sync.Mutex
	b  *bytes.Buffer
}

func (w lockedBuffer) Write(p []byte) (int, error) {
	w.mu.Lock()
	defer w.mu.Unlock()
	return w.b.Write(p)
}

// noRedirect is a client that keeps every redirection.
var noRedirect = &http.Client{Timeout: 5 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}

// reply is a whole answer, its body already read and closed.
type reply struct {
	StatusCode int
	Header     http.Header
	cookies    []*http.Cookie
}

func get(t *testing.T, target string, cookies ...*http.Cookie) (reply, []byte) {
	t.Helper()
	req, _ := http.NewRequest(http.MethodGet, target, nil)
	for _, c := range cookies {
		req.AddCookie(c)
	}
	resp, err := noRedirect.Do(req)
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = resp.Body.Close() }()
	body, _ := io.ReadAll(resp.Body)
	return reply{resp.StatusCode, resp.Header, resp.Cookies()}, body
}

func cookie(resp reply, name string) *http.Cookie {
	for _, c := range resp.cookies {
		if c.Name == name {
			return c
		}
	}
	return nil
}

// TestStartStopAndRestart: the back starts, exits with 0 on SIGTERM, writes JSON lines only, and a web session opened
// before a restart is still valid after it (PRF-5: no state kept in memory).
func TestStartStopAndRestart(t *testing.T) {
	dbURL := dbtest.URL(t)
	idp := oidctest.New(t, "app-api", "app")
	bin := buildBinary(t)
	env := []string{"DATABASE_URL=" + dbURL, "OIDC_ISSUER=" + idp.URL, "OIDC_AUDIENCE=app-api", "OIDC_CLIENT_ID=app",
		"WEB_APP_URL=http://localhost:3000", "METRICS_ENABLED=false"}

	// The one-second ceiling (PRF-1) is asserted by TestConformance, which
	// starts the back with nothing else running; here tests run in parallel.
	first := start(t, bin, env...)
	idp.SignInAs("restart-user", "user")
	login, _ := get(t, first.url+"/auth/login")
	at, _ := get(t, login.Header.Get("Location"))
	back, body := get(t, at.Header.Get("Location"), cookie(login, "__Host-login"))
	session := cookie(back, "__Host-session")
	if back.StatusCode != http.StatusFound || session == nil {
		t.Fatalf("sign-in: %d %s", back.StatusCode, body)
	}
	stopped := first.stop()
	writeReference(t, first.ready, stopped)
	if stopped > 2*time.Second {
		t.Fatalf("idle back stopped %s after SIGTERM: a connection kept it waiting", stopped)
	}

	second := start(t, bin, env...)
	resp, body := get(t, second.url+"/auth/session", session)
	var info map[string]any
	_ = json.Unmarshal(body, &info)
	if resp.StatusCode != http.StatusOK || info["authenticated"] != true {
		t.Fatalf("session lost by the restart: %d %s", resp.StatusCode, body)
	}
	// ASVS V14.3.3: the real server exposes no version of its components.
	for _, h := range []string{"Server", "X-Powered-By"} {
		if v := resp.Header.Get(h); v != "" {
			t.Errorf("%s header exposed: %q", h, v)
		}
	}
	req, _ := http.NewRequest(http.MethodGet, second.url+"/v1/me", nil)
	req.AddCookie(session)
	me, err := noRedirect.Do(req)
	if err != nil || me.StatusCode != http.StatusOK {
		t.Fatalf("protected route with the session after the restart: %v %v", me, err)
	}
	_ = me.Body.Close()
	second.stop()
	for _, p := range []*process{first, second} {
		sc := bufio.NewScanner(strings.NewReader(p.output()))
		for sc.Scan() {
			var line map[string]any
			if json.Unmarshal(sc.Bytes(), &line) != nil {
				t.Fatalf("a log line is not a JSON object: %q", sc.Text())
			}
		}
		if strings.Contains(p.output(), session.Value) {
			t.Fatal("the session value reached the log")
		}
	}
}

// writeReference records the start-up and stop times (PRF-1 reference) when
// PERF_REPORT names a file.
func writeReference(t *testing.T, ready, stop time.Duration) {
	t.Helper()
	t.Logf("PRF-1: ready in %s, clean stop on SIGTERM in %s", ready, stop)
	if f := os.Getenv("PERF_REPORT"); f != "" {
		line := fmt.Sprintf("ready_ms=%d stop_ms=%d\n", ready.Milliseconds(), stop.Milliseconds())
		if err := os.WriteFile(f, []byte(line), 0o600); err != nil {
			t.Fatal(err)
		}
	}
}

// TestStopIsBoundedWhileAQueryWaitsForALock: an account deletion blocked by
// a PostgreSQL lock does not keep the back alive after SIGTERM beyond
// SHUTDOWN_GRACE: its query is cancelled, the pool closes, the process exits.
// (Account routes, not the notes example: make remove-example keeps this test.)
func TestStopIsBoundedWhileAQueryWaitsForALock(t *testing.T) {
	dbURL := dbtest.URL(t)
	idp := oidctest.New(t, "app-api", "app")
	bin := buildBinary(t)
	p := start(t, bin, "DATABASE_URL="+dbURL, "OIDC_ISSUER="+idp.URL, "OIDC_AUDIENCE=app-api", "OIDC_CLIENT_ID=app",
		"WEB_APP_URL=http://localhost:3000", "METRICS_ENABLED=false", "SHUTDOWN_GRACE=500ms")
	token := idp.Token(idp.AccessClaims("lock-user", "user"))
	call := func(method, target, body string) (int, map[string]any) {
		req, _ := http.NewRequest(method, p.url+target, strings.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+token)
		req.Header.Set("Content-Type", "application/json")
		resp, err := http.DefaultClient.Do(req)
		if err != nil {
			return 0, nil
		}
		defer func() { _ = resp.Body.Close() }()
		var out map[string]any
		_ = json.NewDecoder(resp.Body).Decode(&out)
		return resp.StatusCode, out
	}
	if status, me := call(http.MethodGet, "/v1/me", ""); status != http.StatusOK {
		t.Fatalf("register the account: %d %v", status, me)
	}
	// Another transaction holds the row: the deletion waits for its lock.
	pool := dbtest.Open(t, dbURL, db.Options{})
	tx, err := pool.Begin(context.Background())
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = tx.Rollback(context.Background()) }()
	if _, err := tx.Exec(context.Background(), "SELECT 1 FROM users WHERE subject = 'lock-user' FOR UPDATE"); err != nil {
		t.Fatal(err)
	}
	go call(http.MethodDelete, "/v1/me", "")
	time.Sleep(300 * time.Millisecond) // the deletion is now waiting for the lock
	began := time.Now()
	_ = p.cmd.Process.Signal(syscall.SIGTERM)
	select {
	case err := <-p.exited:
		if err == nil {
			t.Error("a stop that cancelled a request must exit with an error status")
		}
	case <-time.After(5 * time.Second):
		t.Fatalf("the back still runs 5 s after SIGTERM, grace 500ms, while a query waits for a lock:\n%s", p.output())
	}
	if took := time.Since(began); took > 2*time.Second {
		t.Fatalf("stop took %s with a grace of 500ms", took)
	}
	if !strings.Contains(p.output(), "cancelled") {
		t.Fatalf("the cancelled request is not reported:\n%s", p.output())
	}
}
