package main

import (
	"encoding/json"
	"io"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

// A ROUTES_FILE that cannot be read to its end (a line longer than the reader
// accepts, then a route outside the contract) fails instead of being compared
// on its first lines only.
func TestServedRoutesReadToTheEnd(t *testing.T) {
	c, err := loadContract(filepath.Join("..", "..", "apps", "api", "openapi.yaml"))
	if err != nil {
		t.Fatal(err)
	}
	var lines []string
	for _, op := range c.operations() {
		raw, _ := json.Marshal(servedRoute{Method: strings.ToUpper(op.method), Path: op.path})
		lines = append(lines, string(raw))
	}
	write := func(extra ...string) string {
		f := filepath.Join(t.TempDir(), "routes.jsonl")
		if err := os.WriteFile(f, []byte(strings.Join(append(append([]string{}, lines...), extra...), "\n")+"\n"), 0o644); err != nil {
			t.Fatal(err)
		}
		return f
	}
	suiteFor := func(file string) *suite {
		return newSuite(config{routesFile: file, timeout: time.Second}, c, io.Discard)
	}
	if err := caseServedRoutes(suiteFor(write())); err != nil {
		t.Fatalf("the routes of the contract alone must pass: %v", err)
	}
	if err := caseServedRoutes(suiteFor(write(`{"method":"GET","path":"/v1/stats"}`))); err == nil {
		t.Fatal("a served route outside the contract must fail")
	}
	long := `{"method":"GET","path":"/` + strings.Repeat("x", 70*1024) + `"}`
	err = caseServedRoutes(suiteFor(write(long, `{"method":"GET","path":"/v1/stats"}`)))
	if err == nil || !strings.Contains(err.Error(), "cannot be read to its end") {
		t.Fatalf("an unreadable ROUTES_FILE must fail explicitly, got %v", err)
	}
	if err := caseServedRoutes(suiteFor(write(`{"method":"OPTIONS","path":"/v1/me"}`, `{"method":"HEAD","path":"/v1/me"}`))); err != nil {
		t.Fatalf("OPTIONS on a contract path and HEAD on a contract GET are accepted: %v", err)
	}
	if err := caseServedRoutes(suiteFor(write(`{"method":"HEAD","path":"/auth/logout"}`))); err == nil {
		t.Fatal("HEAD on a path without GET in the contract must fail")
	}
}
