// Command fakeserver is the minimal back used to prove the conformance suite
// (core/starter-api-contract, CTR-4): the conforming version must pass the
// suite, every --defect variant must fail it under the requirement it breaks,
// and --no-notes serves the contract without the example module (profile core).
//
// It is a test fixture of the template, never generated into a project: real
// backs check tokens with a maintained library (stack-auth.md). Standard
// library only, state in memory.
package main

import (
	"context"
	"errors"
	"flag"
	"fmt"
	"log/slog"
	"net"
	"net/http"
	"net/url"
	"os"
	"os/signal"
	"path/filepath"
	"runtime"
	"strings"
	"sync"
	"sync/atomic"
	"syscall"
	"time"
)

var defects = map[string]bool{}

func has(defect string) bool { return defects[defect] }

var knownDefects = []string{
	"expired-accepted", "nbf-ignored", "signature-ignored", "issuer-ignored", "audience-ignored",
	"alg-none-accepted", "hs256-accepted", "jwks-cached-forever", "www-authenticate-missing",
	"notes-public", "role-ignored", "owner-ignored", "not-registered", "account-kept",
	"cookie-readable", "cookie-not-secure", "csrf-ignored", "state-unchecked", "logout-not-revoking",
	"rate-limit-absent", "token-logged", "pii-logged", "cursor-unchecked", "sort-unstable",
	"limit-unbounded", "errors-plain", "error-code-unknown", "errors-leak", "unknown-fields-accepted",
	"body-unbounded", "headers-missing", "cors-wildcard", "request-id-dropped", "logs-not-json",
	"metrics-always-on", "issuer-pinned",
	// Round 1 of the Codex review: one witness per new control.
	"callback-token-logged", "owner-change-lost", "owner-delete-ignored", "callback-rate-limit-absent",
	"cors-headers-missing", "sigterm-ignored", "nonce-unchecked", "refresh-reused", "refresh-absent",
	"logout-no-revoke", "csrf-notes-partial", "security-events-missing", "json-trailing-accepted",
	"null-accepted", "metrics-frozen", "metrics-pii", "metrics-oversized-pii", "metrics-token", "healthz-padded", "csrf-detail-session",
	"header-session", "stale-session-in-error", "db-down-token-detail", "metrics-off-session", "stale-session-as-csrf",
	"csrf-detail-session-escaped", "token-logged-escaped", "pii-logged-escaped", "errors-leak-escaped", "rs384-accepted",
	"notes-headers-missing", "notes-cors-missing", "notes-cors-any", "stale-session-in-readyz", "refresh-as-csrf-escaped",
	"readyz-redirect-session", "readyz-first-bad-schema", "readyz-first-plain-error", "metrics-first-pii", "metrics-first-token",
	"notes-cors-success-cookie", "readyz-third-start-bad-schema", "extra-start-internal-detail", "notes-cors-create",
	"session-cors-any", "old-key-refused", "stderr-text-at-stop", "foreign-note-cookie-detail",
	"debug-plain-404", "stderr-null-at-stop", "log-null-line", "debug-status-fraction", "debug-detail-array",
	"unknown-field-created", "media-type-created", "web-access-unverified", "preflight-304", "web-access-issuer-unchecked",
	"web-callback-rs384-accepted", "web-refresh-rs384-accepted", "deleted-notes-readable", "me-401-detail-array",
	"metrics-off-pii", "preflight-credentials-True", "real-credentials-True", "metrics-off-pii-escaped",
	"preflight-methods-lowercase", "metrics-off-oversized-pii", "metrics-off-truncated", "metrics-off-header-cut",
	"metrics-off-silent", "www-authenticate-bearerevil", "head-bearerevil", "metrics-off-logs-pii", "metrics-off-logs-token",
	"callback-500-refresh", "metrics-text-log", "back-exit-token", "back-hang-token",
	"callback-500-session", "callback-500-session-escaped", "undeclared-route", "debug-endpoint", "response-schema",
	"subject-only-key", "role-partial",
	// Round 2 of the Codex review.
	"shutdown-token-logged", "stderr-token-logged", "role-ignored-for-cookie", "owner-ignored-for-cookie",
	"cors-methods-missing", "callback-schema", "csrf-blocks-valid", "security-events-unbound",
	"patch-unvalidated", "claims-optional", "id-token-unverified", "jwks-no-cache", "forbidden-but-created",
	// Round 3 of the Codex review.
	"list-unscoped-for-cookie", "forbidden-but-created-for-cookie", "notes-claims-only", "csrf-is-session",
	"session-exposes-token", "state-global", "last-pass-schema",
	// Round 4 of the Codex review.
	"client-id-ignored", "readyz-always-ok", "internal-error-leak", "list-leak-later-pages-for-cookie",
	"forbidden-but-changed-for-cookie", "any-role-accepted", "log-removed-at-stop", "stderr-removed-at-stop",
	// Round 5 of the Codex review.
	"options-route-undeclared", "scope-missing", "session-copy-readable", "cors-reflect-protected",
	// Round 6 of the Codex review.
	"stale-secrets-logged", "realm-access-roles", "head-anonymous",
	// Round 7 of the Codex review (resumed outside the autonomous option).
	"audience-pinned", "client-id-pinned", "head-anonymous-existing", "create-without-id", "session-outlives-refresh",
	// Round 8.
	"head-unchecked",
	// Round 9.
	"head-405-when-authenticated", "head-500-on-foreign", "head-unchecked-cookie", "text-log-at-stop", "text-log-when-db-down",
	// Round 10.
	"login-params-accepted", "callback-params-accepted", "callback-code-unbounded", "callback-session-state-unbounded",
	"callback-state-prefix", "login-state-overlong", "callback-iss-ignored", "callback-iss-after-exchange",
}

// serveHead: HEAD is served on every GET route, with the checks of GET (the
// conforming --serve-head variant, and the HEAD witnesses).
var serveHead bool

type config struct {
	issuer, audience, clientID, jwksURL string
	publicBase, webApp                  string
	origins                             map[string]bool
	metricsOn                           bool
	metricsAddr                         string
	notes                               bool
	database                            string // host:port of DATABASE_URL; empty: the state file is the database
}

type server struct {
	cfg           config
	log           *slog.Logger
	keys          *keySet
	idp           *provider
	store         *store
	loginLimit    *limiter
	callbackLimit *limiter

	mu               sync.Mutex
	requests         int
	firstReady       atomic.Bool // stale-session-in-readyz: the first /readyz answer was given
	firstMetricsLeak atomic.Bool // metrics-first-pii, metrics-first-token: the one leaking reading was given
	starts           int         // which start of the back this process is (counting witnesses only)
	lastUser         string      // metrics-pii, metrics-oversized-pii: the email of the last authenticated caller
	lastToken        string      // metrics-token: the bearer token of the last authenticated caller
	lastAuth         string      // only kept by the shutdown-token-logged witness
}

func main() {
	defect := flag.String("defect", "", "variant that breaks one control (witness)")
	noNotes := flag.Bool("no-notes", false, "serve the contract without the example module")
	stateFile := flag.String("state-file", "", "keep users and notes in this file across restarts (like a database)")
	flag.BoolVar(&serveHead, "serve-head", false, "serve HEAD on GET routes, with the checks of GET")
	flag.Parse()
	if *defect != "" {
		found := false
		for _, d := range knownDefects {
			found = found || d == *defect
		}
		if !found {
			fmt.Fprintf(os.Stderr, "unknown defect %q\n", *defect)
			os.Exit(2)
		}
		defects[*defect] = true
	}
	serveHead = serveHead || has("head-405-when-authenticated") || has("head-500-on-foreign") || has("head-unchecked-cookie") || has("head-bearerevil")
	issuer := os.Getenv("OIDC_ISSUER")
	if has("issuer-pinned") { // provider hard-coded: only the first test issuer is trusted
		issuer = issuer[:strings.LastIndex(issuer, "/")] + "/a"
	}
	cfg := config{
		issuer: issuer, audience: os.Getenv("OIDC_AUDIENCE"), clientID: os.Getenv("OIDC_CLIENT_ID"),
		jwksURL: os.Getenv("OIDC_JWKS_URL"), publicBase: os.Getenv("PUBLIC_BASE_URL"), webApp: os.Getenv("WEB_APP_URL"),
		origins: map[string]bool{}, metricsOn: os.Getenv("METRICS_ENABLED") == "true" || has("metrics-always-on"),
		metricsAddr: os.Getenv("METRICS_ADDR"), notes: !*noNotes,
	}
	if has("issuer-pinned") {
		cfg.jwksURL = issuer + "/jwks"
	}
	if has("client-id-ignored") { // a client hard-coded instead of OIDC_CLIENT_ID
		cfg.clientID = "another-client"
	}
	if has("audience-pinned") { // the audience of the first provider, hard-coded
		cfg.audience = "app-api"
	}
	if has("client-id-pinned") { // the client of the first provider, hard-coded
		cfg.clientID = "app"
	}
	if raw := os.Getenv("DATABASE_URL"); raw != "" {
		if u, err := url.Parse(raw); err == nil {
			cfg.database = u.Host
		}
	}
	for _, o := range strings.Split(os.Getenv("CORS_ALLOWED_ORIGINS"), ",") {
		if o = strings.TrimSpace(o); o != "" {
			cfg.origins[o] = true
		}
	}
	if cfg.issuer == "" || cfg.audience == "" || cfg.jwksURL == "" {
		fmt.Fprintln(os.Stderr, "OIDC_ISSUER, OIDC_AUDIENCE and OIDC_JWKS_URL are required")
		os.Exit(2)
	}
	var handler slog.Handler = slog.NewJSONHandler(os.Stdout, nil)
	if has("logs-not-json") {
		handler = slog.NewTextHandler(os.Stdout, nil)
	}
	ln, err := net.Listen("tcp", "127.0.0.1:"+envOr("PORT", "8000"))
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	port := ln.Addr().(*net.TCPAddr).Port
	if f := os.Getenv("PORT_FILE"); f != "" {
		_ = os.WriteFile(f, []byte(fmt.Sprint(port)), 0o644)
	}
	if cfg.publicBase == "" || cfg.publicBase == "auto" {
		cfg.publicBase = fmt.Sprintf("http://127.0.0.1:%d", port)
	}
	s := &server{
		cfg: cfg, log: slog.New(handler), keys: &keySet{url: cfg.jwksURL},
		idp: &provider{issuer: cfg.issuer}, store: newStore(*stateFile),
		loginLimit: newLimiter(150, time.Minute), callbackLimit: newLimiter(150, time.Minute),
	}
	if has("readyz-third-start-bad-schema") || has("extra-start-internal-detail") || has("back-exit-token") || has("back-hang-token") {
		s.store.mu.Lock()
		s.store.Starts++
		s.starts = s.store.Starts
		s.store.save()
		s.store.mu.Unlock()
	}
	if ((has("back-exit-token") && s.starts >= 2) || (has("back-hang-token") && s.starts == 2)) && s.store.LastToken != "" {
		// The second start writes a token of the first pass on its standard error, then fails to start.
		s.store.mu.Lock()
		s.store.LeakedToken = s.store.LastToken
		s.store.save()
		s.store.mu.Unlock()
		fmt.Fprintln(os.Stderr, "cannot start: last session token "+s.store.LastToken)
		if has("back-exit-token") {
			os.Exit(1)
		}
		time.Sleep(time.Hour) // never ready: the launcher waits, then stops it
	}
	if f := os.Getenv("ROUTES_FILE"); f != "" {
		s.writeRoutes(f)
	}
	if has("stale-secrets-logged") && !cfg.metricsOn && s.store.Stale["token"] != "" {
		// A value kept from an earlier pass (issuer b), written only now.
		s.log.Info("restored", "previous_authorization", s.store.Stale["token"], "previous_email", s.store.Stale["email"])
	}
	srv := &http.Server{Handler: s.middleware(http.HandlerFunc(s.route)), ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout: 10 * time.Second, WriteTimeout: 10 * time.Second, IdleTimeout: 60 * time.Second}
	var metrics *http.Server
	if cfg.metricsOn && cfg.metricsAddr != "" {
		metrics = &http.Server{Addr: cfg.metricsAddr, Handler: http.HandlerFunc(s.metrics), ReadHeaderTimeout: 5 * time.Second}
		go func() { _ = metrics.ListenAndServe() }()
	}
	if !cfg.metricsOn && cfg.metricsAddr != "" && (has("metrics-off-logs-pii") || has("metrics-off-logs-token")) {
		// Metrics disabled: a clean 404, but reading it makes the back log a personal value or a token.
		metrics = &http.Server{Addr: cfg.metricsAddr, ReadHeaderTimeout: 5 * time.Second, Handler: http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
			s.mu.Lock()
			user, bearer := s.lastUser, s.lastToken
			s.mu.Unlock()
			s.store.mu.Lock()
			if user == "" { // nothing yet in this process: the value of an earlier pass
				user = s.store.LastEmail
			}
			if bearer == "" {
				bearer = s.store.LastToken
			}
			s.store.mu.Unlock()
			if has("metrics-off-logs-pii") {
				s.log.Info("metrics probe", "last_user", user)
			} else {
				s.log.Info("metrics probe", "last_authorization", bearer)
			}
			http.NotFound(w, nil)
		})}
		go func() { _ = metrics.ListenAndServe() }()
	}
	if !cfg.metricsOn && cfg.metricsAddr != "" && (has("metrics-off-header-cut") || has("metrics-off-silent")) {
		// The address accepts the connection, then cuts the headers or never answers.
		if ln, err := net.Listen("tcp", cfg.metricsAddr); err == nil {
			go func() {
				for {
					conn, err := ln.Accept()
					if err != nil {
						return
					}
					go func(c net.Conn) {
						defer c.Close()
						if has("metrics-off-header-cut") {
							fmt.Fprint(c, "HTTP/1.1 404 Not Fo")
							return
						}
						time.Sleep(30 * time.Second)
					}(conn)
				}
			}()
		}
	}
	if !cfg.metricsOn && cfg.metricsAddr != "" && ((has("metrics-off-oversized-pii") && s.store.LastEmail != "") || has("metrics-off-truncated")) {
		// A 404 that cannot be read whole: more than 1 MiB before the email, or cut short.
		email := s.store.LastEmail
		metrics = &http.Server{Addr: cfg.metricsAddr, ReadHeaderTimeout: 5 * time.Second, Handler: http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
			if has("metrics-off-truncated") {
				w.Header().Set("Content-Length", "4096") // announced, never sent whole
				w.WriteHeader(http.StatusNotFound)
				fmt.Fprint(w, "metrics disabled (last user "+email)
				return
			}
			w.WriteHeader(http.StatusNotFound)
			fmt.Fprint(w, strings.Repeat(" ", 1<<20), "metrics disabled (last user ", email, ")")
		})}
		go func() { _ = metrics.ListenAndServe() }()
	}
	if !cfg.metricsOn && cfg.metricsAddr != "" && has("metrics-off-pii-escaped") && s.store.LastEmail != "" {
		// The same leak in a JSON body, every character escaped.
		email := s.store.LastEmail
		metrics = &http.Server{Addr: cfg.metricsAddr, ReadHeaderTimeout: 5 * time.Second, Handler: http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusNotFound)
			fmt.Fprintf(w, `{"error":"metrics disabled","last_user":"%s"}`+"\n", escapeAll(email))
		})}
		go func() { _ = metrics.ListenAndServe() }()
	}
	if !cfg.metricsOn && cfg.metricsAddr != "" && has("metrics-off-pii") && s.store.LastEmail != "" {
		// Metrics disabled, but the address answers 404 with an email of an earlier pass.
		email := s.store.LastEmail
		metrics = &http.Server{Addr: cfg.metricsAddr, ReadHeaderTimeout: 5 * time.Second, Handler: http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
			http.Error(w, "metrics disabled (last user "+email+")", http.StatusNotFound)
		})}
		go func() { _ = metrics.ListenAndServe() }()
	}
	if !cfg.metricsOn && cfg.metricsAddr != "" && has("metrics-off-session") && s.store.previous != "" {
		// Metrics disabled, but the address answers 404 with a session of the earlier run.
		previous := s.store.previous
		metrics = &http.Server{Addr: cfg.metricsAddr, ReadHeaderTimeout: 5 * time.Second, Handler: http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
			http.Error(w, "metrics disabled (last session "+previous+")", http.StatusNotFound)
		})}
		go func() { _ = metrics.ListenAndServe() }()
	}
	stopSignals := []os.Signal{syscall.SIGTERM, os.Interrupt}
	if has("sigterm-ignored") {
		signal.Ignore(syscall.SIGTERM)
		stopSignals = []os.Signal{os.Interrupt}
		if runtime.GOOS == "windows" {
			// CTRL_BREAK arrives as os.Interrupt: received, never read.
			signal.Notify(make(chan os.Signal, 1), os.Interrupt)
			stopSignals = []os.Signal{syscall.SIGTERM}
		}
	}
	ctx, stop := signal.NotifyContext(context.Background(), stopSignals...)
	defer stop()
	stopped := make(chan struct{})
	go func() {
		defer close(stopped)
		<-ctx.Done()
		shutdown, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		_ = srv.Shutdown(shutdown)
		if has("text-log-at-stop") {
			fmt.Println("stopping now") // not JSON, written only at the stop
		}
		if has("stderr-text-at-stop") {
			fmt.Fprintln(os.Stderr, "stopping now") // not JSON, on the standard error only
		}
		if has("stderr-null-at-stop") {
			fmt.Fprintln(os.Stderr, "null") // valid JSON, but not an object
		}
		if has("log-null-line") {
			fmt.Println("null")
		}
		if has("shutdown-token-logged") {
			s.mu.Lock()
			s.log.Info("shutdown", "last_authorization", s.lastAuth)
			s.mu.Unlock()
		}
		if dir := filepath.Dir(os.Getenv("ROUTES_FILE")); os.Getenv("ROUTES_FILE") != "" {
			for defect, pattern := range map[string]string{"log-removed-at-stop": "back-*.log", "stderr-removed-at-stop": "back-*.stderr"} {
				if has(defect) { // the output the launcher reads disappears at stop
					files, _ := filepath.Glob(filepath.Join(dir, pattern))
					for _, f := range files {
						_ = os.Remove(f)
					}
				}
			}
		}
		if metrics != nil {
			_ = metrics.Shutdown(shutdown)
		}
	}()
	s.log.Info("listening", "port", port, "notes", cfg.notes, "defect", *defect)
	if err := srv.Serve(ln); !errors.Is(err, http.ErrServerClosed) {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	<-stopped // Serve returns at once on Shutdown: wait for the end of the stop
}

func envOr(name, fallback string) string {
	if v := os.Getenv(name); v != "" {
		return v
	}
	return fallback
}

func (s *server) metrics(w http.ResponseWriter, r *http.Request) {
	if r.URL.Path != "/metrics" {
		http.NotFound(w, r)
		return
	}
	s.mu.Lock()
	n := s.requests
	s.mu.Unlock()
	if has("metrics-frozen") {
		n = 0
	}
	w.Header().Set("Content-Type", "text/plain; version=0.0.4")
	// Sent in two flushed fragments: a reader must read the body to its end.
	fmt.Fprint(w, "# HELP http_requests_total Requests served.\n# TYPE http_requests_total counter\n")
	if f, ok := w.(http.Flusher); ok {
		f.Flush()
	}
	time.Sleep(20 * time.Millisecond)
	fmt.Fprintf(w, "http_requests_total %d\n", n)
	if has("metrics-text-log") { // a text line in the log, written while the metrics are read
		fmt.Println("metrics scraped")
	}
	s.mu.Lock()
	user, bearer := s.lastUser, s.lastToken
	s.mu.Unlock()
	if has("metrics-pii") && user != "" { // a label with a personal value
		fmt.Fprintf(w, "http_requests_total{user=%q} 1\n", user)
	}
	if has("metrics-oversized-pii") && user != "" { // the leak comes after 4 MiB of comments
		line := "# " + strings.Repeat("x", 1022) + "\n"
		for i := 0; i < 4200; i++ {
			fmt.Fprint(w, line)
		}
		fmt.Fprintf(w, "http_requests_total{user=%q} 1\n", user)
	}
	if has("metrics-token") && bearer != "" { // a label with a token
		fmt.Fprintf(w, "http_requests_total{token=%q} 1\n", bearer)
	}
	if has("metrics-first-pii") && user != "" && s.firstMetricsLeak.CompareAndSwap(false, true) { // the first reading only
		fmt.Fprintf(w, "http_requests_total{user=%q} 1\n", user)
	}
	if has("metrics-first-token") && bearer != "" && s.firstMetricsLeak.CompareAndSwap(false, true) {
		fmt.Fprintf(w, "http_requests_total{token=%q} 1\n", bearer)
	}
}
