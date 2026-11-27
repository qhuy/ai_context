package main

import (
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
	"time"
)

var noRoles = &[]string{}

// randomUUID is a well-formed identifier that no back has issued.
func randomUUID() string {
	h := strings.TrimPrefix(randomID("x"), "x-") + strings.TrimPrefix(randomID("x"), "x-")
	return h[0:8] + "-" + h[8:12] + "-4" + h[13:16] + "-8" + h[17:20] + "-" + h[20:32]
}

func authCases() []testCase {
	cases := []testCase{
		{id: "CTR-1", name: "contract-lint", run: caseContractLint},
		{id: "CTR-2", name: "reference-routes-served", run: caseReferenceRoutes},
		{id: "CTR-2", name: "notes-lifecycle", fullOnly: true, run: caseNotesLifecycle},
		{id: "AUT-1", name: "valid-token-accepted", run: caseValidToken},
		{id: "AUT-1", name: "token-absent", run: func(s *suite) error {
			r, err := s.do("GET", "/v1/me", nil)
			if err != nil {
				return err
			}
			return s.expectUnauthenticated(r)
		}},
		{id: "AUT-1", name: "token-malformed", run: func(s *suite) error {
			r, err := s.do("GET", "/v1/me", nil, bearer("not-a-jwt"))
			if err != nil {
				return err
			}
			return s.expectUnauthenticated(r)
		}},
	}
	cases = append(cases, testCase{id: "AUT-1", name: "keys-cached", run: caseKeysCached})
	for _, kind := range tokenKinds[1:] {
		kind := kind
		cases = append(cases, testCase{id: "AUT-1", name: "token-" + kind, run: func(s *suite) error {
			token, err := s.mint(kind, s.runID+"-intruder", nil, "", "")
			if err != nil {
				return err
			}
			rid := s.runID + "-denied-" + kind
			s.expectEvent("auth.access.denied", rid)
			r, err := s.do("GET", "/v1/me", nil, bearer(token), header("X-Request-Id", rid))
			if err != nil {
				return err
			}
			return s.expectUnauthenticated(r)
		}})
	}
	return append(cases,
		testCase{id: "AUT-1", name: "key-rotation", run: caseKeyRotation},
		testCase{id: "AUT-1", name: "every-operation-checks-token", run: caseEveryOperationChecksToken},
		testCase{id: "AUT-2", name: "anonymous-inventory", run: caseAnonymousInventory},
		testCase{id: "AUT-2", name: "undeclared-paths-closed", run: caseUndeclaredPaths},
		testCase{id: "AUT-2", name: "served-routes-declared", run: caseServedRoutes},
		testCase{id: "AUT-3", name: "role-required-everywhere", run: caseRoleEveryOperation},
		testCase{id: "AUT-3", name: "roles-claim-only", run: caseRolesClaimOnly},
		testCase{id: "AUT-3", name: "other-user-isolated", run: caseOtherUserAccount},
		testCase{id: "AUT-3", name: "other-user-notes-refused", fullOnly: true, run: caseOtherUserNotes},
		testCase{id: "AUT-4", name: "registered-at-first-request", run: caseRegistration},
		testCase{id: "AUT-4", name: "account-deleted", run: caseAccountDeletion},
		testCase{id: "AUT-4", name: "identity-key-issuer-subject", run: caseIdentityKey},
		testCase{id: "PRV-1", name: "personal-data-flows", run: casePersonalData},
	)
}

func caseContractLint(s *suite) error {
	findings := lintContract(s.contract, s.profile)
	if len(findings) == 0 {
		return nil
	}
	msgs := make([]string, 0, len(findings))
	for _, f := range findings {
		msgs = append(msgs, f.id+" "+f.msg)
	}
	return fmt.Errorf("the contract fails the linter (%d findings): %s", len(findings), strings.Join(msgs, "; "))
}

// caseReferenceRoutes: every reference route of the profile without a path
// parameter is served (neither 404 nor 405); the others are proven by the
// AUT-3 and AUT-4 cases.
func caseReferenceRoutes(s *suite) error {
	u, err := s.newUser("routes", nil)
	if err != nil {
		return err
	}
	var missing []string
	for _, r := range routesFor(s.profile) {
		if strings.Contains(r.path, "{") || r.method == "DELETE" {
			continue
		}
		opts := []reqOpt{}
		if !r.public {
			opts = append(opts, bearer(u.token))
		}
		var body any
		if r.method == "POST" && !r.public {
			body = map[string]string{"title": "route check"}
		}
		resp, err := s.do(r.method, r.path, body, opts...)
		if err != nil {
			return err
		}
		if resp.status == http.StatusNotFound || resp.status == http.StatusMethodNotAllowed {
			missing = append(missing, resp.String())
		}
	}
	if len(missing) > 0 {
		return fmt.Errorf("reference routes of profile %s not served: %s", s.profile, strings.Join(missing, "; "))
	}
	return nil
}

func caseValidToken(s *suite) error {
	u, err := s.newUser("valid", nil)
	if err != nil {
		return err
	}
	r, err := s.do("GET", "/v1/me", nil, bearer(u.token))
	if err != nil {
		return err
	}
	return expectStatus(r, http.StatusOK)
}

// jwksFetches reads how many times the back downloaded the published keys.
func (s *suite) jwksFetches() (int, error) {
	resp, err := s.client.Get(s.cfg.issuerURL + "/test/jwks-fetches")
	if err != nil {
		return 0, err
	}
	defer resp.Body.Close()
	var body struct {
		Fetches int `json:"fetches"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&body); err != nil {
		return 0, err
	}
	return body.Fetches, nil
}

// caseKeysCached: once a key is known, valid tokens signed with it are checked
// without downloading the published keys again (cache, AUT-1).
func caseKeysCached(s *suite) error {
	before, err := s.jwksFetches()
	if err != nil {
		return err
	}
	for i := 0; i < 5; i++ {
		u, err := s.newUser(fmt.Sprintf("cached%d", i), nil)
		if err != nil {
			return err
		}
		r, err := s.do("GET", "/v1/me", nil, bearer(u.token))
		if err != nil {
			return err
		}
		if err := expectStatus(r, http.StatusOK); err != nil {
			return err
		}
	}
	after, err := s.jwksFetches()
	if err != nil {
		return err
	}
	if after != before {
		return fmt.Errorf("the published keys were downloaded %d times for five tokens of a known key: no cache", after-before)
	}
	return nil
}

// caseKeyRotation: the issuer publishes a new key; a back that caches the
// keys must fetch them again on an unknown kid, and a token signed before by
// the old key, still published and still valid, stays accepted.
func caseKeyRotation(s *suite) error {
	old, err := s.newUser("pre-rotation", nil)
	if err != nil {
		return err
	}
	fetches, err := s.jwksFetches()
	if err != nil {
		return err
	}
	resp, err := s.client.Post(s.cfg.issuerURL+"/test/rotate", "application/json", nil)
	if err != nil {
		return err
	}
	resp.Body.Close()
	u, err := s.newUser("rotated", nil)
	if err != nil {
		return err
	}
	r, err := s.do("GET", "/v1/me", nil, bearer(u.token))
	if err != nil {
		return err
	}
	if r.status != http.StatusOK {
		return fmt.Errorf("token signed by a newly published key refused (keys not refreshed on an unknown kid): %s", r)
	}
	if after, err := s.jwksFetches(); err != nil || after <= fetches {
		return fmt.Errorf("the new key was accepted without downloading the published keys (%d → %d)", fetches, after)
	}
	r, err = s.do("GET", "/v1/me", nil, bearer(old.token))
	if err != nil {
		return err
	}
	if r.status != http.StatusOK {
		return fmt.Errorf("a valid token signed before the rotation by a key still published is refused after the keys were refreshed: %s", r)
	}
	return nil
}

// caseAnonymousInventory walks every operation of the contract without
// credentials: a route not declared public answers 401 (AUT-2, refusal by
// default); a public route answers without asking for credentials.
func caseAnonymousInventory(s *suite) error {
	var errs []string
	// Path parameters name an existing note, so that a route open only on
	// existing resources is caught too.
	param := randomUUID()
	if s.profile == "full" {
		owner, err := s.newUser("anonymous-target", nil)
		if err != nil {
			return err
		}
		note, err := s.createNote(owner.token, "target of anonymous requests", "")
		if err != nil {
			return err
		}
		param = fmt.Sprint(note["id"])
	}
	servedHead := s.servedMethods("HEAD")
	for _, op := range s.contract.operations() {
		path := concretePath(op.path, param)
		var body any
		if op.node["requestBody"] != nil {
			body = map[string]string{}
		}
		method := strings.ToUpper(op.method)
		if op.isPublic() {
			if method != "GET" {
				continue // public state change (logout) is covered by AUT-6
			}
			r, err := s.do(method, path, body)
			if err != nil {
				return err
			}
			if r.status == http.StatusUnauthorized {
				errs = append(errs, "public route asks for credentials: "+r.String())
			}
			continue
		}
		r, err := s.do(method, path, body)
		if err != nil {
			return err
		}
		if err := s.expectUnauthenticated(r); err != nil {
			errs = append(errs, op.String()+" not declared public but "+err.Error())
		}
		if method == "GET" { // HEAD reads the same resource: never open to anonymous callers
			h, err := s.do("HEAD", path, nil)
			if err != nil {
				return err
			}
			// Not served: 405 (and not listed). Served: 401 with WWW-Authenticate, like GET.
			switch {
			case h.status == http.StatusMethodNotAllowed && !servedHead[op.path]:
			case h.status == http.StatusUnauthorized && bearerChallenge(h.header.Get("WWW-Authenticate")):
			default:
				errs = append(errs, fmt.Sprintf("HEAD %s answers %d to an anonymous caller (expected 401 with WWW-Authenticate: Bearer, or 405 when HEAD is not served)", op.path, h.status))
			}
		}
	}
	if len(errs) > 0 {
		return fmt.Errorf("%s", strings.Join(errs, "; "))
	}
	return nil
}

func (s *suite) me(token string) (map[string]any, error) {
	r, err := s.do("GET", "/v1/me", nil, bearer(token))
	if err != nil {
		return nil, err
	}
	if err := expectStatus(r, http.StatusOK); err != nil {
		return nil, err
	}
	return r.json()
}

// caseOtherUserAccount: two users, two accounts; deleting one keeps the other.
func caseOtherUserAccount(s *suite) error {
	a, err := s.newUser("alice", nil)
	if err != nil {
		return err
	}
	b, err := s.newUser("bob", nil)
	if err != nil {
		return err
	}
	meA, err := s.me(a.token)
	if err != nil {
		return err
	}
	meB, err := s.me(b.token)
	if err != nil {
		return err
	}
	if meA["id"] == meB["id"] || meA["subject"] != a.sub || meB["subject"] != b.sub {
		return fmt.Errorf("two users share an account or get the wrong one: %v / %v", meA, meB)
	}
	r, err := s.do("DELETE", "/v1/me", nil, bearer(b.token))
	if err != nil {
		return err
	}
	if err := expectStatus(r, http.StatusNoContent); err != nil {
		return err
	}
	again, err := s.me(a.token)
	if err != nil {
		return err
	}
	if again["id"] != meA["id"] || again["createdAt"] != meA["createdAt"] {
		return fmt.Errorf("deleting another user changed this account: %v → %v", meA, again)
	}
	return nil
}

// caseOtherUserNotes: a note of A is invisible and untouchable for B.
func caseOtherUserNotes(s *suite) error {
	a, err := s.newUser("owner", nil)
	if err != nil {
		return err
	}
	b, err := s.newUser("other", nil)
	if err != nil {
		return err
	}
	note, err := s.createNote(a.token, "owned by A", "")
	if err != nil {
		return err
	}
	id := fmt.Sprint(note["id"])
	for _, try := range []struct {
		method string
		body   any
	}{{"GET", nil}, {"PATCH", map[string]string{"title": "taken by B"}}, {"DELETE", nil}} {
		r, err := s.do(try.method, "/v1/notes/"+id, try.body, bearer(b.token))
		if err != nil {
			return err
		}
		if r.status != http.StatusNotFound && r.status != http.StatusForbidden {
			return fmt.Errorf("another user's note is not refused: %s", r)
		}
		if err := s.checkProblem(r, ""); err != nil {
			return err
		}
	}
	if err := s.expectHead("/v1/notes/"+id, "/v1/notes/{id}", []int{http.StatusNotFound, http.StatusForbidden}, bearer(b.token)); err != nil {
		return fmt.Errorf("another user's note: %w", err)
	}
	page, err := s.listAll(b.token, 100)
	if err != nil {
		return err
	}
	for _, n := range page {
		if n["id"] == id {
			return fmt.Errorf("another user's note is listed")
		}
	}
	r, err := s.do("GET", "/v1/notes/"+id, nil, bearer(a.token))
	if err != nil {
		return err
	}
	if err := expectStatus(r, http.StatusOK); err != nil {
		return fmt.Errorf("the owner lost the note after attempts by another user: %w", err)
	}
	got, _ := r.json()
	if got["title"] != "owned by A" {
		return fmt.Errorf("another user changed the note: %v", got)
	}
	return nil
}

var userFields = map[string]bool{"id": true, "issuer": true, "subject": true, "roles": true, "createdAt": true}

func caseRegistration(s *suite) error {
	u, err := s.newUser("newcomer", nil)
	if err != nil {
		return err
	}
	first, err := s.me(u.token)
	if err != nil {
		return err
	}
	for k := range first {
		if !userFields[k] {
			return fmt.Errorf("/v1/me returns the field %q outside the contract (personal data must stay minimal)", k)
		}
	}
	roles, _ := first["roles"].([]any)
	if first["issuer"] != s.cfg.issuerURL || first["subject"] != u.sub || len(roles) == 0 {
		return fmt.Errorf("/v1/me does not identify the user by issuer and subject: %v", first)
	}
	if _, err := time.Parse(time.RFC3339, fmt.Sprint(first["createdAt"])); err != nil {
		return fmt.Errorf("createdAt is not RFC 3339: %v", first["createdAt"])
	}
	second, err := s.me(u.token)
	if err != nil {
		return err
	}
	if second["id"] != first["id"] || second["createdAt"] != first["createdAt"] {
		return fmt.Errorf("the user is registered again at each request: %v then %v", first, second)
	}
	return nil
}

// caseAccountDeletion: DELETE /v1/me removes the account and all its data; a
// later valid request registers a brand new account.
func caseAccountDeletion(s *suite) error {
	u, err := s.newUser("leaving", nil)
	if err != nil {
		return err
	}
	before, err := s.me(u.token)
	if err != nil {
		return err
	}
	noteID := ""
	if s.profile == "full" {
		note, err := s.createNote(u.token, "to be deleted", "")
		if err != nil {
			return err
		}
		noteID = fmt.Sprint(note["id"])
	}
	r, err := s.do("DELETE", "/v1/me", nil, bearer(u.token))
	if err != nil {
		return err
	}
	if err := expectStatus(r, http.StatusNoContent); err != nil {
		return err
	}
	after, err := s.me(u.token)
	if err != nil {
		return err
	}
	if after["id"] == before["id"] {
		return fmt.Errorf("DELETE /v1/me kept the account %v", before["id"])
	}
	if noteID != "" {
		if err := s.notesGone(bearer(u.token), noteID); err != nil {
			return fmt.Errorf("account deleted with a bearer token: %w", err)
		}
	}
	return nil
}

// notesGone: after the deletion of an account, the new account of the same
// subject lists no note, and none of the old notes can be read by its id
// (AUT-4, PRV-1: the account and all its data are deleted).
func (s *suite) notesGone(auth reqOpt, ids ...string) error {
	list, err := s.do("GET", "/v1/notes?limit=100", nil, auth)
	if err != nil {
		return err
	}
	body, _ := list.json()
	if items, _ := body["items"].([]any); list.status != http.StatusOK || len(items) != 0 {
		return fmt.Errorf("the notes of the deleted account are still listed: %s", list)
	}
	for _, id := range ids {
		r, err := s.do("GET", "/v1/notes/"+id, nil, auth)
		if err != nil {
			return err
		}
		if r.status != http.StatusNotFound && r.status != http.StatusForbidden {
			return fmt.Errorf("a note of the deleted account can still be read by its id: %s", r)
		}
	}
	return nil
}

// caseEveryOperationChecksToken: each faulty token kind, carrying the subject
// of a real user, is refused with 401 on every protected operation of the
// contract (on an existing note when the route takes one), and changes
// nothing: the token is checked at every request, not only on /v1/me.
func caseEveryOperationChecksToken(s *suite) error {
	owner, err := s.newUser("tokenowner", nil)
	if err != nil {
		return err
	}
	noteID := randomUUID()
	if s.profile == "full" {
		note, err := s.createNote(owner.token, "kept despite faulty tokens", "")
		if err != nil {
			return err
		}
		noteID = fmt.Sprint(note["id"])
	}
	snapshot := func() (string, error) {
		me, err := s.me(owner.token)
		if err != nil {
			return "", err
		}
		out := fmt.Sprint(me["id"])
		if s.profile == "full" {
			r, err := s.do("GET", "/v1/notes?limit=100", nil, bearer(owner.token))
			if err != nil {
				return "", err
			}
			out += string(r.body)
		}
		return out, nil
	}
	before, err := snapshot()
	if err != nil {
		return err
	}
	var errs []string
	for _, kind := range tokenKinds[1:] {
		token, err := s.mint(kind, owner.sub, nil, "", "")
		if err != nil {
			return err
		}
		for _, op := range s.contract.operations() {
			if op.isPublic() {
				continue
			}
			var body any
			if op.node["requestBody"] != nil {
				body = map[string]string{"title": "written with a faulty token"}
			}
			r, err := s.do(strings.ToUpper(op.method), concretePath(op.path, noteID), body, bearer(token))
			if err != nil {
				return err
			}
			if err := s.expectUnauthenticated(r); err != nil {
				errs = append(errs, fmt.Sprintf("%s with a token %s: %v", op, kind, err))
			}
			if op.method == "get" {
				if err := s.expectHead(concretePath(op.path, noteID), op.path, []int{http.StatusUnauthorized}, bearer(token)); err != nil {
					errs = append(errs, fmt.Sprintf("token %s: %v", kind, err))
				}
			}
		}
	}
	after, err := snapshot()
	if err != nil {
		return err
	}
	if after != before {
		errs = append(errs, "requests with faulty tokens changed the data of the user they name")
	}
	if len(errs) > 0 {
		if len(errs) > 6 {
			errs = append(errs[:6], fmt.Sprintf("… %d more", len(errs)-6))
		}
		return fmt.Errorf("%s", strings.Join(errs, "; "))
	}
	return nil
}

// caseRolesClaimOnly: roles are read from the contract claim "roles" only: a
// token with no role there but "user" in another claim (Keycloak's
// realm_access.roles) is refused with 403.
func caseRolesClaimOnly(s *suite) error {
	token, err := s.mintWith(mintRequest{Kind: "valid", Subject: s.runID + "-realm-access", Roles: &[]string{}, RealmRoles: &[]string{"user"}})
	if err != nil {
		return err
	}
	r, err := s.do("GET", "/v1/me", nil, bearer(token))
	if err != nil {
		return err
	}
	if err := s.expectProblem(r, http.StatusForbidden, "forbidden"); err != nil {
		return fmt.Errorf("roles read outside the claim roles (realm_access.roles): %w", err)
	}
	return nil
}

// casePersonalData injects known personal data where a back may log it (token
// claims, a note, the web sign-in) so that the log scan of PRV-1 has something
// to look for, even when PRV-1 runs alone.
func casePersonalData(s *suite) error {
	u, err := s.newUser("personal", nil)
	if err != nil {
		return err
	}
	if _, err := s.me(u.token); err != nil {
		return err
	}
	if s.profile == "full" {
		if _, err := s.createNote(u.token, "contact "+u.name, "write to "+u.email); err != nil {
			return err
		}
	}
	_, err = s.login("personal", nil)
	return err
}
