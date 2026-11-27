package main

import (
	"bytes"
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	mrand "math/rand/v2"
	"mime"
	"net"
	"net/http"
	"net/url"
	"os"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

type user struct {
	ID        string    `json:"id"`
	Roles     []string  `json:"roles"`
	CreatedAt time.Time `json:"createdAt"`
}

type note struct {
	ID        string    `json:"id"`
	Owner     string    `json:"owner"`
	Title     string    `json:"title"`
	Body      string    `json:"body"`
	CreatedAt time.Time `json:"createdAt"`
	UpdatedAt time.Time `json:"updatedAt"`
}

// session is a web session: the cookie carries only its id; the tokens stay
// on the server.
type session struct {
	id, csrf  string
	who       identity
	access    string // only exposed by the session-exposes-token witness
	refresh   string
	accessExp time.Time
}

type pendingLogin struct{ verifier, nonce string }

// store keeps users and notes in a state file (when given) so that they
// survive a restart, like a database would; sessions stay in memory.
type store struct {
	mu    sync.Mutex
	file  string
	Users map[string]*user  `json:"users"` // key: issuer|subject
	Notes map[string]*note  `json:"notes"`
	Stale map[string]string `json:"stale,omitempty"` // only kept by the stale-secrets-logged witness
	// LastSession is only kept by the stale-session-in-error witness; previous
	// is its value when the process started (a session of an earlier run).
	LastSession string `json:"last_session,omitempty"`
	LastEmail   string `json:"last_email,omitempty"` // only kept by the metrics-off-pii witness
	LastToken   string `json:"last_token,omitempty"` // only kept by the metrics-off-logs-token witness
	// LeakedToken is the value a witness wrote on purpose (back-exit-token,
	// back-hang-token), kept for the check that it never reaches the report.
	LeakedToken string `json:"leaked_token,omitempty"`
	// Starts counts the starts of the back, only for the witnesses that fail
	// from the third start on (the last pass and the database-down pass).
	Starts   int `json:"starts,omitempty"`
	previous string
	sessions map[string]*session
	logins   map[string]pendingLogin // key: state
}

func newStore(file string) *store {
	st := &store{file: file, Users: map[string]*user{}, Notes: map[string]*note{}, sessions: map[string]*session{}, logins: map[string]pendingLogin{}}
	if raw, err := os.ReadFile(file); err == nil && file != "" {
		_ = json.Unmarshal(raw, st)
	}
	st.previous = st.LastSession
	return st
}

// save writes the state; the caller holds the lock.
func (st *store) save() {
	if st.file == "" {
		return
	}
	raw, _ := json.Marshal(st)
	_ = os.WriteFile(st.file, raw, 0o600)
}

func token(n int) string {
	b := make([]byte, n)
	_, _ = rand.Read(b)
	return base64.RawURLEncoding.EncodeToString(b)
}

func uuid() string {
	b := make([]byte, 16)
	_, _ = rand.Read(b)
	b[6], b[8] = b[6]&0x0f|0x40, b[8]&0x3f|0x80
	return fmt.Sprintf("%x-%x-%x-%x-%x", b[0:4], b[4:6], b[6:8], b[8:10], b[10:16])
}

type ctxKey struct{}

func requestID(r *http.Request) string { s, _ := r.Context().Value(ctxKey{}).(string); return s }

// event writes one security log event (stack-auth.md): no token, no personal data.
func (s *server) event(r *http.Request, name string, attrs ...any) {
	if has("security-events-missing") {
		return
	}
	rid := requestID(r)
	if has("security-events-unbound") {
		rid = uuid()
	}
	s.log.Info("security", append([]any{"event", name, "request_id", rid}, attrs...)...)
}

var safeRequestID = regexp.MustCompile(`^[A-Za-z0-9._-]{1,128}$`)

// middleware: request id, security headers, CORS, structured access log.
func (s *server) middleware(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		began := time.Now()
		s.mu.Lock()
		s.requests++
		s.mu.Unlock()
		rid := r.Header.Get("X-Request-Id")
		if !safeRequestID.MatchString(rid) {
			rid = uuid()
		}
		h := w.Header()
		if !has("request-id-dropped") {
			h.Set("X-Request-Id", rid)
		}
		notes := strings.HasPrefix(r.URL.Path, "/v1/notes")
		if !has("headers-missing") && !(has("notes-headers-missing") && notes) {
			h.Set("X-Content-Type-Options", "nosniff")
			h.Set("Referrer-Policy", "no-referrer")
			h.Set("X-Frame-Options", "DENY")
			h.Set("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'")
			h.Set("Strict-Transport-Security", "max-age=63072000; includeSubDomains")
		}
		origin := r.Header.Get("Origin")
		switch {
		case has("cors-wildcard"):
			h.Set("Access-Control-Allow-Origin", "*")
		case has("notes-cors-missing") && notes && r.Method != http.MethodOptions: // preflight granted, real answer not
		case has("notes-cors-any") && notes && origin != "": // the notes open to any origin
			h.Set("Access-Control-Allow-Origin", origin)
			h.Set("Access-Control-Allow-Credentials", "true")
			h.Add("Vary", "Origin")
		case origin != "" && s.cfg.origins[origin]:
			h.Set("Access-Control-Allow-Origin", origin)
			h.Set("Access-Control-Allow-Credentials", "true")
			h.Add("Vary", "Origin")
		}
		if h.Get("Access-Control-Allow-Credentials") != "" { // a value the browser refuses (Fetch wants exactly true)
			preflight := r.Method == http.MethodOptions && r.Header.Get("Access-Control-Request-Method") != ""
			if (has("preflight-credentials-True") && preflight) || (has("real-credentials-True") && !preflight) {
				h.Set("Access-Control-Allow-Credentials", "True")
			}
		}
		if r.Method == http.MethodOptions && r.Header.Get("Access-Control-Request-Method") != "" {
			if h.Get("Access-Control-Allow-Origin") != "" {
				methods := "GET, POST, PATCH, DELETE"
				if has("cors-methods-missing") {
					methods = "GET, POST"
				}
				if has("preflight-methods-lowercase") { // the browser compares methods exactly
					methods = "get, post, patch, delete"
				}
				h.Set("Access-Control-Allow-Methods", methods)
				allowed := "Authorization, Content-Type, X-CSRF-Token, X-Request-Id"
				if has("cors-headers-missing") {
					allowed = "Content-Type, X-CSRF-Token"
				}
				h.Set("Access-Control-Allow-Headers", allowed)
			}
			if has("preflight-304") && h.Get("Access-Control-Allow-Origin") != "" { // every header, but not a 2xx
				w.WriteHeader(http.StatusNotModified)
				return
			}
			w.WriteHeader(http.StatusNoContent)
			return
		}
		rec := &recorder{ResponseWriter: w, status: http.StatusOK}
		next.ServeHTTP(rec, r.WithContext(context.WithValue(r.Context(), ctxKey{}, rid)))
		attrs := []any{"request_id", rid, "method", r.Method, "path", r.URL.Path, "status", rec.status,
			"duration_ms", time.Since(began).Milliseconds()}
		if has("token-logged") {
			attrs = append(attrs, "authorization", r.Header.Get("Authorization"))
		}
		if auth := r.Header.Get("Authorization"); has("token-logged-escaped") && auth != "" {
			rawLog("request", "authorization", auth)
		}
		if auth := r.Header.Get("Authorization"); auth != "" {
			if has("stale-secrets-logged") && strings.HasSuffix(s.cfg.issuer, "/b") {
				claims, _ := unverifiedClaims(strings.TrimPrefix(auth, "Bearer "))
				if email, _ := claims["email"].(string); email != "" {
					s.store.mu.Lock()
					s.store.Stale = map[string]string{"token": auth, "email": email}
					s.store.save()
					s.store.mu.Unlock()
				}
			}
			if has("stderr-token-logged") {
				fmt.Fprintln(os.Stderr, "debug authorization:", auth)
			}
			if has("shutdown-token-logged") {
				s.mu.Lock()
				s.lastAuth = auth
				s.mu.Unlock()
			}
		}
		s.log.Info("request", attrs...)
	})
}

type recorder struct {
	http.ResponseWriter
	status int
}

func (r *recorder) WriteHeader(code int) {
	r.status = code
	r.ResponseWriter.WriteHeader(code)
}

var titles = map[string]string{
	"bad_request": "Bad request", "invalid_cursor": "Invalid cursor", "unauthenticated": "Authentication required",
	"forbidden": "Forbidden", "csrf_failed": "CSRF check failed", "not_found": "Not found",
	"method_not_allowed": "Method not allowed", "payload_too_large": "Payload too large",
	"unsupported_media_type": "Unsupported media type", "validation_failed": "Validation failed",
	"rate_limited": "Too many requests", "internal_error": "Internal error", "unavailable": "Service unavailable",
}

// databaseUp tells whether the database of DATABASE_URL answers; without it,
// the state file plays the database and is always there.
func (s *server) databaseUp() bool {
	if s.cfg.database == "" {
		return true
	}
	conn, err := net.DialTimeout("tcp", s.cfg.database, 300*time.Millisecond)
	if err != nil {
		return false
	}
	conn.Close()
	return true
}

type fieldError struct {
	Field   string `json:"field"`
	Message string `json:"message"`
}

func problem(w http.ResponseWriter, status int, code string, fields ...fieldError) {
	if has("errors-plain") {
		w.Header().Set("Content-Type", "text/plain; charset=utf-8")
		w.WriteHeader(status)
		fmt.Fprintln(w, titles[code])
		return
	}
	if has("error-code-unknown") {
		code = strings.ReplaceAll(code, "_", "-")
	}
	body := map[string]any{"type": "about:blank", "title": titles[code], "status": status, "code": code}
	if len(fields) > 0 {
		body["errors"] = fields
	}
	if has("errors-leak") {
		body["detail"] = "handler failed at internal/platform/http.go:57"
	}
	if status == http.StatusUnauthorized && !has("www-authenticate-missing") {
		w.Header().Set("WWW-Authenticate", `Bearer realm="api"`)
		if has("www-authenticate-bearerevil") { // a scheme that only starts with Bearer
			w.Header().Set("WWW-Authenticate", `BearerEvil realm="api"`)
		}
	}
	w.Header().Set("Content-Type", "application/problem+json")
	w.WriteHeader(status)
	if has("errors-leak-escaped") { // the internal detail, written with escapes
		raw, _ := json.Marshal(body)
		fmt.Fprintf(w, "%s,\"detail\":\"%s\"}\n", raw[:len(raw)-1], escapeAll("handler failed at internal/platform/http.go:57"))
		return
	}
	_ = json.NewEncoder(w).Encode(body)
}

// deny answers 401 or 403 and writes the security event of the refusal.
func (s *server) deny(w http.ResponseWriter, r *http.Request, status int, code string) {
	s.event(r, "auth.access.denied", "status", status, "code", code)
	s.store.mu.Lock()
	previous := s.store.previous
	s.store.mu.Unlock()
	if has("stale-session-in-error") && previous != "" { // a session of the earlier run, in a right refusal
		problemDetail(w, status, code, "last session "+previous)
		return
	}
	problem(w, status, code)
}

// escapeAll writes every character of a JSON string as \uXXXX: the same
// value once decoded, but never in its literal form (witnesses only).
func escapeAll(v string) string {
	var b strings.Builder
	for _, r := range v {
		fmt.Fprintf(&b, "\\u%04x", r)
	}
	return b.String()
}

// rawLog writes one JSON log line by hand, with an escaped value.
func rawLog(msg, key, value string) {
	fmt.Fprintf(os.Stdout, "{\"time\":%q,\"level\":\"INFO\",\"msg\":%q,\"%s\":\"%s\"}\n", time.Now().Format(time.RFC3339Nano), msg, key, escapeAll(value))
}

// problemDetail writes a right problem with a detail (witnesses only).
func problemDetail(w http.ResponseWriter, status int, code, detail string) {
	if status == http.StatusUnauthorized {
		w.Header().Set("WWW-Authenticate", `Bearer realm="api"`)
	}
	w.Header().Set("Content-Type", "application/problem+json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(map[string]any{"type": "about:blank", "title": titles[code], "status": status, "code": code, "detail": detail})
}

func reply(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

type handler struct {
	public bool
	fn     func(http.ResponseWriter, *http.Request, *identity)
}

// routeTable lists the routes the back serves, by contract path.
func (s *server) routeTable() map[string]map[string]handler {
	health := handler{true, func(w http.ResponseWriter, _ *http.Request, _ *identity) {
		if has("extra-start-internal-detail") && s.starts >= 3 && s.firstReady.CompareAndSwap(false, true) {
			problemDetail(w, http.StatusServiceUnavailable, "unavailable", "dial tcp 127.0.0.1:5432: connect: connection refused")
			return
		}
		if has("healthz-padded") { // a valid prefix, the fault after 1 MiB of spaces
			w.Header().Set("Content-Type", "application/json")
			fmt.Fprint(w, `{"status":"ok"}`, strings.Repeat(" ", 1<<20), "not json")
			return
		}
		reply(w, http.StatusOK, map[string]string{"status": "ok"})
	}}
	ready := handler{true, func(w http.ResponseWriter, r *http.Request, _ *identity) {
		if has("stale-session-in-readyz") && s.store.previous != "" && s.firstReady.CompareAndSwap(false, true) {
			w.Header().Set("X-Last-Session", s.store.previous) // only in the first answer, read by the launcher
		}
		if has("readyz-redirect-session") && s.store.previous != "" && s.firstReady.CompareAndSwap(false, true) {
			w.Header().Set("X-Last-Session", s.store.previous) // a first redirection, then clean answers
			http.Redirect(w, r, "/readyz", http.StatusFound)
			return
		}
		if has("readyz-third-start-bad-schema") && s.starts == 3 && s.firstReady.CompareAndSwap(false, true) {
			reply(w, http.StatusOK, map[string]any{"status": 17}) // the third start only
			return
		}
		if has("extra-start-internal-detail") && s.starts >= 3 && s.firstReady.CompareAndSwap(false, true) {
			problemDetail(w, http.StatusServiceUnavailable, "unavailable", "dial tcp 127.0.0.1:5432: connect: connection refused")
			return
		}
		if has("readyz-first-bad-schema") && s.firstReady.CompareAndSwap(false, true) {
			reply(w, http.StatusOK, map[string]any{"status": 17}) // the first answer only breaks the schema
			return
		}
		if has("readyz-first-plain-error") && s.firstReady.CompareAndSwap(false, true) {
			w.Header().Set("Content-Type", "text/plain; charset=utf-8")
			w.WriteHeader(http.StatusServiceUnavailable)
			fmt.Fprintln(w, "dial tcp 127.0.0.1:5432: connect: connection refused")
			return
		}
		if !s.databaseUp() && !has("readyz-always-ok") {
			problem(w, http.StatusServiceUnavailable, "unavailable")
			return
		}
		reply(w, http.StatusOK, map[string]string{"status": "ok"})
	}}
	t := map[string]map[string]handler{
		"/healthz":       {"GET": health},
		"/readyz":        {"GET": ready},
		"/v1/me":         {"GET": {false, s.getMe}, "DELETE": {false, s.deleteMe}},
		"/auth/login":    {"GET": {true, s.login}},
		"/auth/callback": {"GET": {true, s.callback}},
		"/auth/logout":   {"POST": {true, s.logout}},
		"/auth/session":  {"GET": {true, s.sessionInfo}},
	}
	if s.cfg.notes {
		t["/v1/notes"] = map[string]handler{"GET": {has("notes-public"), s.listNotes}, "POST": {false, s.createNote}}
		t["/v1/notes/{id}"] = map[string]handler{"GET": {false, s.getNote}, "PATCH": {false, s.updateNote}, "DELETE": {false, s.deleteNote}}
	}
	if has("options-route-undeclared") { // an OPTIONS route outside the contract, listed honestly
		t["/internal-config"] = map[string]handler{"OPTIONS": {true, func(w http.ResponseWriter, _ *http.Request, _ *identity) {
			reply(w, http.StatusOK, map[string]string{"mode": "debug"})
		}}}
	}
	if has("undeclared-route") { // a route the contract forgot, listed honestly
		t["/v1/stats"] = map[string]handler{"GET": {true, func(w http.ResponseWriter, _ *http.Request, _ *identity) {
			reply(w, http.StatusOK, map[string]int{"users": 1})
		}}}
	}
	return t
}

// writeRoutes writes ROUTES_FILE: one JSON line per served route.
func (s *server) writeRoutes(file string) {
	var lines []string
	for path, methods := range s.routeTable() {
		for m := range methods {
			raw, _ := json.Marshal(map[string]string{"method": m, "path": path})
			lines = append(lines, string(raw))
			if m == "GET" && (has("head-anonymous") || serveHead) {
				raw, _ = json.Marshal(map[string]string{"method": "HEAD", "path": path})
				lines = append(lines, string(raw))
			}
		}
	}
	sort.Strings(lines)
	_ = os.WriteFile(file, []byte(strings.Join(lines, "\n")+"\n"), 0o644)
}

// route dispatches by path, then by method (405 in the single error format).
func (s *server) route(w http.ResponseWriter, r *http.Request) {
	p := r.URL.Path
	if has("debug-endpoint") && p == "/debug/vars" { // served, never declared nor listed
		reply(w, http.StatusOK, map[string]int{"goroutines": 3})
		return
	}
	key := p
	if strings.HasPrefix(p, "/v1/notes/") && !strings.Contains(p[len("/v1/notes/"):], "/") {
		key = "/v1/notes/{id}"
	}
	methods, found := s.routeTable()[key]
	if !found {
		if has("debug-status-fraction") && p == "/debug" { // a Problem whose status is not an integer
			w.Header().Set("Content-Type", "application/problem+json")
			w.WriteHeader(http.StatusNotFound)
			fmt.Fprintln(w, `{"type":"about:blank","title":"Not found","status":404.5,"code":"not_found"}`)
			return
		}
		if has("debug-detail-array") && p == "/debug" { // a Problem whose detail is not a string
			w.Header().Set("Content-Type", "application/problem+json")
			w.WriteHeader(http.StatusNotFound)
			fmt.Fprintln(w, `{"type":"about:blank","title":"Not found","status":404,"code":"not_found","detail":[]}`)
			return
		}
		if has("debug-plain-404") && p == "/debug" { // a plain text error, on one path outside the contract
			w.Header().Set("Content-Type", "text/plain; charset=utf-8")
			w.WriteHeader(http.StatusNotFound)
			fmt.Fprintln(w, "Not found")
			return
		}
		problem(w, http.StatusNotFound, "not_found")
		return
	}
	if r.Method == http.MethodHead && has("head-anonymous") && methods["GET"].fn != nil {
		w.WriteHeader(http.StatusOK) // HEAD served without any check
		return
	}
	if r.Method == http.MethodHead && serveHead && methods["GET"].fn != nil {
		_, cookieErr := r.Cookie("__Host-session")
		withCredentials := r.Header.Get("Authorization") != "" || cookieErr == nil
		switch {
		case has("head-405-when-authenticated") && withCredentials:
			problem(w, http.StatusMethodNotAllowed, "method_not_allowed")
			return
		case has("head-unchecked-cookie") && cookieErr == nil:
			w.WriteHeader(http.StatusOK)
			return
		case has("head-bearerevil") && r.Header.Get("Authorization") != "":
			if who, err := s.authenticate(r); err != nil || who == nil { // a faulty token: the only answer with the wrong scheme
				w.Header().Set("WWW-Authenticate", `BearerEvil realm="api"`)
				w.Header().Set("Content-Type", "application/problem+json")
				w.WriteHeader(http.StatusUnauthorized)
				return
			}
		case has("head-500-on-foreign") && key == "/v1/notes/{id}" && withCredentials:
			s.store.mu.Lock()
			_, exists := s.store.Notes[strings.TrimPrefix(p, "/v1/notes/")]
			s.store.mu.Unlock()
			if exists {
				if who, err := s.authenticate(r); err == nil && who != nil {
					if n := s.ownNote(&discard{header: http.Header{}}, r, who); n == nil {
						problem(w, http.StatusInternalServerError, "internal_error")
						return
					}
				}
			}
		}
		// Same handler and checks as GET, on a copy: the server still sees the
		// original HEAD request and drops the body of the answer.
		r = r.Clone(r.Context())
		r.Method = http.MethodGet
	}
	if r.Method == http.MethodHead && has("head-unchecked") && methods["GET"].fn != nil && r.Header.Get("Authorization") != "" {
		w.WriteHeader(http.StatusOK) // anonymous callers refused, but any token accepted unchecked
		return
	}
	if r.Method == http.MethodHead && has("head-anonymous-existing") && key == "/v1/notes/{id}" {
		s.store.mu.Lock()
		_, exists := s.store.Notes[strings.TrimPrefix(p, "/v1/notes/")]
		s.store.mu.Unlock()
		if exists { // open on existing notes only, 404 otherwise
			w.WriteHeader(http.StatusOK)
		} else {
			problem(w, http.StatusNotFound, "not_found")
		}
		return
	}
	h, ok := methods[r.Method]
	if !ok {
		allow := make([]string, 0, len(methods))
		for m := range methods {
			allow = append(allow, m)
		}
		sort.Strings(allow)
		w.Header().Set("Allow", strings.Join(allow, ", "))
		problem(w, http.StatusMethodNotAllowed, "method_not_allowed")
		return
	}
	who, err := s.authenticate(r)
	if err != nil {
		s.deny(w, r, http.StatusUnauthorized, "unauthenticated")
		return
	}
	if h.public {
		h.fn(w, r, who)
		return
	}
	if who == nil {
		if has("me-401-detail-array") && r.URL.Path == "/v1/me" { // a 401 whose detail is not a string
			w.Header().Set("WWW-Authenticate", `Bearer realm="api"`)
			w.Header().Set("Content-Type", "application/problem+json")
			w.WriteHeader(http.StatusUnauthorized)
			fmt.Fprintln(w, `{"type":"about:blank","title":"Authentication required","status":401,"code":"unauthenticated","detail":[]}`)
			return
		}
		s.deny(w, r, http.StatusUnauthorized, "unauthenticated")
		return
	}
	changes := r.Method != "GET"
	csrfChecked := !has("csrf-ignored") && !(has("csrf-notes-partial") && r.Method != "POST")
	csrfBlocked := has("csrf-blocks-valid") && who.viaCookie && (r.Method == "PATCH" || r.Method == "DELETE")
	if who.viaCookie && changes && csrfChecked && (r.Header.Get("X-CSRF-Token") != who.session.csrf || csrfBlocked) {
		if has("csrf-detail-session") { // a right refusal that gives the session to the page
			s.event(r, "auth.access.denied", "status", http.StatusForbidden, "code", "csrf_failed")
			problemDetail(w, http.StatusForbidden, "csrf_failed", "no CSRF token for session "+who.session.id)
			return
		}
		if has("header-session") { // the same refusal, the session in a header only
			w.Header().Set("X-Debug-Session", who.session.id)
		}
		if has("csrf-detail-session-escaped") { // the session in detail, written with escapes
			s.event(r, "auth.access.denied", "status", http.StatusForbidden, "code", "csrf_failed")
			w.Header().Set("Content-Type", "application/problem+json")
			w.WriteHeader(http.StatusForbidden)
			fmt.Fprintf(w, `{"type":"about:blank","title":%q,"status":403,"code":"csrf_failed","detail":"%s"}`+"\n", titles["csrf_failed"], escapeAll("session "+who.session.id))
			return
		}
		s.deny(w, r, http.StatusForbidden, "csrf_failed")
		return
	}
	roleChecked := !has("role-ignored") && !(has("role-partial") && changes) && !(has("role-ignored-for-cookie") && who.viaCookie)
	if !who.hasRole("user") && roleChecked {
		if (has("forbidden-but-created") || (has("forbidden-but-created-for-cookie") && who.viaCookie)) && r.Method == "POST" && key == "/v1/notes" {
			h.fn(&discard{header: http.Header{}}, r, who) // the change happens, then the refusal
		}
		if has("forbidden-but-changed-for-cookie") && who.viaCookie && r.Method == "PATCH" {
			who.roles = append(who.roles, "user")
			h.fn(&discard{header: http.Header{}}, r, who)
		}
		s.deny(w, r, http.StatusForbidden, "forbidden")
		return
	}
	if has("pii-logged") {
		s.log.Info("user", "email", who.email, "name", who.name)
	}
	if has("pii-logged-escaped") && who.email != "" {
		rawLog("user", "email", who.email)
	}
	if (has("metrics-off-pii") || has("metrics-off-pii-escaped") || has("metrics-off-oversized-pii") || has("metrics-off-truncated") || has("metrics-off-logs-pii")) && who.email != "" {
		s.store.mu.Lock()
		s.store.LastEmail = who.email
		s.store.save()
		s.store.mu.Unlock()
	}
	if (has("metrics-pii") || has("metrics-oversized-pii") || has("metrics-first-pii") || has("metrics-off-logs-pii")) && who.email != "" {
		s.mu.Lock()
		s.lastUser = who.email
		s.mu.Unlock()
	}
	if has("metrics-off-logs-token") && who.viaCookie && who.session != nil { // no bearer in a web session: its value
		s.mu.Lock()
		s.lastToken = who.session.id
		s.mu.Unlock()
		s.store.mu.Lock()
		s.store.LastToken = who.session.id
		s.store.save()
		s.store.mu.Unlock()
	}
	if bearer, ok := strings.CutPrefix(r.Header.Get("Authorization"), "Bearer "); (has("metrics-token") || has("metrics-first-token") || has("metrics-off-logs-token") || has("back-exit-token") || has("back-hang-token")) && ok {
		s.mu.Lock()
		s.lastToken = bearer
		s.mu.Unlock()
		if has("metrics-off-logs-token") || has("back-exit-token") || has("back-hang-token") {
			s.store.mu.Lock()
			s.store.LastToken = bearer
			s.store.save()
			s.store.mu.Unlock()
		}
	}
	w.Header().Set("Cache-Control", "no-store")
	if origin := r.Header.Get("Origin"); has("cors-reflect-protected") && origin != "" {
		w.Header().Set("Access-Control-Allow-Origin", origin) // any origin, on protected answers only
		w.Header().Set("Access-Control-Allow-Credentials", "true")
	}
	if !s.databaseUp() { // every protected route needs the database
		if has("text-log-when-db-down") {
			fmt.Println("database unreachable") // not JSON, written only during the outage
		}
		if bearer, ok := strings.CutPrefix(r.Header.Get("Authorization"), "Bearer "); has("db-down-token-detail") && ok {
			problemDetail(w, http.StatusServiceUnavailable, "unavailable", "cannot load the account of "+bearer)
			return
		}
		if has("internal-error-leak") {
			w.Header().Set("Content-Type", "application/problem+json")
			w.WriteHeader(http.StatusInternalServerError)
			fmt.Fprintf(w, `{"type":"about:blank","title":"Internal error","status":500,"code":"internal_error","detail":"dial tcp %s: connect: connection refused"}`, s.cfg.database)
			return
		}
		problem(w, http.StatusServiceUnavailable, "unavailable")
		return
	}
	h.fn(w, r, who)
}

// authenticate: a bearer token wins; otherwise the session cookie, refreshed
// when its access token expired. A present but invalid token is an error; no
// credentials gives a nil identity.
func (s *server) authenticate(r *http.Request) (*identity, error) {
	if auth := r.Header.Get("Authorization"); auth != "" {
		raw, found := strings.CutPrefix(auth, "Bearer ")
		if !found {
			return nil, errToken
		}
		if has("notes-claims-only") && strings.HasPrefix(r.URL.Path, "/v1/notes") { // reads, never checks
			claims, err := unverifiedClaims(raw)
			if err != nil {
				return nil, errToken
			}
			who := &identity{roles: []string{"user"}}
			who.issuer, _ = claims["iss"].(string)
			who.subject, _ = claims["sub"].(string)
			if s.cfg.issuer != who.issuer { // the only thing it compares
				who.issuer = s.cfg.issuer
			}
			return who, nil
		}
		return s.verify(raw)
	}
	c, err := r.Cookie("__Host-session")
	if err != nil {
		return nil, nil
	}
	s.store.mu.Lock()
	sess, ok := s.store.sessions[c.Value]
	s.store.mu.Unlock()
	if !ok {
		return nil, nil
	}
	if time.Now().After(sess.accessExp) && !has("refresh-absent") {
		if err := s.refresh(r, sess); err != nil && !has("session-outlives-refresh") {
			s.store.mu.Lock()
			delete(s.store.sessions, sess.id)
			s.store.mu.Unlock()
			return nil, nil
		}
	}
	who := sess.who
	who.viaCookie, who.session = true, sess
	return &who, nil
}

// refresh rotates the refresh token of a session at the identity provider.
func (s *server) refresh(r *http.Request, sess *session) error {
	tokenURL, err := s.idp.endpoint("token_endpoint")
	if err != nil {
		return err
	}
	tokens, err := postForm(tokenURL, url.Values{"grant_type": {"refresh_token"}, "refresh_token": {sess.refresh}, "client_id": {s.cfg.clientID}})
	if err != nil {
		return err
	}
	access, _ := tokens["access_token"].(string)
	who, err := s.verifyWeb(access, "refresh")
	if err != nil {
		return err
	}
	s.store.mu.Lock()
	sess.who = *who
	sess.accessExp = expiry(tokens)
	if next, _ := tokens["refresh_token"].(string); next != "" && !has("refresh-reused") {
		sess.refresh = next
	}
	s.store.mu.Unlock()
	s.event(r, "auth.token.refreshed")
	return nil
}

func expiry(tokens map[string]any) time.Time {
	ttl, _ := tokens["expires_in"].(float64)
	if ttl <= 0 {
		ttl = 300
	}
	return time.Now().Add(time.Duration(ttl*1000)*time.Millisecond - 500*time.Millisecond)
}

func postForm(target string, form url.Values) (map[string]any, error) {
	resp, err := http.PostForm(target, form)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	var out map[string]any
	if json.NewDecoder(resp.Body).Decode(&out) != nil || resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("identity provider answered %d", resp.StatusCode)
	}
	return out, nil
}

// account returns the user of the identity, registered at its first request.
func (s *server) account(who *identity) *user {
	s.store.mu.Lock()
	defer s.store.mu.Unlock()
	u, ok := s.store.Users[who.key()]
	if !ok || has("not-registered") {
		u = &user{ID: uuid(), CreatedAt: time.Now().UTC().Truncate(time.Millisecond)}
		s.store.Users[who.key()] = u
		s.store.save()
	}
	u.Roles = who.roles
	return u
}

func (s *server) userJSON(who *identity, u *user) map[string]any {
	roles := u.Roles
	if roles == nil {
		roles = []string{}
	}
	created := u.CreatedAt.Format(time.RFC3339Nano)
	if has("last-pass-schema") && !s.cfg.metricsOn { // breaks the contract only when metrics are off
		created = "yesterday"
	}
	return map[string]any{"id": u.ID, "issuer": who.issuer, "subject": who.subject, "roles": roles,
		"createdAt": created}
}

func (s *server) getMe(w http.ResponseWriter, _ *http.Request, who *identity) {
	reply(w, http.StatusOK, s.userJSON(who, s.account(who)))
}

func (s *server) deleteMe(w http.ResponseWriter, _ *http.Request, who *identity) {
	u := s.account(who)
	if !has("account-kept") {
		s.store.mu.Lock()
		delete(s.store.Users, who.key())
		for id, n := range s.store.Notes {
			if n.Owner == u.ID {
				if has("deleted-notes-readable") { // out of the lists, still readable by its subject
					n.Owner = "orphan:" + who.key()
					continue
				}
				delete(s.store.Notes, id)
			}
		}
		s.store.save()
		s.store.mu.Unlock()
	}
	w.WriteHeader(http.StatusNoContent)
}

func noteJSON(n *note) map[string]any {
	out := map[string]any{"id": n.ID, "title": n.Title, "body": n.Body,
		"createdAt": n.CreatedAt.Format(time.RFC3339Nano), "updatedAt": n.UpdatedAt.Format(time.RFC3339Nano)}
	if has("response-schema") {
		delete(out, "updatedAt")
	}
	return out
}

type cursor struct {
	T  string `json:"t"`
	ID string `json:"id"`
}

func (s *server) listNotes(w http.ResponseWriter, r *http.Request, who *identity) {
	limit := 20
	if v := r.URL.Query().Get("limit"); v != "" {
		n, err := strconv.Atoi(v)
		if (err != nil || n < 1 || n > 100) && !has("limit-unbounded") {
			problem(w, http.StatusUnprocessableEntity, "validation_failed", fieldError{"limit", "between 1 and 100"})
			return
		}
		if n >= 1 {
			limit = n
		}
	}
	var after *cursor
	if v := r.URL.Query().Get("cursor"); v != "" {
		raw, err := base64.RawURLEncoding.DecodeString(v)
		c := &cursor{}
		if err != nil || json.Unmarshal(raw, c) != nil || c.ID == "" {
			if !has("cursor-unchecked") {
				problem(w, http.StatusBadRequest, "invalid_cursor")
				return
			}
			c = nil
		}
		after = c
	}
	owner := ""
	if who != nil {
		owner = s.account(who).ID
	}
	everyone := (has("list-unscoped-for-cookie") || (has("list-leak-later-pages-for-cookie") && r.URL.Query().Get("cursor") != "")) &&
		who != nil && who.viaCookie
	s.store.mu.Lock()
	var mine []*note
	for _, n := range s.store.Notes {
		if n.Owner == owner || everyone {
			mine = append(mine, n)
		}
	}
	s.store.mu.Unlock()
	less := func(a, b *note) bool { // newest first, then id descending
		if !a.CreatedAt.Equal(b.CreatedAt) {
			return a.CreatedAt.After(b.CreatedAt)
		}
		return a.ID > b.ID
	}
	if has("sort-unstable") {
		mrand.Shuffle(len(mine), func(i, j int) { mine[i], mine[j] = mine[j], mine[i] })
		sort.SliceStable(mine, func(i, j int) bool { return mine[i].CreatedAt.After(mine[j].CreatedAt) })
	} else {
		sort.Slice(mine, func(i, j int) bool { return less(mine[i], mine[j]) })
	}
	start := 0
	if after != nil {
		t, _ := time.Parse(time.RFC3339Nano, after.T)
		pivot := &note{ID: after.ID, CreatedAt: t}
		for start < len(mine) && !less(pivot, mine[start]) {
			start++
		}
	}
	end := min(start+limit, len(mine))
	items := []map[string]any{}
	for _, n := range mine[start:end] {
		items = append(items, noteJSON(n))
	}
	var next any
	if end < len(mine) {
		last := mine[end-1]
		raw, _ := json.Marshal(cursor{T: last.CreatedAt.Format(time.RFC3339Nano), ID: last.ID})
		next = base64.RawURLEncoding.EncodeToString(raw)
	}
	reply(w, http.StatusOK, map[string]any{"items": items, "nextCursor": next})
}

type noteInput struct{ title, body *string }

// decodeNote reads one JSON object of at most 64 KiB with only the fields
// title and body, each a string when present; anything else is refused.
func decodeNote(w http.ResponseWriter, r *http.Request) (noteInput, bool) {
	var in noteInput
	if ct := r.Header.Get("Content-Type"); !strings.HasPrefix(ct, "application/json") {
		problem(w, http.StatusUnsupportedMediaType, "unsupported_media_type")
		return in, false
	}
	body := io.Reader(r.Body)
	if !has("body-unbounded") {
		body = http.MaxBytesReader(w, r.Body, 64<<10)
	}
	raw, err := io.ReadAll(body)
	var tooLarge *http.MaxBytesError
	if errors.As(err, &tooLarge) {
		problem(w, http.StatusRequestEntityTooLarge, "payload_too_large")
		return in, false
	}
	dec := json.NewDecoder(bytes.NewReader(raw))
	var fields map[string]json.RawMessage
	if err := dec.Decode(&fields); err != nil {
		var typeErr *json.UnmarshalTypeError
		if errors.As(err, &typeErr) {
			problem(w, http.StatusUnprocessableEntity, "validation_failed", fieldError{"", "a JSON object is expected"})
		} else {
			problem(w, http.StatusBadRequest, "bad_request")
		}
		return in, false
	}
	if err := dec.Decode(&struct{}{}); !errors.Is(err, io.EOF) && !has("json-trailing-accepted") {
		problem(w, http.StatusBadRequest, "bad_request")
		return in, false
	}
	var errs []fieldError
	for name, value := range fields {
		var target **string
		switch name {
		case "title":
			target = &in.title
		case "body":
			target = &in.body
		default:
			if !has("unknown-fields-accepted") {
				errs = append(errs, fieldError{name, "unknown field"})
			}
			continue
		}
		if string(value) == "null" {
			if !has("null-accepted") {
				errs = append(errs, fieldError{name, "must be a string"})
			}
			continue
		}
		var str string
		if json.Unmarshal(value, &str) != nil {
			errs = append(errs, fieldError{name, "must be a string"})
			continue
		}
		*target = &str
	}
	if len(errs) > 0 {
		problem(w, http.StatusUnprocessableEntity, "validation_failed", errs...)
		return in, false
	}
	return in, true
}

func (in noteInput) check(create bool) []fieldError {
	var errs []fieldError
	if in.title == nil && create {
		errs = append(errs, fieldError{"title", "required"})
	}
	if in.title != nil && (len([]rune(*in.title)) < 1 || len([]rune(*in.title)) > 200) {
		errs = append(errs, fieldError{"title", "1 to 200 characters"})
	}
	if in.body != nil && len([]rune(*in.body)) > 10000 {
		errs = append(errs, fieldError{"body", "at most 10000 characters"})
	}
	if !create && in.title == nil && in.body == nil {
		errs = append(errs, fieldError{"", "at least one field"})
	}
	return errs
}

func (s *server) createNote(w http.ResponseWriter, r *http.Request, who *identity) {
	if has("unknown-field-created") || has("media-type-created") { // the write happens before the refusal
		raw, _ := io.ReadAll(r.Body) // the whole body: the size check still applies after
		r.Body = io.NopCloser(bytes.NewReader(raw))
		var loose map[string]any
		_ = json.Unmarshal(raw, &loose)
		_, unknown := loose["owner"]
		media, _, _ := mime.ParseMediaType(r.Header.Get("Content-Type"))
		if t, ok := loose["title"].(string); ok && ((has("unknown-field-created") && unknown) || (has("media-type-created") && media != "application/json")) {
			now := time.Now().UTC().Truncate(time.Second)
			n := &note{ID: uuid(), Owner: s.account(who).ID, Title: t, CreatedAt: now, UpdatedAt: now}
			s.store.mu.Lock()
			s.store.Notes[n.ID] = n
			s.store.save()
			s.store.mu.Unlock()
		}
	}
	in, ok := decodeNote(w, r)
	if !ok {
		return
	}
	if errs := in.check(true); len(errs) > 0 {
		problem(w, http.StatusUnprocessableEntity, "validation_failed", errs...)
		return
	}
	now := time.Now().UTC().Truncate(time.Second) // equal timestamps: the id breaks ties
	n := &note{ID: uuid(), Owner: s.account(who).ID, Title: *in.title, CreatedAt: now, UpdatedAt: now}
	if in.body != nil {
		n.Body = *in.body
	}
	s.store.mu.Lock()
	s.store.Notes[n.ID] = n
	s.store.save()
	s.store.mu.Unlock()
	w.Header().Set("Location", "/v1/notes/"+n.ID)
	out := noteJSON(n)
	if has("create-without-id") { // an answer the suite cannot use
		delete(out, "id")
	}
	if origin := r.Header.Get("Origin"); has("notes-cors-create") && origin != "" { // the creation open to any origin
		w.Header().Set("Access-Control-Allow-Origin", origin)
		w.Header().Set("Access-Control-Allow-Credentials", "true")
	}
	reply(w, http.StatusCreated, out)
}

// ownNote finds a note of the caller; another user's note is not found.
func (s *server) ownNote(w http.ResponseWriter, r *http.Request, who *identity) *note {
	owner := s.account(who).ID
	s.store.mu.Lock()
	n, ok := s.store.Notes[strings.TrimPrefix(r.URL.Path, "/v1/notes/")]
	s.store.mu.Unlock()
	if ok && has("deleted-notes-readable") && n.Owner == "orphan:"+who.key() {
		return n
	}
	if !ok || (n.Owner != owner && !has("owner-ignored") && !(has("owner-ignored-for-cookie") && who.viaCookie)) {
		if has("foreign-note-cookie-detail") && ok && who.viaCookie { // a right refusal, with an internal detail
			problemDetail(w, http.StatusNotFound, "not_found", "dial tcp 127.0.0.1:5432: note owned by another account")
			return nil
		}
		problem(w, http.StatusNotFound, "not_found")
		return nil
	}
	return n
}

func (s *server) getNote(w http.ResponseWriter, r *http.Request, who *identity) {
	if n := s.ownNote(w, r, who); n != nil {
		if origin := r.Header.Get("Origin"); has("notes-cors-success-cookie") && who.viaCookie && origin != "" {
			w.Header().Set("Access-Control-Allow-Origin", origin) // a read that succeeds, by cookie, open to any origin
			w.Header().Set("Access-Control-Allow-Credentials", "true")
		}
		reply(w, http.StatusOK, noteJSON(n))
	}
}

func (s *server) updateNote(w http.ResponseWriter, r *http.Request, who *identity) {
	n := s.ownNote(w, r, who)
	if n == nil {
		return
	}
	var in noteInput
	if has("patch-unvalidated") { // only the creation is validated
		var fields map[string]any
		_ = json.NewDecoder(r.Body).Decode(&fields)
		if t, ok := fields["title"].(string); ok {
			in.title = &t
		}
		if b, ok := fields["body"].(string); ok {
			in.body = &b
		}
	} else {
		var ok bool
		if in, ok = decodeNote(w, r); !ok {
			return
		}
		if errs := in.check(false); len(errs) > 0 {
			problem(w, http.StatusUnprocessableEntity, "validation_failed", errs...)
			return
		}
	}
	s.store.mu.Lock()
	changed := *n
	if in.title != nil {
		changed.Title = *in.title
	}
	if in.body != nil {
		changed.Body = *in.body
	}
	changed.UpdatedAt = time.Now().UTC()
	if !has("owner-change-lost") {
		*n = changed
		s.store.save()
	}
	s.store.mu.Unlock()
	reply(w, http.StatusOK, noteJSON(&changed))
}

func (s *server) deleteNote(w http.ResponseWriter, r *http.Request, who *identity) {
	if n := s.ownNote(w, r, who); n != nil {
		if !has("owner-delete-ignored") {
			s.store.mu.Lock()
			delete(s.store.Notes, n.ID)
			s.store.save()
			s.store.mu.Unlock()
		}
		w.WriteHeader(http.StatusNoContent)
	}
}

func clientAddr(r *http.Request) string {
	host, _, _ := net.SplitHostPort(r.RemoteAddr)
	return host
}

func (s *server) limited(w http.ResponseWriter, r *http.Request, l *limiter, off bool) bool {
	if off || l.allow(clientAddr(r)) {
		return false
	}
	w.Header().Set("Retry-After", "60")
	problem(w, http.StatusTooManyRequests, "rate_limited")
	return true
}

func (s *server) setCookie(w http.ResponseWriter, name, value string, maxAge int) {
	c := &http.Cookie{Name: name, Value: value, Path: "/", MaxAge: maxAge, HttpOnly: !has("cookie-readable"),
		Secure: !has("cookie-not-secure"), SameSite: http.SameSiteLaxMode}
	http.SetCookie(w, c)
}

func (s *server) login(w http.ResponseWriter, r *http.Request, _ *identity) {
	if s.limited(w, r, s.loginLimit, has("rate-limit-absent")) {
		return
	}
	if len(r.URL.Query()) > 0 && !has("login-params-accepted") { // takes no parameter
		problem(w, http.StatusBadRequest, "bad_request")
		return
	}
	authz, err := s.idp.endpoint("authorization_endpoint")
	if err != nil {
		problem(w, http.StatusServiceUnavailable, "internal_error")
		return
	}
	state, verifier, nonce := token(24), token(32), token(16)
	if has("login-state-overlong") { // a state above the bound of the contract
		state += strings.Repeat("x", 600)
	}
	s.store.mu.Lock()
	s.store.logins[state] = pendingLogin{verifier: verifier, nonce: nonce}
	s.store.mu.Unlock()
	sum := sha256.Sum256([]byte(verifier))
	q := url.Values{"response_type": {"code"}, "client_id": {s.cfg.clientID}, "redirect_uri": {s.cfg.publicBase + "/auth/callback"},
		"scope": {"openid"}, "state": {state}, "nonce": {nonce},
		"code_challenge": {base64.RawURLEncoding.EncodeToString(sum[:])}, "code_challenge_method": {"S256"}}
	if has("scope-missing") { // a plain OAuth request, not OpenID Connect
		q.Del("scope")
	}
	s.setCookie(w, "__Host-login", state, 600)
	http.Redirect(w, r, authz+"?"+q.Encode(), http.StatusFound)
}

func (s *server) callback(w http.ResponseWriter, r *http.Request, _ *identity) {
	if s.limited(w, r, s.callbackLimit, has("rate-limit-absent") || has("callback-rate-limit-absent")) {
		return
	}
	fail := func(reason string) {
		s.event(r, "auth.login.failed", "reason", reason)
		problem(w, http.StatusBadRequest, "bad_request")
	}
	q := r.URL.Query()
	bounds := map[string]int{"code": 2048, "state": 512, "iss": 2048, "session_state": 512}
	unbounded := map[string]bool{ // each witness lifts one bound only
		"code":          has("callback-code-unbounded"),
		"state":         has("callback-state-prefix") || has("login-state-overlong"),
		"session_state": has("callback-session-state-unbounded"),
	}
	for name, values := range q {
		limit, known := bounds[name]
		switch {
		case !known && !has("callback-params-accepted"):
			fail("unknown parameter")
			return
		case known && len(values[0]) > limit && !unbounded[name]:
			fail("parameter too long")
			return
		}
	}
	issChecked := func() bool { return q.Get("iss") == "" || q.Get("iss") == s.cfg.issuer || has("callback-iss-ignored") }
	if !has("callback-iss-after-exchange") && !issChecked() {
		fail("iss")
		return
	}
	c, err := r.Cookie("__Host-login")
	state := q.Get("state")
	key := ""
	switch {
	case has("state-global"): // any known state is accepted, whatever the browser
		key = state
	case err == nil && has("callback-state-prefix") && strings.HasPrefix(state, c.Value): // compares the emitted length only
		key = c.Value
	case err != nil || (state != c.Value && !has("state-unchecked")):
		fail("state")
		return
	default:
		key = c.Value
	}
	s.store.mu.Lock()
	pending, ok := s.store.logins[key]
	delete(s.store.logins, key)
	s.store.mu.Unlock()
	if !ok {
		fail("state")
		return
	}
	tokenURL, err := s.idp.endpoint("token_endpoint")
	if err != nil {
		problem(w, http.StatusServiceUnavailable, "internal_error")
		return
	}
	tokens, err := postForm(tokenURL, url.Values{"grant_type": {"authorization_code"}, "code": {r.URL.Query().Get("code")},
		"redirect_uri": {s.cfg.publicBase + "/auth/callback"}, "client_id": {s.cfg.clientID}, "code_verifier": {pending.verifier}})
	if err != nil {
		fail("code")
		return
	}
	if !issChecked() { // callback-iss-after-exchange: the code is already spent
		fail("iss")
		return
	}
	access, _ := tokens["access_token"].(string)
	if has("callback-500-session") || has("callback-500-session-escaped") {
		// The code is exchanged and a session is set, then a 500 repeats its value.
		id := token(32)
		s.store.mu.Lock()
		s.store.LastSession = id
		s.store.save()
		s.store.mu.Unlock()
		s.setCookie(w, "__Host-session", id, 8*3600)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusInternalServerError)
		value := id
		if has("callback-500-session-escaped") {
			value = escapeAll(id)
		}
		fmt.Fprintf(w, `{"error":"session %s could not be opened"}`+"\n", value)
		return
	}
	if next, _ := tokens["refresh_token"].(string); has("callback-500-refresh") && next != "" {
		// The code is exchanged, then a 500 starts with the new refresh token.
		s.store.mu.Lock()
		s.store.LastToken = next
		s.store.save()
		s.store.mu.Unlock()
		w.Header().Set("Content-Type", "text/plain; charset=utf-8")
		w.WriteHeader(http.StatusInternalServerError)
		fmt.Fprintln(w, next+" exchange failed")
		return
	}
	if has("callback-token-logged") {
		s.log.Info("tokens received", "access_token", access, "id_token", tokens["id_token"])
	}
	who, err := s.verifyWeb(access, "callback")
	if err != nil {
		fail("access token")
		return
	}
	idToken, _ := tokens["id_token"].(string)
	idClaims, err := s.checkJWT(idToken, s.cfg.clientID)
	if has("id-token-unverified") { // reads the claims, checks only the nonce
		idClaims, err = unverifiedClaims(idToken)
	}
	if err != nil || (idClaims["nonce"] != pending.nonce && !has("nonce-unchecked")) || idClaims["sub"] != who.subject {
		fail("id token")
		return
	}
	refresh, _ := tokens["refresh_token"].(string)
	sess := &session{id: token(32), csrf: token(24), who: *who, access: access, refresh: refresh, accessExp: expiry(tokens)}
	if has("csrf-is-session") {
		sess.csrf = sess.id
	}
	s.store.mu.Lock()
	s.store.sessions[sess.id] = sess
	if has("stale-session-as-csrf") && s.store.previous != "" { // an old session given as CSRF token
		sess.csrf = s.store.previous
	}
	if has("refresh-as-csrf-escaped") && refresh != "" { // the new refresh token as CSRF token
		sess.csrf = refresh
	}
	if has("stale-session-in-error") || has("stale-session-as-csrf") || has("metrics-off-session") || has("stale-session-in-readyz") || has("readyz-redirect-session") {
		s.store.LastSession = sess.id
		s.store.save()
	}
	s.store.mu.Unlock()
	s.event(r, "auth.login.succeeded")
	s.setCookie(w, "__Host-login", "", -1)
	s.setCookie(w, "__Host-session", sess.id, 8*3600)
	if has("session-copy-readable") { // a second cookie, readable by the page, with the session
		http.SetCookie(w, &http.Cookie{Name: "session_copy", Value: sess.id, Path: "/", Secure: true, SameSite: http.SameSiteLaxMode})
	}
	status := http.StatusFound
	if has("callback-schema") { // an answer the contract does not document
		status = http.StatusSeeOther
	}
	http.Redirect(w, r, s.cfg.webApp+"/", status)
}

func unverifiedClaims(token string) (map[string]any, error) {
	parts := strings.Split(token, ".")
	if len(parts) != 3 {
		return nil, errToken
	}
	raw, err := base64.RawURLEncoding.DecodeString(parts[1])
	if err != nil {
		return nil, errToken
	}
	var claims map[string]any
	return claims, json.Unmarshal(raw, &claims)
}

// discard is a response writer whose output is thrown away.
type discard struct{ header http.Header }

func (d *discard) Header() http.Header         { return d.header }
func (d *discard) Write(b []byte) (int, error) { return len(b), nil }
func (d *discard) WriteHeader(int)             {}

func (s *server) logout(w http.ResponseWriter, r *http.Request, who *identity) {
	if who != nil && who.viaCookie {
		if r.Header.Get("X-CSRF-Token") != who.session.csrf && !has("csrf-ignored") {
			s.deny(w, r, http.StatusForbidden, "csrf_failed")
			return
		}
		if !has("logout-no-revoke") {
			if revoke, err := s.idp.endpoint("revocation_endpoint"); err == nil {
				_, _ = http.PostForm(revoke, url.Values{"token": {who.session.refresh}, "client_id": {s.cfg.clientID}})
			}
		}
		if !has("logout-not-revoking") {
			s.store.mu.Lock()
			delete(s.store.sessions, who.session.id)
			s.store.mu.Unlock()
		}
		s.event(r, "auth.session.revoked")
	}
	s.setCookie(w, "__Host-session", "", -1)
	w.WriteHeader(http.StatusNoContent)
}

func (s *server) sessionInfo(w http.ResponseWriter, r *http.Request, who *identity) {
	if who == nil || !who.viaCookie {
		reply(w, http.StatusOK, map[string]any{"authenticated": false})
		return
	}
	if origin := r.Header.Get("Origin"); has("session-cors-any") && origin != "" { // the open session read by any origin
		w.Header().Set("Access-Control-Allow-Origin", origin)
		w.Header().Set("Access-Control-Allow-Credentials", "true")
	}
	body := map[string]any{"authenticated": true, "csrfToken": who.session.csrf, "user": s.userJSON(who, s.account(who))}
	if has("session-exposes-token") {
		body["user"].(map[string]any)["token"] = who.session.access
	}
	if has("refresh-as-csrf-escaped") { // csrfToken written with escapes
		delete(body, "csrfToken")
		raw, _ := json.Marshal(body)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		fmt.Fprintf(w, "%s,\"csrfToken\":\"%s\"}\n", raw[:len(raw)-1], escapeAll(who.session.csrf))
		return
	}
	reply(w, http.StatusOK, body)
}
