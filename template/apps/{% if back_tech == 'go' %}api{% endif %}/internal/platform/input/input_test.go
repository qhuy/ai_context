package input

import (
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"api/internal/platform/apperr"
)

func TestLengthAndUUID(t *testing.T) {
	s := strings.Repeat("é", 3)
	if Length("f", &s, 1, 3) != nil || Length("f", nil, 1, 3) != nil {
		t.Fatal("characters, not bytes, are counted; absent is valid")
	}
	if e := Length("f", &s, 0, 2); len(e) != 1 || e[0].Message != "at most 2 characters" {
		t.Fatalf("%v", e)
	}
	empty := ""
	if e := Length("f", &empty, 1, 2); len(e) != 1 || e[0].Message != "1 to 2 characters" {
		t.Fatalf("%v", e)
	}
	if !IsUUID("0B8F9E3A-1c2d-4e5f-8a9b-0c1d2e3f4a5b") || IsUUID("0b8f9e3a-1c2d-4e5f-8a9b-0c1d2e3f4a5") || IsUUID("0b8f9e3a_1c2d-4e5f-8a9b-0c1d2e3f4a5b") || IsUUID("zb8f9e3a-1c2d-4e5f-8a9b-0c1d2e3f4a5b") {
		t.Fatal("IsUUID")
	}
}

func TestDecodeRefusesInvalidUTF8(t *testing.T) {
	r := httptest.NewRequest(http.MethodPost, "/", strings.NewReader("{\"title\":\"\xff\"}"))
	r.Header.Set("Content-Type", "application/json; charset=utf-8")
	if _, err := Decode(httptest.NewRecorder(), r); err == nil {
		t.Fatal("invalid UTF-8 accepted")
	}
	r = httptest.NewRequest(http.MethodPost, "/", strings.NewReader(`{"title":"t","extra":1}`))
	r.Header.Set("Content-Type", "application/json")
	o, err := Decode(httptest.NewRecorder(), r)
	if err != nil {
		t.Fatal(err)
	}
	if o.String("title") == nil || o.Present() != 1 {
		t.Fatal("known field not read")
	}
	inv, ok := apperr.AsInvalid(o.Close())
	if !ok || len(inv.Fields) != 1 || inv.Fields[0].Field != "extra" || inv.Error() == "" {
		t.Fatalf("unknown field: %v", inv)
	}
}

// TestDecodeChecksTheRequest: the common input layer (every domain decodes
// through it) refuses a missing or wrong media type, a body over MaxBody,
// several JSON values and anything but one object (ASVS V1.5.3, V13.1.5,
// V13.2.2, V13.2.5, V12.1.1; unknown fields: TestDecodeRefusesInvalidUTF8).
func TestDecodeChecksTheRequest(t *testing.T) {
	cases := []struct {
		name, media, body, want string
	}{
		{"no media type", "", `{"title":"t"}`, "unsupported_media_type"},
		{"wrong media type", "text/plain", `{"title":"t"}`, "unsupported_media_type"},
		{"body over MaxBody", "application/json", `{"title":"` + strings.Repeat("a", MaxBody) + `"}`, "payload_too_large"},
		{"two JSON values", "application/json", `{"title":"t"}{"title":"u"}`, "bad_request"},
		{"not JSON", "application/json", `{"title":`, "bad_request"},
	}
	for _, c := range cases {
		r := httptest.NewRequest(http.MethodPost, "/", strings.NewReader(c.body))
		if c.media != "" {
			r.Header.Set("Content-Type", c.media)
		}
		_, err := Decode(httptest.NewRecorder(), r)
		var m *apperr.MalformedError
		if !errors.As(err, &m) || m.Code != c.want {
			t.Errorf("%s: %v, want %s", c.name, err, c.want)
		}
	}
	for _, body := range []string{`[1]`, `null`, `"text"`} {
		r := httptest.NewRequest(http.MethodPost, "/", strings.NewReader(body))
		r.Header.Set("Content-Type", "application/json")
		if _, err := Decode(httptest.NewRecorder(), r); err == nil {
			t.Errorf("%s accepted: a JSON object is expected", body)
		} else if _, ok := apperr.AsInvalid(err); !ok {
			var m *apperr.MalformedError
			if !errors.As(err, &m) {
				t.Errorf("%s: %v, want a refusal of the input layer", body, err)
			}
		}
	}
}
