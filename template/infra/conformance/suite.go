package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"mime"
	"net/http"
	"net/url"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

// Requirement identifiers reported by the suite, in report order.
var suiteIDs = []string{"CTR-1", "CTR-2", "CTR-3", "AUT-1", "AUT-2", "AUT-3", "AUT-4", "AUT-6", "AUT-7", "AUT-8",
	"SEC-1", "SEC-3", "SEC-4", "OBS-1", "PRV-1"}

// config is the interface of the suite: an URL, a test issuer, the contract,
// the profile and the log file of the back under test.
type config struct {
	baseURL     string
	issuerURL   string
	openapi     string
	profile     string // core, full, or empty: deduced from the contract
	logFile     string // empty: the log cases fail
	metricsURL  string // empty: the metrics case is not evaluated (exec checks it)
	metricsOn   bool
	origin      string // CORS origin the back allows
	only        map[string]bool
	timeout     time.Duration
	issuerLabel string
	routesFile  string     // routes served by the back (exec: ROUTES_FILE); empty: case skipped
	vault       *vault     // exec: secrets and personal data of the whole run, shared by its passes
	issuerURLs  []string   // every issuer of the run (exec: a and b), read for the tokens they gave out
	errFile     string     // standard error of the back (exec); searched for secrets too
	shared      *sharedKey // exec only: the same subject presented by both issuers (AUT-4)
}

type result struct {
	ID     string `json:"id"`
	Case   string `json:"case"`
	Status string `json:"status"` // pass, fail, skip
	Detail string `json:"detail,omitempty"`
}

// skipError marks a case that cannot be evaluated in this mode; it is printed
// as SKIP with its reason, never hidden.
type skipError struct{ reason string }

func (e skipError) Error() string { return e.reason }

func errSkip(reason string) error { return skipError{reason} }

type testCase struct {
	id, name string
	fullOnly bool
	run      func(s *suite) error
}

// suite runs the cases against one back and keeps everything a conforming back
// must never log: tokens, session values, personal data.
type suite struct {
	cfg      config
	contract *contract
	profile  string
	client   *http.Client
	out      io.Writer
	runID    string

	responses    *responseCheck
	responsesErr error
	lastLocation string            // Location of the last created note
	issuerConf   map[string]string // audience and client_id the issuer expects (cached)
	events       map[string]string // security event name → request id of the request that must produce it

	mu       sync.Mutex
	results  []result
	secrets  []string // never in a log (AUT-7)
	personal []string // never in a log (PRV-1)
	logFound map[string]bool
	// answers of the back read during the current case, searched for the
	// known secrets once the case is over (AUT-6); csrfValues are the CSRF
	// tokens, the only secret an answer may give to the page.
	answers          []*response
	secretSet        map[string]bool
	otherSecret      map[string]bool // given as a token, a session or a code, never only as CSRF
	answersScanned   int
	metricsSeen      []*response // every metrics answer read in the pass
	metricsReadErr   error       // an answer of the metrics address that could not be read whole
	metricsProbed    bool        // the disabled metrics address was tried in this pass
	issuerUnreadable bool        // the values the issuer gave out could not be read once
	metricsOffStatus int         // its status, 0 when nothing listens
	headersChecked   int
	errorsChecked    int
	errorFaults      map[string]bool
	formatsChecked   int
	formatFaults     map[string]bool
	headerFaults     map[string]bool
	csrfValues       map[string]bool
	answerLeaks      map[string]bool
	logSearch        *logSearch // what scanLogs already searched (logs.go)
}

func newSuite(cfg config, c *contract, out io.Writer) *suite {
	profile := cfg.profile
	if profile == "" {
		profile = c.profile()
	}
	s := &suite{
		cfg: cfg, contract: c, profile: profile, out: out, runID: randomID("conf"), logFound: map[string]bool{}, events: map[string]string{},
		csrfValues: map[string]bool{}, answerLeaks: map[string]bool{}, headerFaults: map[string]bool{}, errorFaults: map[string]bool{}, formatFaults: map[string]bool{},
		client: &http.Client{
			Timeout:       cfg.timeout,
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		},
	}
	s.responses, s.responsesErr = newResponseCheck(c)
	return s
}

// decodeIssued reads the answer of /test/issued: a 200 whose object holds the
// list "issued" (empty or null when nothing was given out yet); anything else
// is an error, never an empty list.
func decodeIssued(resp *http.Response) ([]string, error) {
	var body map[string]json.RawMessage
	if err := json.NewDecoder(resp.Body).Decode(&body); err != nil {
		return nil, err
	}
	raw, present := body["issued"]
	if resp.StatusCode != http.StatusOK || !present {
		return nil, fmt.Errorf("issuer /test/issued: status %d without the list of values given out", resp.StatusCode)
	}
	var values []string
	if err := json.Unmarshal(raw, &values); err != nil {
		return nil, fmt.Errorf("issuer /test/issued: %v", err)
	}
	return values, nil
}

// recordOwn records a result whose detail is written by the suite alone (no
// part of an answer of the back): it never needs the issuer to be masked.
func (s *suite) recordOwn(id, name, status, detail string) {
	s.write(id, name, status, s.redact(detail))
}

func (s *suite) record(id, name, status, detail string) {
	if status == "fail" && detail != "" && !s.syncIssued() {
		// A token issued during the case may be in the detail, and the issuer
		// could not be read to mask it: the detail is not written.
		detail = "(detail withheld: the values the issuer gave out could not be read to mask them)"
	}
	s.write(id, name, status, s.redact(detail))
}

func (s *suite) write(id, name, status, detail string) {
	s.mu.Lock()
	s.results = append(s.results, result{ID: id, Case: name, Status: status, Detail: detail})
	s.mu.Unlock()
	line := strings.ToUpper(status) + " " + id + " " + name
	if detail != "" {
		line += ": " + detail
	}
	fmt.Fprintln(s.out, line)
}

func (s *suite) selected(id string) bool { return len(s.cfg.only) == 0 || s.cfg.only[id] }

// run executes the cases, reads the log after each one, and prints a verdict
// per requirement. It returns true when nothing failed.
func (s *suite) run(cases []testCase) bool {
	fmt.Fprintf(s.out, "CONFORMANCE_RUN: base=%s issuer=%s profile=%s run=%s\n", s.cfg.baseURL, s.cfg.issuerLabel, s.profile, s.runID)
	for _, tc := range cases {
		if !s.selected(tc.id) {
			continue
		}
		if tc.fullOnly && s.profile != "full" {
			s.record(tc.id, tc.name, "skip", "profile core: the example module is not part of the contract")
			continue
		}
		var skipped skipError
		if err := s.safely(tc.run); errors.As(err, &skipped) {
			s.record(tc.id, tc.name, "skip", skipped.reason)
		} else if err != nil {
			s.record(tc.id, tc.name, "fail", err.Error())
		} else {
			s.record(tc.id, tc.name, "pass", "")
		}
		s.scanAnswers(tc.id + " " + tc.name)
		s.scanLogs(tc.id + " " + tc.name)
	}
	s.finishAnswerCheck("answers-without-secret")
	s.finishHeaderCheck("headers-on-every-answer")
	s.finishErrorCheck("errors-without-detail")
	s.finishFormatCheck("errors-single-format")
	s.finishLogChecks()
	return s.report()
}

// safely runs a case and turns a panic (an answer the suite did not expect at
// all) into a failure of that case: the run goes on and the back is stopped.
func (s *suite) safely(run func(*suite) error) (err error) {
	defer func() {
		if p := recover(); p != nil {
			err = fmt.Errorf("unexpected answer, the case could not go on: %v", p)
		}
	}()
	return run(s)
}

// issuerSetting returns the audience or client_id the test issuer expects.
func (s *suite) issuerSetting(name string) (string, error) {
	if s.issuerConf == nil {
		resp, err := s.client.Get(s.cfg.issuerURL + "/test/config")
		if err != nil {
			return "", err
		}
		defer resp.Body.Close()
		conf := map[string]string{}
		if err := json.NewDecoder(resp.Body).Decode(&conf); err != nil {
			return "", err
		}
		s.issuerConf = conf
	}
	return s.issuerConf[name], nil
}

// codePending tells whether an authorization code is still unused at the
// issuer of the pass: a code exchanged at the token endpoint is gone.
func (s *suite) codePending(code string) (bool, error) {
	resp, err := s.client.PostForm(s.cfg.issuerURL+"/test/code", url.Values{"code": {code}})
	if err != nil {
		return false, err
	}
	defer resp.Body.Close()
	var out struct {
		Pending bool `json:"pending"`
	}
	if resp.StatusCode != http.StatusOK {
		return false, fmt.Errorf("issuer /test/code: status %d", resp.StatusCode)
	}
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return false, err
	}
	return out.Pending, nil
}

// headServed tells whether the back serves HEAD on a path: listed in
// ROUTES_FILE, or answering an anonymous HEAD with anything but 405.
func (s *suite) headServed(path, template string) (bool, error) {
	if s.servedMethods("HEAD")[template] {
		return true, nil
	}
	r, err := s.do("HEAD", path, nil)
	if err != nil {
		return false, err
	}
	return r.status != http.StatusMethodNotAllowed, nil
}

// expectHead checks HEAD on the path of a GET with the same credentials:
// exactly one of the statuses the GET must give when HEAD is served, 405 only
// when it is not served at all.
func (s *suite) expectHead(path, template string, want []int, opts ...reqOpt) error {
	served, err := s.headServed(path, template)
	if err != nil {
		return err
	}
	r, err := s.do("HEAD", path, nil, opts...)
	if err != nil {
		return err
	}
	if !served {
		if r.status != http.StatusMethodNotAllowed {
			return fmt.Errorf("HEAD %s answers %d while it is not served (expected 405)", path, r.status)
		}
		return nil
	}
	ok := false
	for _, w := range want {
		ok = ok || r.status == w
	}
	if !ok {
		return fmt.Errorf("HEAD %s is served and answers %d, expected %v like GET", path, r.status, want)
	}
	if r.status == http.StatusUnauthorized && !bearerChallenge(r.header.Get("WWW-Authenticate")) {
		return fmt.Errorf("HEAD %s: 401 without WWW-Authenticate: Bearer", path)
	}
	return nil
}

// stringField reads a non-empty string field of a JSON answer.
func stringField(body map[string]any, name string, r *response) (string, error) {
	v, ok := body[name].(string)
	if !ok || v == "" {
		return "", fmt.Errorf("answer without a non-empty string %q: %s", name, r)
	}
	return v, nil
}

func (s *suite) report() bool {
	byID := map[string]string{}
	passed, failed := 0, 0
	for _, r := range s.results {
		switch r.Status {
		case "pass":
			passed++
			if byID[r.ID] == "" {
				byID[r.ID] = "pass"
			}
		case "fail":
			failed++
			byID[r.ID] = "fail"
		}
	}
	for _, id := range suiteIDs {
		if v := byID[id]; v != "" {
			fmt.Fprintf(s.out, "VERDICT %s %s\n", id, v)
		}
	}
	verdict := "ok"
	if failed > 0 || passed == 0 { // nothing checked is never a success
		verdict = "fail"
	}
	if passed == 0 && failed == 0 {
		fmt.Fprintln(s.out, "FAIL CTR-4 nothing-checked: no case ran with this selection")
	}
	fmt.Fprintf(s.out, "CONFORMANCE: %s profile=%s issuer=%s passed=%d failed=%d\n", verdict, s.profile, s.cfg.issuerLabel, passed, failed)
	return verdict == "ok"
}

// redact hides every known secret from a message: a failure never prints a
// token in clear.
func (s *suite) redact(msg string) string {
	runSecrets, _ := s.cfg.vault.values() // the secrets of the earlier passes too
	s.mu.Lock()
	secrets := append(append([]string(nil), s.secrets...), runSecrets...)
	s.mu.Unlock()
	sort.Slice(secrets, func(i, j int) bool { return len(secrets[i]) > len(secrets[j]) })
	for _, secret := range secrets {
		if len(secret) >= 8 {
			msg = strings.ReplaceAll(msg, secret, "<redacted>")
		}
	}
	// A secret written with \uXXXX escapes cannot be cut out of the text: the
	// whole detail is withheld rather than printed.
	if unescaped := unescapeJSON(msg); unescaped != msg {
		for _, secret := range secrets {
			if len(secret) >= 8 && strings.Contains(unescaped, secret) {
				return "(detail withheld: it carries a known secret in escaped form)"
			}
		}
	}
	return msg
}

var jsonEscape = regexp.MustCompile(`\\u[0-9a-fA-F]{4}`)

// unescapeJSON turns every \uXXXX escape of a text into its character.
func unescapeJSON(v string) string {
	return jsonEscape.ReplaceAllStringFunc(v, func(e string) string {
		n, err := strconv.ParseUint(e[2:], 16, 32)
		if err != nil {
			return e
		}
		return string(rune(n))
	})
}

func (s *suite) remember(secrets ...string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.secretSet == nil {
		s.secretSet = map[string]bool{}
	}
	if s.otherSecret == nil {
		s.otherSecret = map[string]bool{}
	}
	added := false
	for _, v := range secrets {
		if len(v) < 8 {
			continue
		}
		s.otherSecret[v] = true
		if !s.secretSet[v] { // known once: the issuer is read again after every case
			s.secretSet[v] = true
			s.secrets = append(s.secrets, v)
			added = true
		}
	}
	if added {
		sort.Slice(s.secrets, func(i, j int) bool { return len(s.secrets[i]) > len(s.secrets[j]) })
	}
	s.cfg.vault.add(secrets, nil)
}

// rememberCSRF keeps a CSRF token: never in a log (AUT-7), but the one secret
// an answer may give to the page, unless it is also known as another secret.
func (s *suite) rememberCSRF(v string) {
	s.mu.Lock()
	s.csrfValues[v] = true
	if s.secretSet == nil {
		s.secretSet = map[string]bool{}
	}
	if len(v) >= 8 && !s.secretSet[v] {
		s.secretSet[v] = true
		s.secrets = append(s.secrets, v)
		sort.Slice(s.secrets, func(i, j int) bool { return len(s.secrets[i]) > len(s.secrets[j]) })
	}
	s.mu.Unlock()
	s.cfg.vault.addCSRF(v)
}

func (s *suite) rememberPersonal(values ...string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.personal = append(s.personal, values...)
	s.cfg.vault.add(nil, values)
}

// vault keeps every secret and personal value of a whole exec run: a value
// given in one pass is still searched in the outputs of the later passes.
type vault struct {
	mu       sync.Mutex
	secrets  []string
	personal []string
	known    map[string]bool
	csrf     map[string]bool // CSRF tokens: the only secret an answer may give to the page
}

// addCSRF marks a CSRF token for the whole run.
func (v *vault) addCSRF(x string) {
	if v == nil {
		return
	}
	v.mu.Lock()
	defer v.mu.Unlock()
	if v.csrf == nil {
		v.csrf = map[string]bool{}
	}
	v.csrf[x] = true
	if v.known == nil {
		v.known = map[string]bool{}
	}
	if len(x) >= 8 && !v.known["s:"+x] && !v.known["c:"+x] { // still searched in the logs of later passes
		v.known["c:"+x] = true
		v.secrets = append(v.secrets, x)
	}
}

// knownSecret tells whether a value was given as a secret in the run.
func (v *vault) knownSecret(x string) bool {
	if v == nil {
		return false
	}
	v.mu.Lock()
	defer v.mu.Unlock()
	return v.known["s:"+x]
}

// isCSRF tells whether a value is a CSRF token of the run.
func (v *vault) isCSRF(x string) bool {
	if v == nil {
		return false
	}
	v.mu.Lock()
	defer v.mu.Unlock()
	return v.csrf[x]
}

func (v *vault) add(secrets, personal []string) {
	if v == nil {
		return
	}
	v.mu.Lock()
	defer v.mu.Unlock()
	if v.known == nil {
		v.known = map[string]bool{}
	}
	for _, x := range secrets {
		if len(x) >= 8 && !v.known["s:"+x] {
			v.known["s:"+x] = true
			v.secrets = append(v.secrets, x)
		}
	}
	for _, x := range personal {
		if !v.known["p:"+x] {
			v.known["p:"+x] = true
			v.personal = append(v.personal, x)
		}
	}
}

func (v *vault) values() ([]string, []string) {
	if v == nil {
		return nil, nil
	}
	v.mu.Lock()
	defer v.mu.Unlock()
	return append([]string(nil), v.secrets...), append([]string(nil), v.personal...)
}

// response is one HTTP exchange, kept for assertions and messages.
type response struct {
	method, path string
	status       int
	header       http.Header
	body         []byte
}

func (r *response) String() string {
	body := string(r.body)
	if len(body) > 300 {
		body = body[:300] + "…"
	}
	return fmt.Sprintf("%s %s → %d %s", r.method, r.path, r.status, strings.TrimSpace(body))
}

func (r *response) json() (map[string]any, error) {
	var m map[string]any
	if err := json.Unmarshal(r.body, &m); err != nil {
		return nil, fmt.Errorf("%s: body is not a JSON object", r)
	}
	return m, nil
}

type reqOpt func(*http.Request)

func bearer(token string) reqOpt {
	return func(r *http.Request) { r.Header.Set("Authorization", "Bearer "+token) }
}
func header(k, v string) reqOpt { return func(r *http.Request) { r.Header.Set(k, v) } }
func cookies(list []*http.Cookie) reqOpt {
	return func(r *http.Request) {
		for _, c := range list {
			r.AddCookie(&http.Cookie{Name: c.Name, Value: c.Value})
		}
	}
}

// do sends a request; body is JSON-encoded unless it is []byte (sent as is).
func (s *suite) do(method, path string, body any, opts ...reqOpt) (*response, error) {
	target := path
	if !strings.HasPrefix(path, "http://") && !strings.HasPrefix(path, "https://") {
		target = strings.TrimRight(s.cfg.baseURL, "/") + path
	}
	var reader io.Reader
	contentType := ""
	switch b := body.(type) {
	case nil:
	case []byte:
		reader, contentType = bytes.NewReader(b), "application/json"
	default:
		raw, err := json.Marshal(b)
		if err != nil {
			return nil, err
		}
		reader, contentType = bytes.NewReader(raw), "application/json"
	}
	req, err := http.NewRequest(method, target, reader)
	if err != nil {
		return nil, err
	}
	if contentType != "" {
		req.Header.Set("Content-Type", contentType)
	}
	req.Header.Set("Accept", "application/json")
	if s.selected("SEC-4") && s.cfg.origin != "" && browserCalled(target, s.cfg.baseURL) {
		req.Header.Set("Origin", s.cfg.origin) // as the front sends it; a case may set another origin
	}
	for _, o := range opts {
		o(req)
	}
	resp, err := s.client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("%s %s: %w", method, path, err)
	}
	defer resp.Body.Close()
	// Every answer of the back under test is checked against the contract,
	// whether the request was given as a path or as an absolute URL of the back.
	base := strings.TrimRight(s.cfg.baseURL, "/")
	rel := ""
	switch {
	case target != path && strings.HasPrefix(path, "/"):
		rel = path
	case strings.HasPrefix(target, base+"/"):
		rel = strings.TrimPrefix(target, base)
	}
	const bodyLimit = 1 << 20
	raw, err := io.ReadAll(io.LimitReader(resp.Body, bodyLimit+1))
	if err != nil {
		return nil, fmt.Errorf("%s %s: read body: %w", method, path, err)
	}
	if len(raw) > bodyLimit { // never judge a part of the answer as the whole
		msg := fmt.Sprintf("%s %s → %d: the answer is larger than %d bytes, it cannot be checked to its end", method, path, resp.StatusCode, bodyLimit)
		if s.responses != nil && rel != "" {
			s.responses.violation(msg)
		}
		return nil, errors.New(msg)
	}
	out := &response{method: method, path: path, status: resp.StatusCode, header: resp.Header, body: raw}
	if rel != "" { // a session set by the back is a secret from the first answer on, failed ones included
		for _, c := range resp.Cookies() {
			if c.Name == sessionCookie && c.Value != "" {
				s.remember(c.Value)
			}
		}
	}
	if s.responses != nil && rel != "" {
		s.responses.check(s.contract, method, rel, out)
	}
	if rel != "" && s.selected("AUT-6") {
		s.mu.Lock()
		s.answers = append(s.answers, out)
		s.mu.Unlock()
	}
	if rel != "" && s.selected("SEC-4") {
		s.checkAnswerHeaders(out, req.Header.Get("Origin"), browserCalled(target, s.cfg.baseURL))
	}
	if rel != "" && s.selected("SEC-3") && out.status >= 400 {
		s.checkErrorDetail(out)
	}
	if rel != "" && s.selected("CTR-3") && out.status >= 400 && method != "HEAD" {
		s.checkErrorFormat(out)
	}
	return out, nil
}

// checkErrorDetail: an error answer of the back, whatever the case and the
// way in, gives no internal detail, in its raw or decoded text (SEC-3).
func (s *suite) checkErrorDetail(r *response) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.errorsChecked++
	if internalDetail.Match(r.body) || internalDetail.Match(decodedStrings(r.body)) {
		route := r.path
		if i := strings.IndexAny(route, "?"); i >= 0 {
			route = route[:i]
		}
		s.errorFaults[fmt.Sprintf("%s %s → %d exposes an internal detail", r.method, route, r.status)] = true
	}
}

// checkErrorFormat: every error answer of the back with a body, on a route of
// the contract or not (an undeclared path, a refused method), has the single
// format (CTR-3).
func (s *suite) checkErrorFormat(r *response) {
	err := s.problemFormat(r, "")
	if err == nil && s.responses != nil {
		// The whole schema of the error answer, every field typed: the one of
		// its operation, or outside the contract the default error answer.
		method, path := r.method, r.path
		if _, inContract := s.contract.match(r.method, r.path); !inContract {
			method, path = "GET", "/healthz"
		}
		if v := s.responses.violationsAs(s.contract, method, path, r); len(v) > 0 {
			err = fmt.Errorf("not the Problem schema of the contract: %s", v[0])
		}
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	s.formatsChecked++
	if err != nil {
		route := r.path
		if i := strings.IndexAny(route, "?"); i >= 0 {
			route = route[:i]
		}
		s.formatFaults[fmt.Sprintf("%s %s → %d: %v", r.method, route, r.status, firstLine(err.Error()))] = true
	}
}

// finishFormatCheck gives the verdict of checkErrorFormat under the case name.
func (s *suite) finishFormatCheck(name string) bool {
	if !s.selected("CTR-3") {
		return true
	}
	s.mu.Lock()
	checked := s.formatsChecked
	faults := make([]string, 0, len(s.formatFaults))
	for f := range s.formatFaults {
		faults = append(faults, f)
	}
	s.mu.Unlock()
	sort.Strings(faults)
	switch {
	case len(faults) > 0:
		if len(faults) > 3 {
			faults = append(faults[:3], fmt.Sprintf("and %d more", len(faults)-3))
		}
		s.record("CTR-3", name, "fail", strings.Join(faults, "; "))
		return false
	case checked > 0:
		s.record("CTR-3", name, "pass", fmt.Sprintf("%d error answers of the back checked", checked))
	}
	return true
}

func firstLine(v string) string {
	if i := strings.IndexByte(v, '\n'); i >= 0 {
		return v[:i]
	}
	if len(v) > 160 {
		return v[:160]
	}
	return v
}

// finishErrorCheck gives the verdict of checkErrorDetail under the case name.
func (s *suite) finishErrorCheck(name string) bool {
	if !s.selected("SEC-3") {
		return true
	}
	s.mu.Lock()
	checked := s.errorsChecked
	faults := make([]string, 0, len(s.errorFaults))
	for f := range s.errorFaults {
		faults = append(faults, f)
	}
	s.mu.Unlock()
	sort.Strings(faults)
	switch {
	case len(faults) > 0:
		if len(faults) > 3 {
			faults = append(faults[:3], fmt.Sprintf("and %d more", len(faults)-3))
		}
		s.record("SEC-3", name, "fail", strings.Join(faults, "; "))
		return false
	case checked > 0:
		s.record("SEC-3", name, "pass", fmt.Sprintf("%d error answers of the back checked", checked))
	}
	return true
}

// browserCalled tells whether the front calls this address of the back with
// fetch (the API and the session routes), so its answers need the CORS grant.
func browserCalled(target, base string) bool {
	rel := strings.TrimPrefix(target, strings.TrimRight(base, "/"))
	if rel == target {
		return false
	}
	for _, p := range []string{"/v1/", "/auth/session", "/auth/logout"} {
		if strings.HasPrefix(rel, p) {
			return true
		}
	}
	return false
}

// securityHeaderFault names the first security header an answer lacks (SEC-4).
func securityHeaderFault(h http.Header) string {
	switch {
	case !strings.EqualFold(h.Get("X-Content-Type-Options"), "nosniff"):
		return "X-Content-Type-Options: nosniff missing"
	case h.Get("Referrer-Policy") == "":
		return "Referrer-Policy missing"
	case !strings.Contains(h.Get("Content-Security-Policy"), "frame-ancestors 'none'") && !strings.EqualFold(h.Get("X-Frame-Options"), "DENY"):
		return "framing not denied (CSP frame-ancestors 'none' or X-Frame-Options: DENY)"
	case !strings.Contains(h.Get("Strict-Transport-Security"), "max-age="):
		return "Strict-Transport-Security missing"
	}
	return ""
}

// checkAnswerHeaders: every answer of the back carries the security headers;
// an answer to the allowed origin on a route the front calls carries the CORS
// grant (origin, credentials, Vary: Origin), errors included (SEC-4).
func (s *suite) checkAnswerHeaders(r *response, origin string, api bool) {
	fault := securityHeaderFault(r.header)
	if fault == "" && api && origin != "" && origin == s.cfg.origin && r.method != "OPTIONS" {
		vary := strings.ToLower(strings.Join(r.header.Values("Vary"), ","))
		if r.header.Get("Access-Control-Allow-Origin") != origin || r.header.Get("Access-Control-Allow-Credentials") != "true" || !strings.Contains(vary, "origin") {
			fault = "no CORS grant for the allowed origin (Access-Control-Allow-Origin, Allow-Credentials: true, Vary: Origin)"
		}
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	s.headersChecked++
	if fault != "" {
		route := r.path
		if i := strings.IndexAny(route, "?"); i >= 0 {
			route = route[:i]
		}
		s.headerFaults[fmt.Sprintf("%s %s → %d: %s", r.method, route, r.status, fault)] = true
	}
}

// finishHeaderCheck gives the verdict of checkAnswerHeaders under the case
// name; it returns false on a fault. A pass that read no answer gives none.
func (s *suite) finishHeaderCheck(name string) bool {
	if !s.selected("SEC-4") {
		return true
	}
	s.mu.Lock()
	checked := s.headersChecked
	faults := make([]string, 0, len(s.headerFaults))
	for f := range s.headerFaults {
		faults = append(faults, f)
	}
	s.mu.Unlock()
	sort.Strings(faults)
	switch {
	case len(faults) > 0:
		if len(faults) > 3 {
			faults = append(faults[:3], fmt.Sprintf("and %d more", len(faults)-3))
		}
		s.record("SEC-4", name, "fail", strings.Join(faults, "; "))
		return false
	case checked > 0:
		s.record("SEC-4", name, "pass", fmt.Sprintf("%d answers of the back checked", checked))
	}
	return true
}

// scanAnswers searches the answers of the back read during the case, body
// and headers the page can read, for every token, session and code known once
// the case is over (the issuer is read again first), in this pass or an
// earlier one of the run: an answer, error or success, never gives one to the
// page (AUT-6, SEC-3). Only a CSRF token may be given; a cookie marked
// HttpOnly is not readable by the page.
func (s *suite) scanAnswers(after string) {
	if !s.selected("AUT-6") {
		return
	}
	if !s.syncIssued() {
		return // the answers stay pending: searched once the issuer can be read again
	}
	runSecrets, _ := s.cfg.vault.values()
	s.mu.Lock()
	answers := s.answers
	s.answers = nil
	secrets := append(append([]string(nil), s.secrets...), runSecrets...)
	s.mu.Unlock()
	var hidden []string
	for _, v := range secrets {
		s.mu.Lock()
		csrf := s.csrfValues[v]
		s.mu.Unlock()
		// A CSRF token may reach the page, unless the same value is also a
		// token, a session or a code, even one discovered later.
		if !(csrf || s.cfg.vault.isCSRF(v)) || s.knownSecret(v) {
			hidden = append(hidden, v)
		}
	}
	for _, r := range answers {
		readable := append(pageReadable(r), decodedStrings(r.body)...)
		for _, v := range hidden {
			if !bytes.Contains(readable, []byte(v)) {
				continue
			}
			s.mu.Lock()
			s.answerLeaks[fmt.Sprintf("%s %s → %d gives a token, a session or a code to the page (case %s)", r.method, r.path, r.status, after)] = true
			s.mu.Unlock()
			break
		}
	}
	s.mu.Lock()
	s.answersScanned += len(answers)
	s.mu.Unlock()
}

// anyFailure tells whether a case of this suite was recorded as failed: the
// verdict of a pass takes every recorded result into account.
func (s *suite) anyFailure() bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	for _, r := range s.results {
		if r.Status == "fail" {
			return true
		}
	}
	return false
}

// adoptProbes takes the answers the launcher read while waiting for the back
// to be ready, redirections included: they are validated against the
// contract (CTR-1), an error answer must have the single format without
// internal detail (SEC-3), and they are searched and checked as any other
// answer (AUT-6, SEC-4).
func (s *suite) adoptProbes(probes []*response) {
	var faults []string
	for _, r := range probes {
		if s.responses != nil {
			s.responses.checkProbe(s.contract, r.method, r.path, r)
		}
		if r.status >= 400 {
			if err := s.checkProblem(r, ""); err != nil {
				faults = append(faults, err.Error())
			}
		}
		if s.selected("AUT-6") {
			s.mu.Lock()
			s.answers = append(s.answers, r)
			s.mu.Unlock()
		}
		if s.selected("SEC-4") {
			s.checkAnswerHeaders(r, "", false)
		}
	}
	switch {
	case !s.selected("SEC-3") || len(probes) == 0:
	case len(faults) > 0:
		s.record("SEC-3", "start-answers-checked", "fail", "while the back started: "+strings.Join(faults, "; "))
	default:
		s.record("SEC-3", "start-answers-checked", "pass", fmt.Sprintf("%d answers read while the back started", len(probes)))
	}
}

// decodedStrings returns every string (keys and values) of a JSON document,
// or of each JSON line of a log, once decoded: a value written with \uXXXX
// escapes is found as well as a literal one.
func decodedStrings(raw []byte) []byte {
	var doc any
	if json.Unmarshal(raw, &doc) == nil {
		return appendStrings(nil, doc)
	}
	return decodedLineStrings(raw)
}

// decodedLineStrings returns the strings of each line of raw that is a JSON
// document by itself: the form decodedStrings gives when raw as a whole is not
// one document.
func decodedLineStrings(raw []byte) []byte {
	var out []byte
	var doc any
	for _, line := range bytes.Split(raw, []byte("\n")) {
		if json.Unmarshal(line, &doc) == nil {
			out = appendStrings(out, doc)
		}
	}
	return out
}

// appendStrings appends every string (keys and values) of a decoded JSON
// value to out, each one after a line break.
func appendStrings(out []byte, v any) []byte {
	switch x := v.(type) {
	case string:
		out = append(append(out, '\n'), x...)
	case []any:
		for _, e := range x {
			out = appendStrings(out, e)
		}
	case map[string]any:
		for k, e := range x {
			out = append(append(out, '\n'), k...)
			out = appendStrings(out, e)
		}
	}
	return out
}

// knownSecret tells whether a value is already a token, session or code of
// the run (a CSRF token must never be one of them).
func (s *suite) knownSecret(v string) bool {
	s.mu.Lock()
	known := s.otherSecret[v]
	s.mu.Unlock()
	return known || s.cfg.vault.knownSecret(v)
}

// pageReadable is what the page can read of an answer: its body and its
// headers, except the cookies marked HttpOnly.
func pageReadable(r *response) []byte {
	out := append([]byte(nil), r.body...)
	for name, values := range r.header {
		for _, v := range values {
			if http.CanonicalHeaderKey(name) == "Set-Cookie" {
				if c, err := http.ParseSetCookie(v); err == nil && c.HttpOnly {
					continue
				}
			}
			out = append(append(append(out, '\n'), name+": "...), v...)
		}
	}
	return out
}

// finishAnswerCheck gives the verdict of scanAnswers under the case name; it
// returns false when a leak was found. A pass that read no answer of the
// back gives no verdict.
func (s *suite) finishAnswerCheck(name string) bool {
	if !s.selected("AUT-6") {
		return true
	}
	s.scanAnswers("the end of the pass") // the answers still pending, if any
	s.mu.Lock()
	pending, unreadable := len(s.answers), s.issuerUnreadable
	s.mu.Unlock()
	if pending > 0 || unreadable {
		s.recordOwn("AUT-6", name, "fail", fmt.Sprintf("the values the issuer gave out could not be read: the search proves nothing (%d answers not searched)", pending))
		return false
	}
	s.mu.Lock()
	scanned := s.answersScanned
	leaks := make([]string, 0, len(s.answerLeaks))
	for l := range s.answerLeaks {
		leaks = append(leaks, l)
	}
	s.mu.Unlock()
	sort.Strings(leaks)
	switch {
	case len(leaks) > 0:
		if len(leaks) > 3 {
			leaks = append(leaks[:3], fmt.Sprintf("and %d more", len(leaks)-3))
		}
		s.record("AUT-6", name, "fail", strings.Join(leaks, "; "))
		return false
	case scanned > 0:
		s.record("AUT-6", name, "pass", fmt.Sprintf("%d answers of the back searched after their case", scanned))
	}
	return true
}

// syncIssued adds to the secrets every token and code the issuers of the run
// gave out, including those the back received directly at sign-in.
func (s *suite) syncIssued() bool {
	urls := s.cfg.issuerURLs
	if len(urls) == 0 {
		urls = []string{s.cfg.issuerURL}
	}
	ok := true
	defer func() {
		if !ok { // the searches for secrets cannot prove anything any more (AUT-6, AUT-7, PRV-1)
			s.mu.Lock()
			s.issuerUnreadable = true
			s.mu.Unlock()
		}
	}()
	for _, u := range urls {
		resp, err := s.client.Get(u + "/test/issued")
		if err != nil {
			ok = false
			continue
		}
		values, err := decodeIssued(resp)
		resp.Body.Close()
		if err != nil {
			ok = false
			continue
		}
		for _, v := range values {
			parts := strings.Split(v, ".")
			s.remember(v, parts[len(parts)-1])
		}
	}
	return ok
}

// mint asks the test issuer for a token; every minted token is a secret.
func (s *suite) mint(kind, subject string, roles *[]string, email, name string) (string, error) {
	return s.mintWith(mintRequest{Kind: kind, Subject: subject, Roles: roles, Email: email, Name: name})
}

func (s *suite) mintWith(req mintRequest) (string, error) {
	kind := req.Kind
	raw, _ := json.Marshal(req)
	resp, err := s.client.Post(s.cfg.issuerURL+"/test/mint", "application/json", bytes.NewReader(raw))
	if err != nil {
		return "", fmt.Errorf("test issuer %s unreachable: %w", s.cfg.issuerURL, err)
	}
	defer resp.Body.Close()
	var out map[string]string
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil || resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("test issuer refused to mint %s: %d %v", kind, resp.StatusCode, out["error"])
	}
	token := out["token"]
	parts := strings.Split(token, ".")
	s.remember(token, parts[len(parts)-1])
	return token, nil
}

// user is one test identity of the run, with the personal data its token carries.
type user struct{ sub, email, name, token string }

func (s *suite) newUser(label string, roles *[]string) (*user, error) {
	u := &user{sub: s.runID + "-" + label}
	u.email, u.name = u.sub+"@example.test", "Tester "+strings.ToUpper(label[:1])+label[1:]+" "+s.runID
	s.rememberPersonal(u.email, u.name)
	token, err := s.mint("valid", u.sub, roles, u.email, u.name)
	u.token = token
	return u, err
}

func expectStatus(r *response, want ...int) error {
	for _, w := range want {
		if r.status == w {
			return nil
		}
	}
	return fmt.Errorf("expected %v: %s", want, r)
}

var internalDetail = regexp.MustCompile(`(?i)(goroutine \d|panic:|traceback|exception|\.go:\d+|\.py", line|\.cs:line|\.java:\d+|sqlstate|syntax error at or near|stack ?trace|/home/|/users/|/src/|c:\\\\|dial tcp|connection refused|econnrefused|pq:|pgx|npgsql|psycopg|asyncpg|sqlalchemy)`)

// expectProblem checks the single error format (RFC 9457): status, media type,
// required fields, enumerated code, no internal detail.
func (s *suite) expectProblem(r *response, status int, code string) error {
	if err := expectStatus(r, status); err != nil {
		return err
	}
	return s.checkProblem(r, code)
}

func (s *suite) checkProblem(r *response, code string) error {
	if err := s.problemFormat(r, code); err != nil {
		return err
	}
	if internalDetail.Match(r.body) || internalDetail.Match(decodedStrings(r.body)) {
		return fmt.Errorf("error body exposes an internal detail: %s", r)
	}
	return nil
}

// problemFormat checks the single error format (RFC 9457) alone: media type,
// required fields, status, enumerated code.
func (s *suite) problemFormat(r *response, code string) error {
	ct := r.header.Get("Content-Type")
	if media, _, err := mime.ParseMediaType(ct); err != nil || media != "application/problem+json" {
		return fmt.Errorf("error is %q, not application/problem+json: %s", ct, r)
	}
	p, err := r.json()
	if err != nil {
		return err
	}
	for _, f := range []string{"type", "title", "code"} {
		if v, ok := p[f].(string); !ok || v == "" {
			return fmt.Errorf("problem without %s: %s", f, r)
		}
	}
	if st, ok := p["status"].(float64); !ok || st != float64(r.status) { // an integer, equal to the HTTP status
		return fmt.Errorf("problem status %v differs from HTTP status: %s", p["status"], r)
	}
	if !contains(s.contract.errorCodes(), p["code"].(string)) {
		return fmt.Errorf("error code %q is not enumerated in components.schemas.ErrorCode: %s", p["code"], r)
	}
	if code != "" && p["code"] != code {
		return fmt.Errorf("expected code %s: %s", code, r)
	}
	return nil
}

// expectUnauthenticated: 401, WWW-Authenticate: Bearer, code unauthenticated.
// bearerChallenge: the authentication scheme of the challenge is exactly
// Bearer (any case), not a word that only starts with it.
func bearerChallenge(v string) bool {
	scheme, _, _ := strings.Cut(strings.TrimSpace(v), " ")
	return strings.EqualFold(scheme, "Bearer")
}

func (s *suite) expectUnauthenticated(r *response) error {
	if err := s.expectProblem(r, http.StatusUnauthorized, "unauthenticated"); err != nil {
		return err
	}
	if !bearerChallenge(r.header.Get("WWW-Authenticate")) {
		return fmt.Errorf("401 without WWW-Authenticate: Bearer: %s", r)
	}
	return nil
}

func queryEscape(v string) string { return url.QueryEscape(v) }
