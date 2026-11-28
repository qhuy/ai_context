package problem

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"api/internal/platform/apperr"
)

func TestWriteEveryCode(t *testing.T) {
	codes := map[string]int{BadRequest: 400, InvalidCursor: 400, Unauthenticated: 401, Forbidden: 403, CSRFFailed: 403,
		NotFound: 404, MethodNotAllowed: 405, PayloadTooLarge: 413, UnsupportedMediaType: 415, ValidationFailed: 422,
		RateLimited: 429, InternalError: 500, Unavailable: 503, "made_up": 500}
	for code, status := range codes {
		rec := httptest.NewRecorder()
		Write(rec, code)
		var body map[string]any
		if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
			t.Fatal(err)
		}
		want := code
		if code == "made_up" {
			want = InternalError
		}
		if rec.Code != status || body["status"] != float64(status) || body["code"] != want || body["type"] != "about:blank" || body["title"] == "" ||
			rec.Header().Get("Content-Type") != "application/problem+json" {
			t.Errorf("%s: %d %v", code, rec.Code, body)
		}
		if (status == 401) != (rec.Header().Get("WWW-Authenticate") == `Bearer realm="api"`) {
			t.Errorf("%s: WWW-Authenticate %q", code, rec.Header().Get("WWW-Authenticate"))
		}
	}
}

func TestRespondMapsErrorsInOnePlace(t *testing.T) {
	var logs bytes.Buffer
	log := slog.New(slog.NewJSONHandler(&logs, nil))
	cases := []struct {
		err    error
		status int
		code   string
	}{
		{apperr.Invalid(apperr.FieldError{Field: "title", Message: "required"}), 422, ValidationFailed},
		{apperr.Malformed(InvalidCursor), 400, InvalidCursor},
		{fmt.Errorf("wrapped: %w", apperr.ErrNotFound), 404, NotFound},
		{fmt.Errorf("%w: dial tcp 127.0.0.1:5432", apperr.ErrUnavailable), 503, Unavailable},
		{errors.New("pq: relation \"secret_table\" does not exist"), 500, InternalError},
	}
	for _, c := range cases {
		rec := httptest.NewRecorder()
		Respond(rec, httptest.NewRequest(http.MethodGet, "/", nil), log, c.err)
		if rec.Code != c.status || !strings.Contains(rec.Body.String(), `"code":"`+c.code+`"`) {
			t.Errorf("%v: %d %s", c.err, rec.Code, rec.Body)
		}
		if strings.Contains(rec.Body.String(), "secret_table") || strings.Contains(rec.Body.String(), "dial tcp") {
			t.Errorf("internal detail in the answer: %s", rec.Body)
		}
	}
	if !strings.Contains(rec422(t), `"errors":[{"field":"title","message":"required"}]`) {
		t.Error("validation errors must list the fields")
	}
	if !strings.Contains(logs.String(), "secret_table") {
		t.Error("the unexpected error must be logged once, on the server side")
	}
}

func rec422(t *testing.T) string {
	t.Helper()
	rec := httptest.NewRecorder()
	Respond(rec, httptest.NewRequest(http.MethodGet, "/", nil), slog.New(slog.DiscardHandler), apperr.Invalid(apperr.FieldError{Field: "title", Message: "required"}))
	return rec.Body.String()
}
