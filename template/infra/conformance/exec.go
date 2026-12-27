package main

import (
	"context"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strings"
	"sync"
	"time"
)

// execConfig drives `conformance exec -- <command>`: the launcher of a back
// under test. It owns everything the back needs from the outside: the test
// issuers, the configuration, the log file and the restarts.
type execConfig struct {
	openapi      string
	profile      string
	workDir      string
	origin       string
	readyTimeout time.Duration
	only         map[string]bool
	command      []string
}

// The variables every back reads (docs/starter.md, "API contract and conformance suite").
const (
	testAudience = "app-api"
	testClientID = "app"
	webAppURL    = "http://localhost:3000"
)

type launcher struct {
	cfg      execConfig
	contract *contract
	out      io.Writer
	issuers  *issuerSet
	shared   *sharedKey
	vault    *vault
}

// common completes the configuration every pass shares: the vault of the run
// and all its issuers.
// redact masks, in a diagnostic of the launcher (the tail of the standard error
// of a back that did not start, for instance), every secret of the run: the
// shared registry and every value the issuers gave out. A secret written with
// escapes cannot be cut out: the diagnostic is then withheld.
func (l *launcher) redact(msg string) string {
	secrets, _ := l.vault.values()
	for _, iss := range l.issuers.issuers {
		iss.mu.Lock()
		for _, v := range iss.issued {
			parts := strings.Split(v, ".")
			secrets = append(secrets, v, parts[len(parts)-1])
		}
		iss.mu.Unlock()
	}
	sort.Slice(secrets, func(i, j int) bool { return len(secrets[i]) > len(secrets[j]) })
	for _, v := range secrets {
		if len(v) >= 8 {
			msg = strings.ReplaceAll(msg, v, "<redacted>")
		}
	}
	if unescaped := unescapeJSON(msg); unescaped != msg {
		for _, v := range secrets {
			if len(v) >= 8 && strings.Contains(unescaped, v) {
				return "(diagnostic withheld: it carries a known secret in escaped form)"
			}
		}
	}
	return msg
}

func (l *launcher) common(c config) config {
	c.vault = l.vault
	if c.origin == "" {
		c.origin = l.cfg.origin
	}
	for _, name := range []string{"a", "b"} {
		c.issuerURLs = append(c.issuerURLs, l.issuers.issuers[name].url)
	}
	return c
}

func runExec(cfg execConfig, out io.Writer) int {
	c, err := loadContract(cfg.openapi)
	if err != nil {
		fmt.Fprintf(out, "FAIL CTR-1 contract-load: %v\nCONFORMANCE_EXEC: fail\n", err)
		return 1
	}
	if err := os.MkdirAll(cfg.workDir, 0o755); err != nil {
		fmt.Fprintf(out, "CONFORMANCE_EXEC: fail reason=%v\n", err)
		return 2
	}
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		fmt.Fprintf(out, "CONFORMANCE_EXEC: fail reason=%v\n", err)
		return 2
	}
	set, mux, err := newIssuerSet("http://" + ln.Addr().String())
	if err != nil {
		fmt.Fprintf(out, "CONFORMANCE_EXEC: fail reason=%v\n", err)
		return 2
	}
	srv := &http.Server{Handler: mux, ReadHeaderTimeout: 5 * time.Second}
	go func() { _ = srv.Serve(ln) }()
	defer srv.Close()

	l := &launcher{cfg: cfg, contract: c, out: out, issuers: set, shared: newSharedKey(), vault: &vault{}}
	profile := cfg.profile
	if profile == "" {
		profile = c.profile()
	}
	passes := map[string][]result{}
	ok := true
	for _, name := range []string{"a", "b"} {
		results, passOK := l.pass(name, true)
		passes[name] = results
		ok = ok && passOK
	}
	ok = l.lastPass() && ok
	ok = l.dependencyDown() && ok
	ok = l.compare(passes["a"], passes["b"]) && ok
	verdict := "ok"
	if !ok {
		verdict = "fail"
	}
	fmt.Fprintf(out, "VERDICT CTR-4 %s\n", map[bool]string{true: "pass", false: "fail"}[ok])
	fmt.Fprintf(out, "CONFORMANCE_EXEC: %s profile=%s passes=a,b work_dir=%s\n", verdict, profile, cfg.workDir)
	if !ok {
		return 1
	}
	return 0
}

// back is one started process of the back under test.
type back struct {
	cmd        *exec.Cmd
	baseURL    string
	metrics    string
	logFile    string
	errFile    string
	routesFile string
	exited     chan error
	once       sync.Once
	stopErr    error
	probes     []*response // answers read while waiting for the back to be ready
}

func freePort() (int, error) {
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return 0, err
	}
	defer ln.Close()
	return ln.Addr().(*net.TCPAddr).Port, nil
}

// start runs the back with the configuration of one issuer; its standard
// output goes to the log file read by the suite (CONFORMANCE_LOG_FILE).
func (l *launcher) start(label, issuerURL string, metricsOn bool) (*back, time.Duration, error) {
	return l.startWith(label, issuerURL, metricsOn, "/readyz", nil)
}

// unreachableDatabase is the address given as DATABASE_URL for the pass where
// the database is down: nothing listens on port 1.
const unreachableDatabase = "postgres://app:dev-only-unreachable@127.0.0.1:1/app?sslmode=disable&connect_timeout=1"

// startWith starts the back and waits until readyPath answers 200; extra
// environment values win over the inherited ones.
func (l *launcher) startWith(label, issuerURL string, metricsOn bool, readyPath string, extra []string) (*back, time.Duration, error) {
	audience, clientID := testAudience, testClientID
	for _, iss := range l.issuers.issuers {
		if iss.url == issuerURL {
			audience, clientID = iss.audience, iss.clientID
		}
	}
	port, err := freePort()
	if err != nil {
		return nil, 0, err
	}
	mport, err := freePort()
	if err != nil {
		return nil, 0, err
	}
	b := &back{
		baseURL: fmt.Sprintf("http://127.0.0.1:%d", port),
		metrics: fmt.Sprintf("http://127.0.0.1:%d/metrics", mport),
		logFile: filepath.Join(l.cfg.workDir, "back-"+label+".log"),
		errFile: filepath.Join(l.cfg.workDir, "back-"+label+".stderr"),
		exited:  make(chan error, 1),
	}
	b.routesFile = filepath.Join(l.cfg.workDir, "routes-"+label+".jsonl")
	_ = os.Remove(b.routesFile)
	stdout, err := os.Create(b.logFile) // new and empty before the suite
	if err != nil {
		return nil, 0, err
	}
	stderr, err := os.Create(b.errFile)
	if err != nil {
		stdout.Close()
		return nil, 0, err
	}
	b.cmd = exec.Command(l.cfg.command[0], l.cfg.command[1:]...)
	b.cmd.Stdout, b.cmd.Stderr = stdout, stderr
	prepareStop(b.cmd)
	b.cmd.Env = append(os.Environ(),
		fmt.Sprintf("PORT=%d", port),
		"OIDC_ISSUER="+issuerURL,
		"OIDC_AUDIENCE="+audience,
		"OIDC_CLIENT_ID="+clientID,
		"OIDC_JWKS_URL="+issuerURL+"/jwks",
		"PUBLIC_BASE_URL="+b.baseURL,
		"WEB_APP_URL="+webAppURL,
		"CORS_ALLOWED_ORIGINS="+l.cfg.origin,
		fmt.Sprintf("METRICS_ENABLED=%t", metricsOn),
		fmt.Sprintf("METRICS_ADDR=127.0.0.1:%d", mport),
		"ROUTES_FILE="+b.routesFile,
	)
	b.cmd.Env = append(b.cmd.Env, extra...)
	began := time.Now()
	if err := b.cmd.Start(); err != nil {
		stdout.Close()
		stderr.Close()
		return nil, 0, fmt.Errorf("start %s: %w", strings.Join(l.cfg.command, " "), err)
	}
	go func() {
		b.exited <- b.cmd.Wait()
		stdout.Close()
		stderr.Close()
	}()
	if err := b.waitReady(readyPath, l.cfg.readyTimeout); err != nil {
		b.stop()
		return nil, 0, err
	}
	return b, time.Since(began), nil
}

func (b *back) waitReady(path string, timeout time.Duration) error {
	// Redirections are not followed: every answer of the back is kept and checked.
	client := &http.Client{Timeout: time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	deadline := time.Now().Add(timeout)
	for time.Now().Before(deadline) {
		select {
		case err := <-b.exited:
			b.exited <- err
			return fmt.Errorf("the back exited before being ready (%v); stderr: %s", err, tail(b.errFile))
		default:
		}
		if resp, err := client.Get(b.baseURL + path); err == nil {
			const limit = 1 << 20
			body, readErr := io.ReadAll(io.LimitReader(resp.Body, limit+1))
			resp.Body.Close()
			switch {
			case readErr != nil:
				return fmt.Errorf("GET %s while waiting for the back: read the answer: %v", path, readErr)
			case len(body) > limit:
				return fmt.Errorf("GET %s while waiting for the back: the answer is larger than %d bytes, it cannot be checked to its end", path, limit)
			}
			// Kept: the suite searches these answers too (AUT-6, SEC-4).
			b.probes = append(b.probes, &response{method: "GET", path: path, status: resp.StatusCode, header: resp.Header, body: body})
			if resp.StatusCode == http.StatusOK {
				return nil
			}
		}
		time.Sleep(50 * time.Millisecond)
	}
	return fmt.Errorf("the back is not ready after %s (GET %s); stderr: %s", timeout, path, tail(b.errFile))
}

// stop sends SIGTERM (CTRL_BREAK on Windows) and waits for a clean exit, then kills.
func (b *back) stop() error {
	b.once.Do(func() { b.stopErr = b.doStop() })
	return b.stopErr
}

func (b *back) doStop() error {
	_ = requestStop(b.cmd.Process)
	select {
	case err := <-b.exited:
		return err
	case <-time.After(10 * time.Second):
		_ = b.cmd.Process.Kill()
		<-b.exited
		return errors.New("no exit 10 s after " + stopSignal + ", killed")
	}
}

func tail(file string) string {
	raw, _ := os.ReadFile(file)
	if len(raw) > 600 {
		raw = raw[len(raw)-600:]
	}
	return strings.TrimSpace(string(raw))
}

// pass runs the whole suite against the back trusting one issuer.
func (l *launcher) pass(name string, metricsOn bool) ([]result, bool) {
	iss := l.issuers.issuers[name]
	b, ready, err := l.start(name, iss.url, metricsOn)
	if err != nil {
		fmt.Fprintf(l.out, "FAIL CTR-4 back-start: issuer=%s: %s\n", name, l.redact(err.Error()))
		return nil, false
	}
	s := newSuite(l.common(config{
		baseURL: b.baseURL, issuerURL: iss.url, openapi: l.cfg.openapi, profile: l.cfg.profile,
		logFile: b.logFile, metricsURL: b.metrics, metricsOn: metricsOn, origin: l.cfg.origin,
		only: l.cfg.only, timeout: 10 * time.Second, issuerLabel: name, routesFile: b.routesFile, shared: l.shared,
		errFile: b.errFile,
	}), l.contract, l.out)
	s.adoptProbes(b.probes)
	defer b.stop() // stopped in every case, a failing suite included
	began := time.Now()
	ok := s.run(allCases())
	elapsed := time.Since(began)
	stopErr := b.stop()
	fmt.Fprintf(l.out, "TIMING issuer=%s ready=%.2fs suite=%.2fs stop=%v\n", name, ready.Seconds(), elapsed.Seconds(), errText(stopErr))
	// What the back writes while stopping is read too.
	clean := s.afterStop("the shutdown of back " + name)
	return s.results, l.stopped(name, stopErr) && ok && clean
}

// stopped: the back must stop cleanly on stopSignal (exit status 0 within 10 s).
func (l *launcher) stopped(label string, err error) bool {
	if err != nil {
		fmt.Fprintf(l.out, "FAIL CTR-4 clean-stop: back %s did not stop cleanly on %s: %s\n", label, stopSignal, l.redact(err.Error()))
		return false
	}
	fmt.Fprintf(l.out, "PASS CTR-4 clean-stop: back %s stopped cleanly on %s\n", label, stopSignal)
	return true
}

func errText(err error) string {
	if err == nil {
		return "clean"
	}
	return strings.ReplaceAll(err.Error(), " ", "_")
}

// lastPass restarts the back trusting issuer a again, with METRICS_ENABLED=false:
// the metrics address must not serve metrics any more (OBS-1), and the subject
// shared by both issuers must find its issuer a account again (AUT-4: key
// issuer + subject, kept across restarts).
func (l *launcher) lastPass() bool {
	iss := l.issuers.issuers["a"]
	b, _, err := l.start("metrics-off", iss.url, false)
	if err != nil {
		fmt.Fprintf(l.out, "FAIL CTR-4 back-start: metrics disabled: %s\n", l.redact(err.Error()))
		return false
	}
	s := newSuite(l.common(config{baseURL: b.baseURL, issuerURL: iss.url, metricsURL: b.metrics, metricsOn: false, openapi: l.cfg.openapi,
		profile: l.cfg.profile, timeout: 5 * time.Second, issuerLabel: "a", logFile: b.logFile, errFile: b.errFile,
		shared: l.shared}), l.contract, l.out)
	s.adoptProbes(b.probes)
	ok := true
	if len(l.cfg.only) == 0 || l.cfg.only["OBS-1"] {
		if err := caseMetrics(s); err != nil {
			s.record("OBS-1", "metrics-disabled", "fail", err.Error())
			ok = false
		} else {
			s.record("OBS-1", "metrics-disabled", "pass", "")
		}
	}
	if len(l.cfg.only) == 0 || l.cfg.only["AUT-4"] {
		if err := caseIdentityKey(s); err != nil {
			s.record("AUT-4", "identity-key-after-restart", "fail", err.Error())
			ok = false
		} else {
			s.record("AUT-4", "identity-key-after-restart", "pass", "")
		}
	}
	// Its answers are checked against the contract when its requests ran.
	if len(l.cfg.only) == 0 || l.cfg.only["CTR-1"] { // its probes at least are validated
		if err := caseResponsesMatchContract(s); err != nil {
			s.record("CTR-1", "responses-match-contract-last-pass", "fail", err.Error())
			ok = false
		} else {
			s.record("CTR-1", "responses-match-contract-last-pass", "pass", "")
		}
	}
	s.scanAnswers("the last pass")
	metricsOK := s.finishMetricsCheck() // the answer of the disabled metrics address too
	secretsOK := s.finishAnswerCheck("answers-without-secret-last-pass") && metricsOK
	headersOK := s.finishHeaderCheck("headers-on-every-answer-last-pass")
	errorsOK := s.finishErrorCheck("errors-without-detail-last-pass")
	formatsOK := s.finishFormatCheck("errors-single-format-last-pass")
	answersOK := secretsOK && headersOK && errorsOK && formatsOK
	stopped := l.stopped("metrics-off", b.stop())
	clean := s.afterStop("the last pass and its shutdown")
	return stopped && ok && answersOK && clean && !s.anyFailure()
}

// dependencyDown restarts the back with an unreachable database
// (DATABASE_URL): it must still start and stay alive (/healthz 200), report
// that it cannot serve (/readyz 503 unavailable), and answer a request that
// needs the database with the single error format, without internal detail
// (OBS-1, SEC-3: behaviour when a dependency fails).
func (l *launcher) dependencyDown() bool {
	if len(l.cfg.only) > 0 && !l.cfg.only["OBS-1"] && !l.cfg.only["SEC-3"] {
		return true
	}
	iss := l.issuers.issuers["a"]
	b, _, err := l.startWith("database-down", iss.url, false, "/healthz", []string{"DATABASE_URL=" + unreachableDatabase})
	if err != nil {
		fmt.Fprintf(l.out, "FAIL CTR-4 back-start: database unreachable (the back must start and answer /healthz): %s\n", l.redact(err.Error()))
		return false
	}
	s := newSuite(l.common(config{baseURL: b.baseURL, issuerURL: iss.url, openapi: l.cfg.openapi, profile: l.cfg.profile,
		timeout: 10 * time.Second, issuerLabel: "a", logFile: b.logFile, errFile: b.errFile}), l.contract, l.out)
	s.adoptProbes(b.probes)
	ok := true
	check := func(id, name string, run func() error) {
		if err := run(); err != nil {
			s.record(id, name, "fail", err.Error())
			ok = false
		} else {
			s.record(id, name, "pass", "")
		}
	}
	check("OBS-1", "readiness-reports-dependency", func() error {
		live, err := s.do("GET", "/healthz", nil)
		if err != nil {
			return err
		}
		if err := expectStatus(live, http.StatusOK); err != nil {
			return fmt.Errorf("liveness must not depend on the database: %w", err)
		}
		ready, err := s.do("GET", "/readyz", nil)
		if err != nil {
			return err
		}
		return s.expectProblem(ready, http.StatusServiceUnavailable, "unavailable")
	})
	check("SEC-3", "internal-failure-without-detail", func() error {
		u, err := s.newUser("dbdown", nil)
		if err != nil {
			return err
		}
		r, err := s.do("GET", "/v1/me", nil, bearer(u.token))
		if err != nil {
			return err
		}
		if r.status < 500 {
			return fmt.Errorf("a request that needs the unreachable database did not fail: %s", r)
		}
		return s.checkProblem(r, "")
	})
	check("CTR-1", "responses-match-contract-database-down", func() error { return caseResponsesMatchContract(s) })
	s.scanAnswers("the database-down pass")
	secretsOK := s.finishAnswerCheck("answers-without-secret-database-down")
	headersOK := s.finishHeaderCheck("headers-on-every-answer-database-down")
	errorsOK := s.finishErrorCheck("errors-without-detail-database-down")
	formatsOK := s.finishFormatCheck("errors-single-format-database-down")
	answersOK := secretsOK && headersOK && errorsOK && formatsOK
	stopped := l.stopped("database-down", b.stop())
	clean := s.afterStop("the database-down pass and its shutdown")
	return stopped && ok && answersOK && clean && !s.anyFailure()
}

// compare: the two issuers must give exactly the same results (AUT-8).
func (l *launcher) compare(a, b []result) bool {
	key := func(list []result) map[string]string {
		m := map[string]string{}
		for _, r := range list {
			k := r.ID + " " + r.Case
			if m[k] != "fail" {
				m[k] = r.Status
			}
		}
		return m
	}
	ka, kb := key(a), key(b)
	var diffs []string
	for k, v := range ka {
		if kb[k] != v {
			diffs = append(diffs, fmt.Sprintf("%s: %s with issuer a, %s with issuer b", k, v, orNone(kb[k])))
		}
	}
	for k, v := range kb {
		if _, found := ka[k]; !found {
			diffs = append(diffs, fmt.Sprintf("%s: none with issuer a, %s with issuer b", k, v))
		}
	}
	sort.Strings(diffs)
	if len(a) == 0 || len(b) == 0 || len(diffs) > 0 {
		fmt.Fprintf(l.out, "FAIL AUT-8 same-result-with-two-issuers: %s\nVERDICT AUT-8 fail\n", strings.Join(diffs, "; "))
		return false
	}
	fmt.Fprintf(l.out, "PASS AUT-8 same-result-with-two-issuers: %d cases identical (issuer a ES256, issuer b RS256)\nVERDICT AUT-8 pass\n", len(ka))
	return true
}

func orNone(s string) string {
	if s == "" {
		return "none"
	}
	return s
}

func allCases() []testCase {
	cases := authCases()
	cases = append(cases, apiCases()...)
	return append(cases, webCases()...)
}

// serveIssuer runs the two test issuers until the context ends.
func serveIssuer(ctx context.Context, addr, urlFile string, out io.Writer) error {
	ln, err := net.Listen("tcp", addr)
	if err != nil {
		return err
	}
	base := "http://" + ln.Addr().String()
	_, mux, err := newIssuerSet(base)
	if err != nil {
		return err
	}
	srv := &http.Server{Handler: mux, ReadHeaderTimeout: 5 * time.Second}
	fmt.Fprintf(out, "ISSUER: %s/a (ES256, audience %s, client %s) and %s/b (RS256, audience %s, client %s); Ctrl-C stops\n",
		base, issuerProfiles["a"].audience, issuerProfiles["a"].clientID, base, issuerProfiles["b"].audience, issuerProfiles["b"].clientID)
	if urlFile != "" {
		if err := os.WriteFile(urlFile, []byte(base), 0o644); err != nil {
			return err
		}
	}
	go func() {
		<-ctx.Done()
		shutdown, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		_ = srv.Shutdown(shutdown)
	}()
	if err := srv.Serve(ln); !errors.Is(err, http.ErrServerClosed) {
		return err
	}
	return nil
}
