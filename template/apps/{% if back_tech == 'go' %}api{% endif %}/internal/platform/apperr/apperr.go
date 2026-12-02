// Package apperr holds the errors shared by every domain: services return
// them, internal/platform/problem translates them into HTTP answers in one
// place. It knows nothing of net/http nor of the database driver.
package apperr

import (
	"errors"
	"strings"
)

// ErrNotFound tells that the resource does not exist, or belongs to another user.
var ErrNotFound = errors.New("not found")

// ErrUnavailable tells that a dependency (the database) cannot be reached.
var ErrUnavailable = errors.New("dependency unavailable")

// FieldError is one invalid input field.
type FieldError struct {
	Field   string `json:"field"`
	Message string `json:"message"`
}

// InvalidError lists the invalid fields of an input (422 validation_failed).
type InvalidError struct {
	Fields []FieldError
}

func (e *InvalidError) Error() string {
	parts := make([]string, 0, len(e.Fields))
	for _, f := range e.Fields {
		parts = append(parts, f.Field+": "+f.Message)
	}
	return "invalid input: " + strings.Join(parts, "; ")
}

// Invalid returns an InvalidError, or nil when fields is empty.
func Invalid(fields ...FieldError) error {
	if len(fields) == 0 {
		return nil
	}
	return &InvalidError{Fields: fields}
}

// MalformedError tells that the request cannot be read at all (malformed JSON, invalid
// cursor, wrong media type, body too large); Code is an ErrorCode of the
// contract, and internal/platform/problem gives its HTTP status.
type MalformedError struct {
	Code string
}

func (e *MalformedError) Error() string { return "malformed request: " + e.Code }

// Malformed returns a malformed-request error with its contract code.
func Malformed(code string) error {
	return &MalformedError{Code: code}
}

// AsInvalid reports whether err carries field errors.
func AsInvalid(err error) (*InvalidError, bool) {
	var inv *InvalidError
	ok := errors.As(err, &inv)
	return inv, ok
}
