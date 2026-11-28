// Package input validates request input at the boundary: one JSON object of
// bounded size, read strictly (unknown fields, null and wrong types refused),
// and field rules shared by every domain.
package input

import (
	"bytes"
	"encoding/json"
	"errors"
	"io"
	"mime"
	"net/http"
	"strconv"
	"unicode/utf8"

	"api/internal/platform/apperr"
)

// MaxBody is the largest accepted JSON body (contract: 64 KiB).
const MaxBody = 64 << 10

// Object is a decoded JSON object whose fields are read one by one; every
// field read is marked known, and Close refuses the others.
type Object struct {
	fields map[string]json.RawMessage
	known  map[string]bool
	errs   []apperr.FieldError
}

// Decode reads the body of r as exactly one JSON object of at most MaxBody
// bytes with media type application/json.
func Decode(w http.ResponseWriter, r *http.Request) (*Object, error) {
	media, _, err := mime.ParseMediaType(r.Header.Get("Content-Type"))
	if err != nil || media != "application/json" {
		return nil, apperr.Malformed("unsupported_media_type")
	}
	raw, err := io.ReadAll(http.MaxBytesReader(w, r.Body, MaxBody))
	var tooLarge *http.MaxBytesError
	if errors.As(err, &tooLarge) {
		return nil, apperr.Malformed("payload_too_large")
	}
	if err != nil {
		return nil, apperr.Malformed("bad_request")
	}
	if !utf8.Valid(raw) {
		return nil, apperr.Malformed("bad_request")
	}
	dec := json.NewDecoder(bytes.NewReader(raw))
	var fields map[string]json.RawMessage
	if err := dec.Decode(&fields); err != nil {
		var typeErr *json.UnmarshalTypeError
		if errors.As(err, &typeErr) {
			return nil, apperr.Invalid(apperr.FieldError{Field: "", Message: "a JSON object is expected"})
		}
		return nil, apperr.Malformed("bad_request")
	}
	if fields == nil { // the literal null
		return nil, apperr.Invalid(apperr.FieldError{Field: "", Message: "a JSON object is expected"})
	}
	if err := dec.Decode(&struct{}{}); !errors.Is(err, io.EOF) { // one value only
		return nil, apperr.Malformed("bad_request")
	}
	return &Object{fields: fields, known: map[string]bool{}}, nil
}

// String reads an optional string field: nil when absent; null or any other
// type is a field error.
func (o *Object) String(name string) *string {
	o.known[name] = true
	raw, ok := o.fields[name]
	if !ok {
		return nil
	}
	var v string
	if string(raw) == "null" || json.Unmarshal(raw, &v) != nil {
		o.errs = append(o.errs, apperr.FieldError{Field: name, Message: "must be a string"})
		return nil
	}
	return &v
}

// Present reports how many known fields the object carries.
func (o *Object) Present() int {
	n := 0
	for name := range o.fields {
		if o.known[name] {
			n++
		}
	}
	return n
}

// Close returns the field errors of the reads, unknown fields included.
func (o *Object) Close() error {
	for name := range o.fields {
		if !o.known[name] {
			o.errs = append(o.errs, apperr.FieldError{Field: name, Message: "unknown field"})
		}
	}
	return apperr.Invalid(o.errs...)
}

// Length checks that v (when given) counts between min and max characters.
func Length(field string, v *string, minChars, maxChars int) []apperr.FieldError {
	if v == nil {
		return nil
	}
	if n := utf8.RuneCountInString(*v); n < minChars || n > maxChars {
		return []apperr.FieldError{{Field: field, Message: lengthMessage(minChars, maxChars)}}
	}
	return nil
}

func lengthMessage(minChars, maxChars int) string {
	if minChars == 0 {
		return "at most " + strconv.Itoa(maxChars) + " characters"
	}
	return strconv.Itoa(minChars) + " to " + strconv.Itoa(maxChars) + " characters"
}

// IsUUID reports whether s is a canonical 8-4-4-4-12 hexadecimal UUID (the
// resource ids of the contract).
func IsUUID(s string) bool {
	if len(s) != 36 {
		return false
	}
	for i, c := range s {
		switch {
		case i == 8 || i == 13 || i == 18 || i == 23:
			if c != '-' {
				return false
			}
		case (c < '0' || c > '9') && (c < 'a' || c > 'f') && (c < 'A' || c > 'F'):
			return false
		}
	}
	return true
}
