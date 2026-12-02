// Package problem writes every error answer of the API in the single format
// of the contract, application/problem+json (RFC 9457), and is the only place
// that translates an error into an HTTP status.
package problem

import (
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"

	"api/internal/platform/apperr"
)

// Error codes of the contract (components.schemas.ErrorCode).
const (
	BadRequest           = "bad_request"
	InvalidCursor        = "invalid_cursor"
	Unauthenticated      = "unauthenticated"
	Forbidden            = "forbidden"
	CSRFFailed           = "csrf_failed"
	NotFound             = "not_found"
	MethodNotAllowed     = "method_not_allowed"
	PayloadTooLarge      = "payload_too_large"
	UnsupportedMediaType = "unsupported_media_type"
	ValidationFailed     = "validation_failed"
	RateLimited          = "rate_limited"
	InternalError        = "internal_error"
	Unavailable          = "unavailable"
)

type entry struct {
	status int
	title  string
}

// catalog gives the status and the stable title of every code; known is false
// for a code outside the contract.
func catalog(code string) (e entry, known bool) {
	known = true
	switch code {
	case BadRequest:
		return entry{http.StatusBadRequest, "Bad request"}, known
	case InvalidCursor:
		return entry{http.StatusBadRequest, "Invalid cursor"}, known
	case Unauthenticated:
		return entry{http.StatusUnauthorized, "Authentication required"}, known
	case Forbidden:
		return entry{http.StatusForbidden, "Forbidden"}, known
	case CSRFFailed:
		return entry{http.StatusForbidden, "CSRF check failed"}, known
	case NotFound:
		return entry{http.StatusNotFound, "Not found"}, known
	case MethodNotAllowed:
		return entry{http.StatusMethodNotAllowed, "Method not allowed"}, known
	case PayloadTooLarge:
		return entry{http.StatusRequestEntityTooLarge, "Payload too large"}, known
	case UnsupportedMediaType:
		return entry{http.StatusUnsupportedMediaType, "Unsupported media type"}, known
	case ValidationFailed:
		return entry{http.StatusUnprocessableEntity, "Validation failed"}, known
	case RateLimited:
		return entry{http.StatusTooManyRequests, "Too many requests"}, known
	case Unavailable:
		return entry{http.StatusServiceUnavailable, "Service unavailable"}, known
	case InternalError:
		return entry{http.StatusInternalServerError, "Internal error"}, known
	default:
		return entry{http.StatusInternalServerError, "Internal error"}, false
	}
}

type body struct {
	Type   string              `json:"type"`
	Title  string              `json:"title"`
	Status int                 `json:"status"`
	Code   string              `json:"code"`
	Errors []apperr.FieldError `json:"errors,omitempty"`
}

// Write answers with the problem of code; fields are listed for
// validation_failed. A 401 carries the Bearer challenge (RFC 6750).
func Write(w http.ResponseWriter, code string, fields ...apperr.FieldError) {
	e, known := catalog(code)
	if !known { // an unknown code never reaches a client
		code = InternalError
	}
	h := w.Header()
	if e.status == http.StatusUnauthorized {
		h.Set("WWW-Authenticate", `Bearer realm="api"`)
	}
	h.Set("Content-Type", "application/problem+json")
	h.Set("Cache-Control", "no-store")
	h.Del("Content-Length")
	w.WriteHeader(e.status)
	_ = json.NewEncoder(w).Encode(body{Type: "about:blank", Title: e.title, Status: e.status, Code: code, Errors: fields})
}

// Respond translates err into its answer: the only mapping from errors to
// HTTP statuses of the back. An unexpected error is logged once, here, with
// the request id, and answered without any internal detail.
func Respond(w http.ResponseWriter, r *http.Request, log *slog.Logger, err error) {
	var malformed *apperr.MalformedError
	switch inv, invalid := apperr.AsInvalid(err); {
	case invalid:
		Write(w, ValidationFailed, inv.Fields...)
	case errors.As(err, &malformed):
		Write(w, malformed.Code)
	case errors.Is(err, apperr.ErrNotFound):
		Write(w, NotFound)
	case errors.Is(err, apperr.ErrUnavailable):
		log.WarnContext(r.Context(), "dependency unavailable", "error", err.Error())
		Write(w, Unavailable)
	default:
		log.ErrorContext(r.Context(), "unexpected error", "error", err.Error())
		Write(w, InternalError)
	}
}
