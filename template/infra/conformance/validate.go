package main

import (
	"bytes"
	"fmt"
	"io"
	"net/http"
	"sort"
	"strings"
	"sync"

	"github.com/pb33f/libopenapi"
	validator "github.com/pb33f/libopenapi-validator"
	vconfig "github.com/pb33f/libopenapi-validator/config"
)

// responseCheck validates every response of the back against the contract:
// documented status, media type and body schema of the operation (CTR-1).
// Requests outside the contract (unknown routes, methods) are not checked
// here: the inventory cases cover them.
type responseCheck struct {
	v          validator.Validator
	mu         sync.Mutex
	violations map[string]bool
	checked    int // answers of the cases
	probes     int // answers read while the back started: never a substitute for the cases
}

func newResponseCheck(c *contract) (*responseCheck, error) {
	doc, err := libopenapi.NewDocument(c.raw)
	if err != nil {
		return nil, err
	}
	v, errs := validator.NewValidator(doc, vconfig.WithFormatAssertions())
	if len(errs) > 0 {
		return nil, fmt.Errorf("contract cannot be used to validate responses: %v", errs[0])
	}
	return &responseCheck{v: v, violations: map[string]bool{}}, nil
}

// checkProbe validates an answer read while the back started; it does not
// count as an exchange of the cases (--only=CTR-1 still makes its own).
func (rc *responseCheck) checkProbe(c *contract, method, path string, r *response) {
	rc.validate(c, method, path, r, true)
}

// check validates one exchange; path is the request path with its query.
func (rc *responseCheck) check(c *contract, method, path string, r *response) {
	rc.validate(c, method, path, r, false)
}

func (rc *responseCheck) validate(c *contract, method, path string, r *response, probe bool) {
	route, ok := c.match(method, path)
	if !ok {
		return
	}
	req, err := http.NewRequest(method, "http://localhost:8000"+path, nil)
	if err != nil {
		return
	}
	resp := &http.Response{StatusCode: r.status, Header: r.header, Request: req,
		Body: io.NopCloser(bytes.NewReader(r.body)), ContentLength: int64(len(r.body))}
	valid, errs := rc.v.ValidateHttpResponse(req, resp)
	rc.mu.Lock()
	defer rc.mu.Unlock()
	if probe {
		rc.probes++
	} else {
		rc.checked++
	}
	if valid {
		return
	}
	for _, e := range errs {
		msg := e.Message
		if e.Reason != "" {
			msg += ": " + e.Reason
		}
		for _, f := range e.SchemaValidationErrors {
			msg += fmt.Sprintf(" [%s %s]", f.FieldPath, f.Reason)
		}
		rc.violations[fmt.Sprintf("%s %s → %d: %s", method, route, r.status, msg)] = true
	}
}

// violation records a fault found before validation (an answer that cannot
// be read to its end).
func (rc *responseCheck) violation(msg string) {
	rc.mu.Lock()
	defer rc.mu.Unlock()
	rc.checked++
	rc.violations[msg] = true
}

// violationsAs validates an answer as if it were one of the given operation
// (its default error answer for an error status) and returns the faults found,
// without recording them.
func (rc *responseCheck) violationsAs(c *contract, method, path string, r *response) []string {
	req, err := http.NewRequest(method, "http://localhost:8000"+path, nil)
	if err != nil {
		return []string{err.Error()}
	}
	resp := &http.Response{StatusCode: r.status, Header: r.header, Request: req,
		Body: io.NopCloser(bytes.NewReader(r.body)), ContentLength: int64(len(r.body))}
	valid, errs := rc.v.ValidateHttpResponse(req, resp)
	if valid {
		return nil
	}
	var out []string
	for _, e := range errs {
		msg := e.Message
		for _, f := range e.SchemaValidationErrors {
			msg += fmt.Sprintf(" [%s %s]", f.FieldPath, f.Reason)
		}
		out = append(out, msg)
	}
	return out
}

func (rc *responseCheck) result() (int, []string) {
	rc.mu.Lock()
	defer rc.mu.Unlock()
	out := make([]string, 0, len(rc.violations))
	for v := range rc.violations {
		out = append(out, v)
	}
	sort.Strings(out)
	return rc.checked, out
}

// match finds the contract operation of a concrete request path.
func (c *contract) match(method, path string) (string, bool) {
	if i := strings.IndexAny(path, "?#"); i >= 0 {
		path = path[:i]
	}
	got := strings.Split(strings.Trim(path, "/"), "/")
	for _, op := range c.operations() {
		if !strings.EqualFold(op.method, method) {
			continue
		}
		want := strings.Split(strings.Trim(op.path, "/"), "/")
		if len(want) != len(got) {
			continue
		}
		same := true
		for i := range want {
			if !(strings.HasPrefix(want[i], "{") && strings.HasSuffix(want[i], "}")) && want[i] != got[i] {
				same = false
				break
			}
		}
		if same {
			return op.path, true
		}
	}
	return "", false
}

// caseResponsesMatchContract reports, at the end of the run, every response
// that did not match the schema of its operation.
func caseResponsesMatchContract(s *suite) error {
	if s.responses == nil {
		return fmt.Errorf("responses not validated: %v", s.responsesErr)
	}
	checked, violations := s.responses.result()
	if checked == 0 { // no other case ran (--only): make the exchanges to validate
		if err := contractSample(s); err != nil {
			return fmt.Errorf("exchanges to validate: %w", err)
		}
		checked, violations = s.responses.result()
	}
	if checked == 0 && len(violations) == 0 {
		return fmt.Errorf("no response of a contract operation was validated")
	}
	if len(violations) > 0 {
		if len(violations) > 12 {
			violations = append(violations[:12], fmt.Sprintf("… %d more", len(violations)-12))
		}
		return fmt.Errorf("%d responses do not match the contract: %s", len(violations), strings.Join(violations, "; "))
	}
	return nil
}

// contractSample calls one operation of each family of the contract, so that
// their answers are validated even when CTR-1 runs alone.
func contractSample(s *suite) error {
	for _, p := range []string{"/healthz", "/readyz", "/auth/session"} {
		if _, err := s.do("GET", p, nil); err != nil {
			return err
		}
	}
	u, err := s.newUser("sample", nil)
	if err != nil {
		return err
	}
	if _, err := s.do("GET", "/v1/me", nil, bearer(u.token)); err != nil {
		return err
	}
	if _, err := s.do("GET", "/v1/me", nil); err != nil {
		return err
	}
	if s.profile == "full" {
		note, err := s.createNote(u.token, "sample", "validated against the contract")
		if err != nil {
			return err
		}
		id := fmt.Sprint(note["id"])
		for _, p := range []string{"/v1/notes/" + id, "/v1/notes?limit=5"} {
			if _, err := s.do("GET", p, nil, bearer(u.token)); err != nil {
				return err
			}
		}
		if _, err := s.do("PATCH", "/v1/notes/"+id, map[string]string{"title": "sample 2"}, bearer(u.token)); err != nil {
			return err
		}
	}
	return nil
}
