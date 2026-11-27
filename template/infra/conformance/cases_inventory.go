package main

import (
	"bufio"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"sort"
	"strings"
	"sync"
)

// caseNotesLifecycle: the owner creates, reads, changes and deletes a note;
// every change is read back (CTR-2: the routes with a path parameter work).
func caseNotesLifecycle(s *suite) error {
	u, err := s.newUser("lifecycle", nil)
	if err != nil {
		return err
	}
	note, err := s.createNote(u.token, "first title", "first body")
	if err != nil {
		return err
	}
	id := fmt.Sprint(note["id"])
	if loc := s.lastLocation; !strings.HasSuffix(loc, "/v1/notes/"+id) {
		return fmt.Errorf("POST /v1/notes: Location %q does not name the created note", loc)
	}
	read := func() (*response, map[string]any, error) {
		r, err := s.do("GET", "/v1/notes/"+id, nil, bearer(u.token))
		if err != nil {
			return nil, nil, err
		}
		body, _ := r.json()
		return r, body, nil
	}
	r, got, err := read()
	if err != nil {
		return err
	}
	if r.status != http.StatusOK || got["title"] != "first title" || got["body"] != "first body" {
		return fmt.Errorf("the owner cannot read the created note: %s", r)
	}
	for _, change := range []map[string]string{{"title": "second title"}, {"body": "second body"}} {
		p, err := s.do("PATCH", "/v1/notes/"+id, change, bearer(u.token))
		if err != nil {
			return err
		}
		if err := expectStatus(p, http.StatusOK); err != nil {
			return fmt.Errorf("the owner cannot change the note: %w", err)
		}
	}
	if r, got, err = read(); err != nil {
		return err
	}
	if got["title"] != "second title" || got["body"] != "second body" {
		return fmt.Errorf("the change of the note is not kept: %s", r)
	}
	d, err := s.do("DELETE", "/v1/notes/"+id, nil, bearer(u.token))
	if err != nil {
		return err
	}
	if err := expectStatus(d, http.StatusNoContent); err != nil {
		return fmt.Errorf("the owner cannot delete the note: %w", err)
	}
	if r, _, err = read(); err != nil {
		return err
	}
	if err := s.expectProblem(r, http.StatusNotFound, "not_found"); err != nil {
		return fmt.Errorf("the deleted note is still there: %w", err)
	}
	notes, err := s.listAll(u.token, 100)
	if err != nil {
		return err
	}
	if len(notes) != 0 {
		return fmt.Errorf("the deleted note is still listed")
	}
	return nil
}

// caseRoleEveryOperation: a valid token of the same subject but without the
// required role is refused with 403 on every protected operation of the
// contract, and changes nothing (AUT-3, rights checked per endpoint).
func caseRoleEveryOperation(s *suite) error {
	if err := roleEveryOperation(s, noRoles, "roleless"); err != nil {
		return err
	}
	return roleEveryOperation(s, &[]string{"reader"}, "reader")
}

// roleEveryOperation: same check with a token carrying the given roles, none
// of them the required role user.
func roleEveryOperation(s *suite, roles *[]string, label string) error {
	owner, err := s.newUser(label, nil)
	if err != nil {
		return err
	}
	before, err := s.me(owner.token)
	if err != nil {
		return err
	}
	noteID := randomUUID()
	if s.profile == "full" {
		note, err := s.createNote(owner.token, "kept", "")
		if err != nil {
			return err
		}
		noteID = fmt.Sprint(note["id"])
	}
	noRole, err := s.mint("valid", owner.sub, roles, owner.email, owner.name)
	if err != nil {
		return err
	}
	listIDs := func() (string, error) {
		if s.profile != "full" {
			return "", nil
		}
		notes, err := s.listAll(owner.token, 100)
		if err != nil {
			return "", err
		}
		ids := make([]string, 0, len(notes))
		for _, n := range notes {
			ids = append(ids, fmt.Sprint(n["id"]))
		}
		sort.Strings(ids)
		return strings.Join(ids, ","), nil
	}
	notesBefore, err := listIDs()
	if err != nil {
		return err
	}
	var errs []string
	for _, op := range s.contract.operations() {
		if op.isPublic() {
			continue
		}
		var body any
		if op.node["requestBody"] != nil {
			body = map[string]string{"title": "changed without the role"}
		}
		r, err := s.do(strings.ToUpper(op.method), concretePath(op.path, noteID), body, bearer(noRole))
		if err != nil {
			return err
		}
		if err := s.expectProblem(r, http.StatusForbidden, "forbidden"); err != nil {
			errs = append(errs, op.String()+": "+err.Error())
		}
		if op.method == "get" {
			if err := s.expectHead(concretePath(op.path, noteID), op.path, []int{http.StatusForbidden}, bearer(noRole)); err != nil {
				errs = append(errs, err.Error())
			}
		}
	}
	after, err := s.me(owner.token)
	if err != nil {
		return err
	}
	if after["id"] != before["id"] {
		errs = append(errs, "a request without the role deleted the account")
	}
	if notesAfter, err := listIDs(); err != nil {
		return err
	} else if notesAfter != notesBefore {
		errs = append(errs, "a request refused with 403 still created or deleted a note")
	}
	if s.profile == "full" {
		r, err := s.do("GET", "/v1/notes/"+noteID, nil, bearer(owner.token))
		if err != nil {
			return err
		}
		if got, _ := r.json(); r.status != http.StatusOK || got["title"] != "kept" {
			errs = append(errs, "a request without the role changed or deleted the note: "+r.String())
		}
	}
	if len(errs) > 0 {
		return fmt.Errorf("valid token with roles %v, without the role user: %s", *roles, strings.Join(errs, "; "))
	}
	return nil
}

// sharedKey carries, across the passes of exec, the account the same subject
// got from each issuer: the identity key is issuer + subject (AUT-4).
type sharedKey struct {
	subject string
	mu      sync.Mutex
	ids     map[string]string // issuer label → account id
	note    string            // note created through issuer a (profile full)
}

func newSharedKey() *sharedKey {
	return &sharedKey{subject: randomID("shared"), ids: map[string]string{}}
}

// caseIdentityKey: the same subject presented by issuer a, then b, then a
// again (after restarts) gets two distinct, stable and isolated accounts.
func caseIdentityKey(s *suite) error {
	k := s.cfg.shared
	if k == nil {
		return errSkip("needs exec: the same subject presented by two issuers across restarts")
	}
	label := s.cfg.issuerLabel
	token, err := s.mint("valid", k.subject, nil, "", "")
	if err != nil {
		return err
	}
	me, err := s.me(token)
	if err != nil {
		return err
	}
	id := fmt.Sprint(me["id"])
	k.mu.Lock()
	defer k.mu.Unlock()
	prevA, seenA := k.ids["a"]
	switch {
	case label == "a" && !seenA:
		k.ids["a"] = id
		if s.profile == "full" {
			note, err := s.createNote(token, "created through issuer a", "")
			if err != nil {
				return err
			}
			k.note = fmt.Sprint(note["id"])
		}
		return nil
	case label == "a":
		if id != prevA {
			return fmt.Errorf("after a restart, the subject of issuer a got account %s instead of %s (not stable, or replaced by issuer b)", id, prevA)
		}
		if k.note != "" {
			r, err := s.do("GET", "/v1/notes/"+k.note, nil, bearer(token))
			if err != nil {
				return err
			}
			if r.status != http.StatusOK {
				return fmt.Errorf("the note of the issuer a account is lost after restarts: %s", r)
			}
		}
		return nil
	default:
		if seenA && id == prevA {
			return fmt.Errorf("the same subject from issuer %s reached the account of issuer a: the key is not issuer + subject", label)
		}
		k.ids[label] = id
		if k.note != "" {
			r, err := s.do("GET", "/v1/notes/"+k.note, nil, bearer(token))
			if err != nil {
				return err
			}
			if r.status != http.StatusNotFound && r.status != http.StatusForbidden {
				return fmt.Errorf("the same subject from issuer %s reaches the note of issuer a: %s", label, r)
			}
		}
		return nil
	}
}

// Paths that frameworks and habits expose by mistake: none may answer an
// anonymous caller with content (AUT-2, black box).
var undeclaredProbes = []string{
	"/debug", "/debug/vars", "/debug/pprof/", "/admin", "/v1/admin", "/v1/users", "/swagger",
	"/swagger/index.html", "/swagger-ui/", "/docs", "/redoc", "/openapi.json", "/openapi.yaml", "/graphql",
	"/actuator", "/actuator/env", "/env", "/.env", "/config", "/metrics", "/status", "/server-status",
}

func caseUndeclaredPaths(s *suite) error {
	var open []string
	for _, p := range undeclaredProbes {
		if _, declared := s.contract.paths()[p]; declared {
			continue
		}
		r, err := s.do("GET", p, nil)
		if err != nil {
			return err
		}
		if r.status < 400 {
			open = append(open, r.String())
		}
	}
	if len(open) > 0 {
		return fmt.Errorf("paths outside the contract answer an anonymous caller: %s", strings.Join(open, "; "))
	}
	return nil
}

// servedRoute is one line of ROUTES_FILE: a route the back registered, in the
// path syntax of the contract.
type servedRoute struct {
	Method string `json:"method"`
	Path   string `json:"path"`
}

// caseServedRoutes compares the routes the back declares serving (ROUTES_FILE,
// written at start-up) with the contract: a served route outside the contract
// fails AUT-2, a contract route not served fails CTR-2.
func caseServedRoutes(s *suite) error {
	if s.cfg.routesFile == "" {
		return errSkip("CONFORMANCE_ROUTES_FILE not set: run with exec to compare the served routes")
	}
	f, err := os.Open(s.cfg.routesFile)
	if err != nil {
		return fmt.Errorf("the back did not write its routes to ROUTES_FILE: %v", err)
	}
	defer f.Close()
	served := map[string]bool{}
	sc := bufio.NewScanner(f)
	for sc.Scan() {
		line := strings.TrimSpace(sc.Text())
		if line == "" {
			continue
		}
		var r servedRoute
		if err := json.Unmarshal([]byte(line), &r); err != nil || r.Method == "" || r.Path == "" {
			return fmt.Errorf("ROUTES_FILE line is not {\"method\":…,\"path\":…}: %.80s", line)
		}
		served[strings.ToUpper(r.Method)+" "+r.Path] = true
	}
	if err := sc.Err(); err != nil {
		return fmt.Errorf("ROUTES_FILE cannot be read to its end: %v", err)
	}
	if len(served) == 0 {
		return fmt.Errorf("ROUTES_FILE lists no route")
	}
	declared := map[string]bool{}
	for _, op := range s.contract.operations() {
		declared[op.String()] = true
	}
	// Automatic methods are accepted only where the contract has the route:
	// OPTIONS (CORS preflight) on a contract path, HEAD on a contract GET.
	paths := s.contract.paths()
	var extra, missing []string
	for r := range served {
		method, path, _ := strings.Cut(r, " ")
		_, onContractPath := paths[path]
		switch {
		case declared[r]:
		case method == "OPTIONS" && onContractPath:
		case method == "HEAD" && declared["GET "+path]:
		default:
			extra = append(extra, r)
		}
	}
	for r := range declared {
		if !served[r] {
			missing = append(missing, r)
		}
	}
	sort.Strings(extra)
	sort.Strings(missing)
	if len(missing) > 0 {
		s.record("CTR-2", "contract-routes-served", "fail", "routes of the contract the back does not serve: "+strings.Join(missing, ", "))
	} else {
		s.record("CTR-2", "contract-routes-served", "pass", "")
	}
	if len(extra) > 0 {
		return fmt.Errorf("routes served but absent from the contract (undeclared, never checked): %s", strings.Join(extra, ", "))
	}
	return nil
}

// servedMethods lists, from ROUTES_FILE when given, the paths served with the
// method; without the file it is empty.
func (s *suite) servedMethods(method string) map[string]bool {
	out := map[string]bool{}
	if s.cfg.routesFile == "" {
		return out
	}
	f, err := os.Open(s.cfg.routesFile)
	if err != nil {
		return out
	}
	defer f.Close()
	sc := bufio.NewScanner(f)
	for sc.Scan() {
		var r servedRoute
		if json.Unmarshal([]byte(sc.Text()), &r) == nil && strings.EqualFold(r.Method, method) {
			out[r.Path] = true
		}
	}
	return out
}
