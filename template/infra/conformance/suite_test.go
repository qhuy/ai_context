package main

import (
	"bytes"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
	"time"
)

// A failure detail that may carry a token issued during the case is never
// written when the issuer cannot be read to mask it (unreachable, or an
// answer that cannot be decoded); when it can, the token is masked.
func TestRecordWithholdsWhenIssuerUnreadable(t *testing.T) {
	c, err := loadContract(filepath.Join("..", "..", "apps", "api", "openapi.yaml"))
	if err != nil {
		t.Fatal(err)
	}
	const token = "refresh-token-issued-during-the-case"
	closed := httptest.NewServer(nil)
	closed.Close()
	garbled := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) { w.Write([]byte("{not json")) }))
	defer garbled.Close()
	working := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.Write([]byte(`{"issued":["` + token + `"]}`))
	}))
	defer working.Close()
	for _, tc := range []struct {
		name, issuer string
		withheld     bool
	}{{"unreachable", closed.URL, true}, {"undecodable", garbled.URL, true}, {"readable", working.URL, false}} {
		var out bytes.Buffer
		s := newSuite(config{baseURL: "http://127.0.0.1:1", issuerURL: tc.issuer, timeout: time.Second}, c, &out)
		s.record("AUT-6", "login", "fail", "/auth/callback: expected [302 303]: GET /auth/callback → 500 "+token+" exchange failed")
		got := out.String()
		if strings.Contains(got, token) {
			t.Fatalf("%s issuer: the token is in the report: %s", tc.name, got)
		}
		if tc.withheld != strings.Contains(got, "detail withheld") {
			t.Fatalf("%s issuer: withheld=%v expected, report: %s", tc.name, tc.withheld, got)
		}
		if !tc.withheld && !strings.Contains(got, "<redacted>") {
			t.Fatalf("readable issuer: the token is not masked: %s", got)
		}
		if strings.Contains(s.results[0].Detail, token) {
			t.Fatalf("%s issuer: the token is in the kept results (JSON report)", tc.name)
		}
	}
}

// When the issuer cannot give the values it gave out (here a 503 with a valid
// JSON body), the searches for tokens never pass: the log check fails, and
// the answers stay pending until the issuer can be read again, then a leak
// in them is still found.
func TestUnreadableIssuerFailsConfidentialityChecks(t *testing.T) {
	c, err := loadContract(filepath.Join("..", "..", "apps", "api", "openapi.yaml"))
	if err != nil {
		t.Fatal(err)
	}
	const token = "secret-token-0123456789"
	var up atomic.Bool
	issuer := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		if !up.Load() {
			w.WriteHeader(http.StatusServiceUnavailable)
			w.Write([]byte(`{"error":"unavailable"}`))
			return
		}
		w.Write([]byte(`{"issued":["` + token + `"]}`))
	}))
	defer issuer.Close()

	logFile := filepath.Join(t.TempDir(), "back.log")
	if err := os.WriteFile(logFile, []byte(`{"msg":"request","authorization":"Bearer `+token+`"}`+"\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	var out bytes.Buffer
	s := newSuite(config{baseURL: "http://127.0.0.1:1", issuerURL: issuer.URL, logFile: logFile, timeout: time.Second}, c, &out)
	s.scanLogs("a case")
	s.finishLogChecks()
	if !strings.Contains(out.String(), "FAIL AUT-7 log-without-token: the values the issuer gave out could not be read") {
		t.Fatalf("log check passed while the issuer was unreadable:\n%s", out.String())
	}

	var out2 bytes.Buffer
	s2 := newSuite(config{baseURL: "http://127.0.0.1:1", issuerURL: issuer.URL, timeout: time.Second}, c, &out2)
	s2.answers = append(s2.answers, &response{method: "GET", path: "/v1/me", status: 500, header: http.Header{}, body: []byte("failed for " + token)})
	s2.scanAnswers("a case")
	if len(s2.answers) != 1 {
		t.Fatalf("answers dropped while the issuer was unreadable: %d pending", len(s2.answers))
	}
	up.Store(true)
	s2.scanAnswers("a later case")
	if len(s2.answerLeaks) == 0 {
		t.Fatal("the leak in the pending answer was not found once the issuer was readable again")
	}
	if s2.finishAnswerCheck("answers-without-secret") {
		t.Fatalf("answer check passed:\n%s", out2.String())
	}
}
