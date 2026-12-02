package web

import (
	"context"
	"crypto/rand"
	"fmt"
	"log/slog"
	"net/http"
	"regexp"
	"slices"
	"time"

	"api/internal/platform/input"
	"api/internal/platform/logging"
	"api/internal/platform/problem"
)

// Observer receives one call per answered request (metrics).
type Observer interface {
	Observe(method, route string, status int)
}

// ChainConfig configures the middleware chain.
type ChainConfig struct {
	Log            *slog.Logger
	AllowedOrigins []string
	Metrics        Observer // nil: no metrics
}

// requestInfo is filled while the request goes down the chain and read back
// by the access log on the way up.
type requestInfo struct{ route string }

type infoKey struct{}

func setRoute(ctx context.Context, route string) {
	if info, ok := ctx.Value(infoKey{}).(*requestInfo); ok {
		info.route = route
	}
}

// Chain wraps next in the middleware chain of the back, in order: request id,
// access log and metrics, recovery, security headers, CORS, body size. Every
// answer, those written by the chain itself included (panic, 413, preflight),
// is logged and counted once. It is the single place where headers, CORS and
// body limits are configured.
func Chain(cfg ChainConfig, next http.Handler) http.Handler {
	h := bodyLimit(next)
	h = cors(cfg.AllowedOrigins, h)
	h = securityHeaders(h)
	h = recoverPanic(cfg.Log, h)
	h = accessLog(cfg, h)
	return requestID(h)
}

var safeRequestID = regexp.MustCompile(`^[A-Za-z0-9._-]{1,128}$`)

// requestID keeps the caller's X-Request-Id when it is a safe token, or
// generates one; it is sent back and attached to every log event.
func requestID(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		id := r.Header.Get("X-Request-Id")
		if !safeRequestID.MatchString(id) {
			id = newID()
		}
		w.Header().Set("X-Request-Id", id)
		ctx := logging.WithRequestID(r.Context(), id)
		ctx = context.WithValue(ctx, infoKey{}, &requestInfo{route: "unmatched"})
		next.ServeHTTP(w, r.WithContext(ctx))
	})
}

func newID() string {
	b := make([]byte, 16)
	_, _ = rand.Read(b)
	b[6], b[8] = b[6]&0x0f|0x40, b[8]&0x3f|0x80
	return fmt.Sprintf("%x-%x-%x-%x-%x", b[0:4], b[4:6], b[6:8], b[8:10], b[10:16])
}

// recoverPanic turns a panic into a logged 500 without internal detail.
func recoverPanic(log *slog.Logger, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		rec := &statusRecorder{ResponseWriter: w}
		defer func() {
			if v := recover(); v != nil {
				if v == http.ErrAbortHandler { //nolint:errorlint // sentinel compared as the net/http documentation says
					panic(v)
				}
				log.ErrorContext(r.Context(), "panic while serving the request", "panic", fmt.Sprint(v))
				if !rec.wrote {
					problem.Write(rec, problem.InternalError)
				}
			}
		}()
		next.ServeHTTP(rec, r)
	})
}

// securityHeaders sets the security headers of every answer.
func securityHeaders(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h := w.Header()
		h.Set("X-Content-Type-Options", "nosniff")
		h.Set("Referrer-Policy", "no-referrer")
		h.Set("X-Frame-Options", "DENY")
		h.Set("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'")
		h.Set("Strict-Transport-Security", "max-age=63072000; includeSubDomains")
		h.Set("Cross-Origin-Opener-Policy", "same-origin")
		h.Set("Cross-Origin-Resource-Policy", "same-origin")
		h.Set("Cache-Control", "no-store")
		// ASVS V14.4.2: an answer of the API opened by a browser is a download.
		h.Set("Content-Disposition", `attachment; filename="api.json"`)
		next.ServeHTTP(w, r)
	})
}

// cors grants the configured origins only, with credentials, and answers
// their preflight requests; any other origin gets no grant.
func cors(origins []string, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		origin := r.Header.Get("Origin")
		allowed := origin != "" && slices.Contains(origins, origin)
		h := w.Header()
		h.Add("Vary", "Origin")
		if allowed {
			h.Set("Access-Control-Allow-Origin", origin)
			h.Set("Access-Control-Allow-Credentials", "true")
			h.Set("Access-Control-Expose-Headers", "X-Request-Id, Location, Retry-After")
		}
		if r.Method == http.MethodOptions && r.Header.Get("Access-Control-Request-Method") != "" {
			if allowed {
				h.Set("Access-Control-Allow-Methods", "GET, POST, PATCH, DELETE")
				h.Set("Access-Control-Allow-Headers", "Authorization, Content-Type, X-CSRF-Token, X-Request-Id")
				h.Set("Access-Control-Max-Age", "600")
			}
			w.WriteHeader(http.StatusNoContent)
			return
		}
		next.ServeHTTP(w, r)
	})
}

// bodyLimit refuses a body announced larger than the contract allows and
// bounds the one actually read.
func bodyLimit(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.ContentLength > input.MaxBody {
			problem.Write(w, problem.PayloadTooLarge)
			return
		}
		r.Body = http.MaxBytesReader(w, r.Body, input.MaxBody)
		next.ServeHTTP(w, r)
	})
}

// accessLog writes one structured event per request (no query string, no
// header: neither tokens nor personal data) and feeds the metrics.
func accessLog(cfg ChainConfig, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		began := time.Now()
		rec := &statusRecorder{ResponseWriter: w}
		next.ServeHTTP(rec, r)
		route := "unmatched"
		if info, ok := r.Context().Value(infoKey{}).(*requestInfo); ok {
			route = info.route
		}
		status := rec.statusCode()
		if cfg.Metrics != nil {
			cfg.Metrics.Observe(r.Method, route, status)
		}
		cfg.Log.InfoContext(r.Context(), "request", "method", r.Method, "route", route, "status", status,
			"duration_ms", time.Since(began).Milliseconds())
	})
}

// statusRecorder remembers the status written by the handler.
type statusRecorder struct {
	http.ResponseWriter
	status int
	wrote  bool
}

func (s *statusRecorder) WriteHeader(code int) {
	if !s.wrote {
		s.status, s.wrote = code, true
	}
	s.ResponseWriter.WriteHeader(code)
}

func (s *statusRecorder) Write(b []byte) (int, error) {
	if !s.wrote {
		s.status, s.wrote = http.StatusOK, true
	}
	return s.ResponseWriter.Write(b)
}

func (s *statusRecorder) statusCode() int {
	if !s.wrote {
		return http.StatusOK
	}
	return s.status
}

// Unwrap lets http.ResponseController reach the underlying writer.
func (s *statusRecorder) Unwrap() http.ResponseWriter { return s.ResponseWriter }
