package metrics

import (
	"net/http/httptest"
	"strings"
	"testing"
)

func TestRegistry(t *testing.T) {
	r := New()
	r.Observe("GET", "/v1/notes", 200)
	r.Observe("GET", "/v1/notes", 200)
	r.Observe("BREW", "unmatched", 404)
	rec := httptest.NewRecorder()
	r.Handler().ServeHTTP(rec, httptest.NewRequest("GET", "/metrics", nil))
	body := rec.Body.String()
	for _, want := range []string{"# TYPE http_requests_total counter", `http_requests_total{method="GET",route="/v1/notes",status="200"} 2`,
		`http_requests_total{method="OTHER",route="unmatched",status="404"} 1`} {
		if !strings.Contains(body, want) {
			t.Errorf("missing %s in %s", want, body)
		}
	}
	rec = httptest.NewRecorder()
	r.Handler().ServeHTTP(rec, httptest.NewRequest("GET", "/other", nil))
	if rec.Code != 404 {
		t.Fatalf("only /metrics is served: %d", rec.Code)
	}
}
