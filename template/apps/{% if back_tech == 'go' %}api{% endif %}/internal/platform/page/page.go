// Package page is the single cursor pagination of the API: lists are sorted
// by creation time then id, both descending, and walked with an opaque cursor
// that carries the last item seen (keyset pagination, no OFFSET).
package page

import (
	"encoding/base64"
	"encoding/json"
	"errors"
	"net/url"
	"strconv"
	"time"

	"api/internal/platform/apperr"
	"api/internal/platform/input"
)

// Limits of the contract (components.parameters.Limit).
const (
	DefaultLimit = 20
	MaxLimit     = 100
	maxCursor    = 512
)

// Cursor is the position after which the next page starts.
type Cursor struct {
	CreatedAt time.Time
	ID        string
}

// Request is a validated page request: Limit items after After (nil: first page).
type Request struct {
	Limit int
	After *Cursor
}

type wire struct {
	T  string `json:"t"`
	ID string `json:"id"`
}

// Parse reads the limit and cursor query parameters: another parameter, or
// one of them given twice, is bad_request; a limit outside 1 to 100 is a field
// error, an unreadable cursor is invalid_cursor.
func Parse(q url.Values) (Request, error) {
	req := Request{Limit: DefaultLimit}
	for name, values := range q {
		if (name != "limit" && name != "cursor") || len(values) != 1 {
			return req, apperr.Malformed("bad_request")
		}
	}
	if v := q.Get("limit"); v != "" || q.Has("limit") {
		n, err := strconv.Atoi(v)
		if err != nil || n < 1 || n > MaxLimit {
			return req, apperr.Invalid(apperr.FieldError{Field: "limit", Message: "must be an integer between 1 and 100"})
		}
		req.Limit = n
	}
	if q.Has("cursor") {
		c, err := decode(q.Get("cursor"))
		if err != nil {
			return req, apperr.Malformed("invalid_cursor")
		}
		req.After = &c
	}
	return req, nil
}

func decode(v string) (Cursor, error) {
	if v == "" || len(v) > maxCursor {
		return Cursor{}, errors.New("unreadable cursor")
	}
	raw, err := base64.RawURLEncoding.DecodeString(v)
	if err != nil {
		return Cursor{}, err
	}
	var w wire
	if err := json.Unmarshal(raw, &w); err != nil {
		return Cursor{}, err
	}
	t, err := time.Parse(time.RFC3339Nano, w.T)
	if err != nil || !input.IsUUID(w.ID) {
		return Cursor{}, errors.New("unreadable cursor")
	}
	return Cursor{CreatedAt: t, ID: w.ID}, nil
}

// Encode returns the opaque form of c.
func Encode(c Cursor) string {
	raw, _ := json.Marshal(wire{T: c.CreatedAt.UTC().Format(time.RFC3339Nano), ID: c.ID})
	return base64.RawURLEncoding.EncodeToString(raw)
}

// Next cuts a result read with Limit+1 rows: it returns the page and the
// cursor of the next one (nil on the last page).
func Next[T any](rows []T, limit int, key func(T) Cursor) ([]T, *string) {
	if len(rows) <= limit {
		return rows, nil
	}
	rows = rows[:limit]
	next := Encode(key(rows[limit-1]))
	return rows, &next
}
