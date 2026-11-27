package main

import (
	"fmt"
	"net/http"
	"sort"
	"strings"
	"time"
)

func apiCases() []testCase {
	return []testCase{
		{id: "OBS-1", name: "health", run: caseHealth},
		{id: "OBS-1", name: "request-id", run: caseRequestID},
		{id: "SEC-4", name: "security-headers", run: caseSecurityHeaders},
		{id: "SEC-4", name: "cors-allow-list", run: caseCORS},
		{id: "CTR-3", name: "error-format", run: caseErrorFormat},
		{id: "CTR-3", name: "cursor-invalid", fullOnly: true, run: caseCursorInvalid},
		{id: "CTR-3", name: "limit-bounded", fullOnly: true, run: caseLimitBounded},
		{id: "CTR-3", name: "stable-order", fullOnly: true, run: caseStableOrder},
		{id: "SEC-1", name: "unknown-field-refused", fullOnly: true, run: caseUnknownField},
		{id: "SEC-1", name: "invalid-input-refused", fullOnly: true, run: caseInvalidInput},
		{id: "SEC-1", name: "invalid-change-refused", fullOnly: true, run: caseUpdateInput},
		{id: "SEC-1", name: "body-size-bounded", fullOnly: true, run: caseBodyTooLarge},
		{id: "SEC-1", name: "media-type-checked", fullOnly: true, run: caseMediaType},
		{id: "SEC-3", name: "no-internal-detail", run: caseNoInternalDetail},
	}
}

func (s *suite) createNote(token, title, body string) (map[string]any, error) {
	r, err := s.do("POST", "/v1/notes", map[string]string{"title": title, "body": body}, bearer(token))
	if err != nil {
		return nil, err
	}
	if err := expectStatus(r, http.StatusCreated); err != nil {
		return nil, err
	}
	s.lastLocation = r.header.Get("Location")
	created, err := r.json()
	if err != nil {
		return nil, err
	}
	if _, err := stringField(created, "id", r); err != nil {
		return nil, fmt.Errorf("POST /v1/notes: %w", err)
	}
	return created, nil
}

// listAll walks every page of /v1/notes with a bearer token.
func (s *suite) listAll(token string, limit int) ([]map[string]any, error) {
	return s.listPages(limit, bearer(token))
}

// listPages walks every page of /v1/notes with the given credentials and
// returns the notes in order.
func (s *suite) listPages(limit int, auth ...reqOpt) ([]map[string]any, error) {
	var all []map[string]any
	cursor := ""
	for page := 0; page < 100; page++ {
		path := fmt.Sprintf("/v1/notes?limit=%d", limit)
		if cursor != "" {
			path += "&cursor=" + queryEscape(cursor)
		}
		r, err := s.do("GET", path, nil, auth...)
		if err != nil {
			return nil, err
		}
		if err := expectStatus(r, http.StatusOK); err != nil {
			return nil, err
		}
		body, err := r.json()
		if err != nil {
			return nil, err
		}
		items, ok := body["items"].([]any)
		if !ok {
			return nil, fmt.Errorf("page without items: %s", r)
		}
		if _, ok := body["nextCursor"]; !ok {
			return nil, fmt.Errorf("page without nextCursor (null on the last page): %s", r)
		}
		if len(items) > limit {
			return nil, fmt.Errorf("page of %d items for limit=%d", len(items), limit)
		}
		for _, it := range items {
			m, _ := it.(map[string]any)
			all = append(all, m)
		}
		next, _ := body["nextCursor"].(string)
		if next == "" {
			return all, nil
		}
		cursor = next
	}
	return nil, fmt.Errorf("pagination does not end after 100 pages")
}

func caseHealth(s *suite) error {
	for _, path := range []string{"/healthz", "/readyz"} {
		r, err := s.do("GET", path, nil)
		if err != nil {
			return err
		}
		if err := expectStatus(r, http.StatusOK); err != nil {
			return err
		}
		body, err := r.json()
		if err != nil {
			return err
		}
		if body["status"] != "ok" {
			return fmt.Errorf("%s: status is not ok", r)
		}
	}
	return nil
}

// caseRequestID: a safe caller id is echoed, an unsafe one replaced, a missing
// one generated; the id reaches the structured log of the back.
func caseRequestID(s *suite) error {
	sent := s.runID + "-rid"
	r, err := s.do("GET", "/healthz", nil, header("X-Request-Id", sent))
	if err != nil {
		return err
	}
	if got := r.header.Get("X-Request-Id"); got != sent {
		return fmt.Errorf("X-Request-Id %q sent, %q received", sent, got)
	}
	r, err = s.do("GET", "/healthz", nil)
	if err != nil {
		return err
	}
	if r.header.Get("X-Request-Id") == "" {
		return fmt.Errorf("no X-Request-Id generated: %s", r)
	}
	long := strings.Repeat("x", 300)
	r, err = s.do("GET", "/healthz", nil, header("X-Request-Id", long))
	if err != nil {
		return err
	}
	if got := r.header.Get("X-Request-Id"); got == long || got == "" || len(got) > 128 {
		return fmt.Errorf("an unsafe X-Request-Id of 300 characters is not replaced (got %d characters)", len(got))
	}
	u, err := s.newUser("traced", nil)
	if err != nil {
		return err
	}
	traced := s.runID + "-traced"
	if r, err = s.do("GET", "/v1/me", nil, bearer(u.token), header("X-Request-Id", traced)); err != nil {
		return err
	}
	if err := expectStatus(r, http.StatusOK); err != nil {
		return err
	}
	var events []map[string]any
	for i := 0; i < 20; i++ { // the back may flush its log asynchronously
		if events, err = s.logLines(); err != nil {
			return err
		}
		if logHasValue(events, traced) {
			return nil
		}
		time.Sleep(100 * time.Millisecond)
	}
	return fmt.Errorf("no structured log event carries the request id %s (%d events read)", traced, len(events))
}

func caseSecurityHeaders(s *suite) error {
	u, err := s.newUser("headers", nil)
	if err != nil {
		return err
	}
	pub, err := s.do("GET", "/healthz", nil)
	if err != nil {
		return err
	}
	priv, err := s.do("GET", "/v1/me", nil, bearer(u.token))
	if err != nil {
		return err
	}
	denied, err := s.do("GET", "/v1/me", nil)
	if err != nil {
		return err
	}
	for _, r := range []*response{pub, priv, denied} {
		h := r.header
		switch {
		case !strings.EqualFold(h.Get("X-Content-Type-Options"), "nosniff"):
			return fmt.Errorf("X-Content-Type-Options: nosniff missing: %s", r)
		case h.Get("Referrer-Policy") == "":
			return fmt.Errorf("Referrer-Policy missing: %s", r)
		case !strings.Contains(h.Get("Content-Security-Policy"), "frame-ancestors 'none'") && !strings.EqualFold(h.Get("X-Frame-Options"), "DENY"):
			return fmt.Errorf("framing not denied (CSP frame-ancestors 'none' or X-Frame-Options: DENY): %s", r)
		case !strings.Contains(h.Get("Strict-Transport-Security"), "max-age="):
			return fmt.Errorf("Strict-Transport-Security missing: %s", r)
		}
	}
	if !strings.Contains(strings.ToLower(priv.header.Get("Cache-Control")), "no-store") {
		return fmt.Errorf("an authenticated response may be cached (Cache-Control: no-store missing): %s", priv)
	}
	return nil
}

// listedExactly: methods are case-sensitive (Fetch): "patch" does not allow PATCH.
func listedExactly(value, want string) bool {
	for _, v := range strings.Split(value, ",") {
		if strings.TrimSpace(v) == want {
			return true
		}
	}
	return false
}

// caseCORS: for the allowed origin, every preflight the front needs (reads and
// changes with Authorization, Content-Type and X-CSRF-Token) is granted with
// credentials, and a real response carries the same grant; any other origin
// gets no CORS header; never a wildcard.
func caseCORS(s *suite) error {
	needed := []string{"authorization", "content-type", "x-csrf-token"}
	preflightAt := func(path, origin, method string) (*response, error) {
		return s.do("OPTIONS", path, nil, header("Origin", origin),
			header("Access-Control-Request-Method", method), header("Access-Control-Request-Headers", strings.Join(needed, ", ")))
	}
	preflight := func(origin, method string) (*response, error) { return preflightAt("/v1/me", origin, method) }
	listed := func(value, want string) bool {
		for _, v := range strings.Split(value, ",") {
			if strings.EqualFold(strings.TrimSpace(v), want) {
				return true
			}
		}
		return false
	}
	// One preflight per operation of the contract, on its own route: the method
	// (unless CORS-safelisted) and the headers the front sends must be granted.
	for _, op := range s.contract.operations() {
		method, path := strings.ToUpper(op.method), concretePath(op.path, randomUUID())
		r, err := preflightAt(path, s.cfg.origin, method)
		if err != nil {
			return err
		}
		h := r.header
		switch {
		case r.status < 200 || r.status > 299 || h.Get("Access-Control-Allow-Origin") != s.cfg.origin: // a preflight succeeds only with 2xx (Fetch)
			return fmt.Errorf("preflight %s %s from the allowed origin %s refused: %s %v", method, path, s.cfg.origin, r, h)
		case h.Get("Access-Control-Allow-Credentials") != "true": // exactly true (Fetch): True is refused by the browser
			return fmt.Errorf("preflight %s %s without Access-Control-Allow-Credentials: true (web session)", method, path)
		case method != "GET" && method != "HEAD" && method != "POST" && !listedExactly(h.Get("Access-Control-Allow-Methods"), method):
			return fmt.Errorf("preflight %s %s: method not in Access-Control-Allow-Methods %q", method, path, h.Get("Access-Control-Allow-Methods"))
		}
		for _, want := range needed {
			if !listed(h.Get("Access-Control-Allow-Headers"), want) {
				return fmt.Errorf("preflight %s %s: header %s not in Access-Control-Allow-Headers %q", method, path, want, h.Get("Access-Control-Allow-Headers"))
			}
		}
	}
	u, err := s.newUser("cors", nil)
	if err != nil {
		return err
	}
	real, err := s.do("GET", "/v1/me", nil, bearer(u.token), header("Origin", s.cfg.origin))
	if err != nil {
		return err
	}
	if real.status != http.StatusOK || real.header.Get("Access-Control-Allow-Origin") != s.cfg.origin ||
		real.header.Get("Access-Control-Allow-Credentials") != "true" || !listed(strings.Join(real.header.Values("Vary"), ","), "Origin") {
		return fmt.Errorf("a real response to the allowed origin lacks its CORS grant (origin, credentials, Vary: Origin): %s %v", real, real.header)
	}
	evil := "https://evil.example"
	ws, err := s.login("cors", nil)
	if err != nil {
		return err
	}
	for _, try := range []func() (*response, error){
		func() (*response, error) { return preflight(evil, "DELETE") },
		func() (*response, error) { return s.do("GET", "/healthz", nil, header("Origin", evil)) },
		func() (*response, error) { return s.do("GET", "/v1/me", nil, bearer(u.token), header("Origin", evil)) },
		func() (*response, error) {
			return s.do("GET", "/v1/me", nil, cookies([]*http.Cookie{ws.session}), header("Origin", evil))
		},
	} {
		r, err := try()
		if err != nil {
			return err
		}
		if acao := r.header.Get("Access-Control-Allow-Origin"); acao != "" {
			return fmt.Errorf("origin %s not on the allow list received Access-Control-Allow-Origin %q", evil, acao)
		}
	}
	// The other origin gets no grant on any operation of the contract, preflight
	// and real answer, with a valid identity. The real requests change nothing:
	// an empty body is refused, an unknown note is not found, and the account
	// deletion uses an account of its own.
	for _, op := range s.contract.operations() {
		method, path := strings.ToUpper(op.method), concretePath(op.path, randomUUID())
		pre, err := preflightAt(path, evil, method)
		if err != nil {
			return err
		}
		if acao := pre.header.Get("Access-Control-Allow-Origin"); acao != "" {
			return fmt.Errorf("preflight %s %s from origin %s not on the allow list received Access-Control-Allow-Origin %q", method, path, evil, acao)
		}
		token := u.token
		if method == "DELETE" && op.path == "/v1/me" {
			own, err := s.newUser("cors-delete", nil)
			if err != nil {
				return err
			}
			token = own.token
		}
		var body any
		if method == "POST" || method == "PATCH" {
			body = map[string]any{}
		}
		r, err := s.do(method, path, body, bearer(token), header("Origin", evil))
		if err != nil {
			return err
		}
		if acao := r.header.Get("Access-Control-Allow-Origin"); acao != "" {
			return fmt.Errorf("%s %s from origin %s not on the allow list received Access-Control-Allow-Origin %q", method, path, evil, acao)
		}
	}
	return s.corsRefusedOnSuccess(u.token, ws, evil)
}

// corsRefusedOnSuccess: the other origin gets no grant on answers that
// succeed either, by token and by session cookie: the shared routes in every
// profile, and in profile full the notes that exist and their creation. An
// answer must succeed, or be a refusal (403) of that origin: anything else
// proves nothing.
func (s *suite) corsRefusedOnSuccess(token string, ws *webSession, evil string) error {
	jar := cookies([]*http.Cookie{ws.session})
	csrf := header("X-CSRF-Token", ws.csrf)
	type try struct {
		method, path string
		body         any
		opts         []reqOpt
	}
	tries := []try{
		{"GET", "/v1/me", nil, []reqOpt{bearer(token)}},
		{"GET", "/v1/me", nil, []reqOpt{jar}},
		{"GET", "/auth/session", nil, []reqOpt{jar}},
	}
	if s.profile == "full" {
		note, err := s.createNote(token, "cors", "cors")
		if err != nil {
			return err
		}
		id, _ := note["id"].(string)
		created, err := s.do("POST", "/v1/notes", map[string]string{"title": "cors", "body": "cors"}, jar, csrf)
		if err != nil {
			return err
		}
		own, _ := created.json()
		cid, _ := own["id"].(string)
		if id == "" || cid == "" {
			return fmt.Errorf("notes for the CORS check could not be created: %s", created)
		}
		tries = append(tries,
			try{"POST", "/v1/notes", map[string]string{"title": "cors-new", "body": "cors"}, []reqOpt{bearer(token)}},
			try{"POST", "/v1/notes", map[string]string{"title": "cors-new", "body": "cors"}, []reqOpt{jar, csrf}},
			try{"GET", "/v1/notes", nil, []reqOpt{bearer(token)}},
			try{"GET", "/v1/notes/" + id, nil, []reqOpt{bearer(token)}},
			try{"GET", "/v1/notes", nil, []reqOpt{jar}},
			try{"GET", "/v1/notes/" + cid, nil, []reqOpt{jar}},
			try{"PATCH", "/v1/notes/" + id, map[string]string{"title": "cors-2"}, []reqOpt{bearer(token)}},
			try{"PATCH", "/v1/notes/" + cid, map[string]string{"title": "cors-2"}, []reqOpt{jar, csrf}},
			try{"DELETE", "/v1/notes/" + id, nil, []reqOpt{bearer(token)}},
			try{"DELETE", "/v1/notes/" + cid, nil, []reqOpt{jar, csrf}},
		)
	}
	for _, t := range tries {
		r, err := s.do(t.method, t.path, t.body, append(t.opts, header("Origin", evil))...)
		if err != nil {
			return err
		}
		if r.status >= 300 && r.status != http.StatusForbidden {
			return fmt.Errorf("%s %s neither succeeded nor refused the origin, the CORS check proves nothing: %s", t.method, t.path, r)
		}
		if acao := r.header.Get("Access-Control-Allow-Origin"); acao != "" {
			return fmt.Errorf("%s %s (%d) from origin %s not on the allow list received Access-Control-Allow-Origin %q", t.method, t.path, r.status, evil, acao)
		}
	}
	return nil
}

// caseErrorFormat provokes 401, 404 and 405 and checks the single format.
func caseErrorFormat(s *suite) error {
	u, err := s.newUser("errors", nil)
	if err != nil {
		return err
	}
	r, err := s.do("GET", "/v1/does-not-exist-"+s.runID, nil, bearer(u.token))
	if err != nil {
		return err
	}
	if err := s.expectProblem(r, http.StatusNotFound, "not_found"); err != nil {
		return err
	}
	r, err = s.do("PUT", "/v1/me", map[string]string{}, bearer(u.token))
	if err != nil {
		return err
	}
	if err := s.expectProblem(r, http.StatusMethodNotAllowed, "method_not_allowed"); err != nil {
		return err
	}
	if s.profile == "full" {
		r, err = s.do("GET", "/v1/notes/"+randomUUID(), nil, bearer(u.token))
		if err != nil {
			return err
		}
		if err := s.expectProblem(r, http.StatusNotFound, "not_found"); err != nil {
			return err
		}
	}
	r, err = s.do("GET", "/v1/me", nil)
	if err != nil {
		return err
	}
	return s.expectUnauthenticated(r)
}

func caseCursorInvalid(s *suite) error {
	u, err := s.newUser("cursor", nil)
	if err != nil {
		return err
	}
	for _, c := range []string{"not-a-cursor!", "AAAA", strings.Repeat("Z", 400)} {
		r, err := s.do("GET", "/v1/notes?cursor="+queryEscape(c), nil, bearer(u.token))
		if err != nil {
			return err
		}
		if err := s.expectProblem(r, http.StatusBadRequest, "invalid_cursor"); err != nil {
			return err
		}
	}
	return nil
}

func caseLimitBounded(s *suite) error {
	u, err := s.newUser("limit", nil)
	if err != nil {
		return err
	}
	for _, l := range []string{"0", "101", "-1"} {
		r, err := s.do("GET", "/v1/notes?limit="+l, nil, bearer(u.token))
		if err != nil {
			return err
		}
		if err := s.expectProblem(r, http.StatusUnprocessableEntity, "validation_failed"); err != nil {
			return fmt.Errorf("limit=%s: %w", l, err)
		}
	}
	return nil
}

// caseStableOrder: notes created in a burst (equal timestamps likely), read by
// pages of two, twice: same complete sequence, sorted by createdAt then id,
// both descending, without duplicate.
func caseStableOrder(s *suite) error {
	u, err := s.newUser("order", nil)
	if err != nil {
		return err
	}
	for i := 0; i < 7; i++ {
		if _, err := s.createNote(u.token, fmt.Sprintf("note %d", i), ""); err != nil {
			return err
		}
	}
	first, err := s.listAll(u.token, 2)
	if err != nil {
		return err
	}
	second, err := s.listAll(u.token, 2)
	if err != nil {
		return err
	}
	ids := func(list []map[string]any) []string {
		out := make([]string, 0, len(list))
		for _, n := range list {
			out = append(out, fmt.Sprint(n["id"]))
		}
		return out
	}
	a, b := ids(first), ids(second)
	if len(a) != 7 || strings.Join(a, ",") != strings.Join(b, ",") {
		return fmt.Errorf("two walks through the pages differ or miss notes: %v / %v", a, b)
	}
	seen := map[string]bool{}
	for _, id := range a {
		if seen[id] {
			return fmt.Errorf("note %s appears twice across pages", id)
		}
		seen[id] = true
	}
	sorted := sort.SliceIsSorted(first, func(i, j int) bool {
		ti, _ := time.Parse(time.RFC3339Nano, fmt.Sprint(first[i]["createdAt"]))
		tj, _ := time.Parse(time.RFC3339Nano, fmt.Sprint(first[j]["createdAt"]))
		if !ti.Equal(tj) {
			return ti.After(tj)
		}
		return fmt.Sprint(first[i]["id"]) > fmt.Sprint(first[j]["id"])
	})
	if !sorted {
		return fmt.Errorf("pages are not sorted by createdAt then id, descending: %v", a)
	}
	return nil
}

func caseUnknownField(s *suite) error {
	u, err := s.newUser("strict", nil)
	if err != nil {
		return err
	}
	r, err := s.do("POST", "/v1/notes", map[string]string{"title": "x", "owner": "someone-else"}, bearer(u.token))
	if err != nil {
		return err
	}
	if err := s.expectProblem(r, http.StatusUnprocessableEntity, "validation_failed"); err != nil {
		return fmt.Errorf("unknown field: %w", err)
	}
	p, _ := r.json()
	if errs, _ := p["errors"].([]any); len(errs) == 0 {
		return fmt.Errorf("validation error without the list of fields: %s", r)
	}
	return s.nothingCreated(u.token, "a note with an unknown field")
}

// nothingCreated: a refused creation wrote nothing (SEC-1: the input is
// checked at the boundary, before any write).
func (s *suite) nothingCreated(token, what string) error {
	notes, err := s.listAll(token, 100)
	if err != nil {
		return err
	}
	if len(notes) != 0 {
		return fmt.Errorf("the refused creation of %s still created %d note(s)", what, len(notes))
	}
	return nil
}

func caseInvalidInput(s *suite) error {
	u, err := s.newUser("invalid", nil)
	if err != nil {
		return err
	}
	for _, body := range []any{
		map[string]any{"title": 123},
		map[string]any{"title": ""},
		map[string]any{"title": strings.Repeat("t", 201)},
		map[string]any{"body": "no title"},
		map[string]any{"title": nil},
		map[string]any{"title": "x", "body": nil},
		map[string]any{"title": "x", "body": strings.Repeat("b", 10001)},
	} {
		r, err := s.do("POST", "/v1/notes", body, bearer(u.token))
		if err != nil {
			return err
		}
		if err := s.expectProblem(r, http.StatusUnprocessableEntity, "validation_failed"); err != nil {
			return fmt.Errorf("invalid input %v: %w", body, err)
		}
	}
	for _, raw := range []string{`{"title": "x"`, `{"title": "x"} {"title": "y"}`, `{"title": "x"}garbage`} {
		r, err := s.do("POST", "/v1/notes", []byte(raw), bearer(u.token))
		if err != nil {
			return err
		}
		if err := s.expectProblem(r, http.StatusBadRequest, "bad_request"); err != nil {
			return fmt.Errorf("malformed body %q: %w", raw, err)
		}
	}
	notes, err := s.listAll(u.token, 100)
	if err != nil {
		return err
	}
	if len(notes) != 0 {
		return fmt.Errorf("a refused input created %d notes", len(notes))
	}
	return nil
}

// caseUpdateInput: the same strict validation on PATCH, and a refused change
// leaves the note as it was.
func caseUpdateInput(s *suite) error {
	u, err := s.newUser("update", nil)
	if err != nil {
		return err
	}
	note, err := s.createNote(u.token, "unchanged", "body")
	if err != nil {
		return err
	}
	path := "/v1/notes/" + fmt.Sprint(note["id"])
	for _, body := range []any{
		map[string]any{}, map[string]any{"title": nil}, map[string]any{"body": nil}, map[string]any{"title": ""},
		map[string]any{"title": strings.Repeat("t", 201)}, map[string]any{"body": 5}, map[string]any{"owner": "someone-else"},
	} {
		r, err := s.do("PATCH", path, body, bearer(u.token))
		if err != nil {
			return err
		}
		if err := s.expectProblem(r, http.StatusUnprocessableEntity, "validation_failed"); err != nil {
			return fmt.Errorf("invalid change %v: %w", body, err)
		}
	}
	r, err := s.do("PATCH", path, []byte(`{"title": "x"} {}`), bearer(u.token))
	if err != nil {
		return err
	}
	if err := s.expectProblem(r, http.StatusBadRequest, "bad_request"); err != nil {
		return fmt.Errorf("change followed by a second JSON value: %w", err)
	}
	if r, err = s.do("PATCH", path, map[string]string{"body": strings.Repeat("b", 10001)}, bearer(u.token)); err != nil {
		return err
	}
	if err := s.expectProblem(r, http.StatusUnprocessableEntity, "validation_failed"); err != nil {
		return fmt.Errorf("change with a body of 10001 characters: %w", err)
	}
	big := []byte(`{"body": "` + strings.Repeat("b", 70*1024) + `"}`)
	if r, err = s.do("PATCH", path, big, bearer(u.token)); err != nil {
		return err
	}
	if err := s.expectProblem(r, http.StatusRequestEntityTooLarge, "payload_too_large"); err != nil {
		return fmt.Errorf("change larger than 64 KiB: %w", err)
	}
	if r, err = s.do("PATCH", path, []byte(`title=x`), bearer(u.token), header("Content-Type", "text/plain")); err != nil {
		return err
	}
	if err := s.expectProblem(r, http.StatusUnsupportedMediaType, "unsupported_media_type"); err != nil {
		return fmt.Errorf("change that is not JSON: %w", err)
	}
	got, err := s.do("GET", path, nil, bearer(u.token))
	if err != nil {
		return err
	}
	if body, _ := got.json(); body["title"] != "unchanged" || body["body"] != "body" {
		return fmt.Errorf("a refused change modified the note: %s", got)
	}
	return nil
}

func caseBodyTooLarge(s *suite) error {
	u, err := s.newUser("large", nil)
	if err != nil {
		return err
	}
	big := []byte(`{"title": "x", "body": "` + strings.Repeat("b", 70*1024) + `"}`)
	r, err := s.do("POST", "/v1/notes", big, bearer(u.token))
	if err != nil {
		return err
	}
	if err := s.expectProblem(r, http.StatusRequestEntityTooLarge, "payload_too_large"); err != nil {
		return err
	}
	return s.nothingCreated(u.token, "a body larger than 64 KiB")
}

func caseMediaType(s *suite) error {
	u, err := s.newUser("media", nil)
	if err != nil {
		return err
	}
	// A valid JSON note, announced as text: only the media type is wrong.
	r, err := s.do("POST", "/v1/notes", []byte(`{"title": "x"}`), bearer(u.token), header("Content-Type", "text/plain"))
	if err != nil {
		return err
	}
	if err := s.expectProblem(r, http.StatusUnsupportedMediaType, "unsupported_media_type"); err != nil {
		return err
	}
	return s.nothingCreated(u.token, "a body that is not announced as JSON")
}

// caseNoInternalDetail provokes errors where back-ends tend to leak details.
func caseNoInternalDetail(s *suite) error {
	u, err := s.newUser("leak", nil)
	if err != nil {
		return err
	}
	tries := []func() (*response, error){
		func() (*response, error) { return s.do("GET", "/v1/me", nil, bearer("eyJhbGciOi.broken.token")) },
		func() (*response, error) { return s.do("DELETE", "/healthz", nil) },
	}
	if s.profile == "full" {
		tries = append(tries,
			func() (*response, error) {
				return s.do("POST", "/v1/notes", []byte(`{"title": ["not", "a", "string"`), bearer(u.token))
			},
			func() (*response, error) { return s.do("GET", "/v1/notes/not-a-uuid", nil, bearer(u.token)) },
		)
	}
	for _, try := range tries {
		r, err := try()
		if err != nil {
			return err
		}
		if r.status < 400 {
			return fmt.Errorf("expected an error: %s", r)
		}
		if err := s.checkProblem(r, ""); err != nil {
			return err
		}
	}
	return nil
}
