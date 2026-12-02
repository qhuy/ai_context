package page

import (
	"errors"
	"net/url"
	"testing"
	"time"

	"api/internal/platform/apperr"
)

func TestParse(t *testing.T) {
	c := Cursor{CreatedAt: time.Date(2026, 1, 2, 3, 4, 5, 123456000, time.UTC), ID: "0b8f9e3a-1c2d-4e5f-8a9b-0c1d2e3f4a5b"}
	req, err := Parse(url.Values{"limit": {"7"}, "cursor": {Encode(c)}})
	if err != nil || req.Limit != 7 || req.After == nil || !req.After.CreatedAt.Equal(c.CreatedAt) || req.After.ID != c.ID {
		t.Fatalf("round trip: %+v %v", req, err)
	}
	if req, _ := Parse(url.Values{}); req.Limit != DefaultLimit || req.After != nil {
		t.Fatalf("defaults: %+v", req)
	}
	for _, q := range []url.Values{{"limit": {"0"}}, {"limit": {"101"}}, {"limit": {"x"}}, {"limit": {""}}} {
		if _, err := Parse(q); !isInvalid(err) {
			t.Errorf("%v: %v", q, err)
		}
	}
	for _, v := range []string{"", "%%%", "bm90LWpzb24", Encode(Cursor{ID: "not-a-uuid"}), string(make([]byte, 600))} {
		var m *apperr.MalformedError
		if _, err := Parse(url.Values{"cursor": {v}}); !errors.As(err, &m) || m.Code != "invalid_cursor" {
			t.Errorf("cursor %q: %v", v, err)
		}
	}
}

func isInvalid(err error) bool { _, ok := apperr.AsInvalid(err); return ok }

func TestNext(t *testing.T) {
	rows := []int{1, 2, 3}
	key := func(i int) Cursor { return Cursor{ID: "00000000-0000-4000-8000-00000000000" + string(rune('0'+i))} }
	if items, next := Next(rows, 3, key); len(items) != 3 || next != nil {
		t.Fatal("no next page when the rows fit")
	}
	items, next := Next(rows, 2, key)
	if len(items) != 2 || next == nil {
		t.Fatal("a next page when there is one more row")
	}
	if c, err := decode(*next); err != nil || c.ID != key(2).ID {
		t.Fatalf("the cursor points to the last item of the page: %+v %v", c, err)
	}
}

// TestParseRefusesOtherParameters (SEC-1): only limit and cursor, each once.
func TestParseRefusesOtherParameters(t *testing.T) {
	for _, q := range []url.Values{{"debug": {"1"}}, {"limit": {"1", "100"}}, {"cursor": {"a", "b"}}, {"limit": {"5"}, "sort": {"title"}}} {
		var m *apperr.MalformedError
		if _, err := Parse(q); !errors.As(err, &m) || m.Code != "bad_request" {
			t.Errorf("%v: %v, want bad_request", q, err)
		}
	}
}
