package web

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net"
	"net/http"
	"sync"
	"time"
)

// Server is an http.Server with the timeouts every listener of the back needs
// (slow clients cannot exhaust connections) and a graceful stop.
type Server struct {
	srv   *http.Server
	grace time.Duration
	// base is the parent context of every request; cancelled when the grace
	// period ends, it stops the work still running (SQL queries included).
	base       context.Context
	cancelBase context.CancelFunc

	mu    sync.Mutex
	fresh map[net.Conn]bool // accepted connections that sent no request yet
}

// NewServer returns a server for handler; errors of net/http itself are
// written by log, in JSON like every other event.
func NewServer(handler http.Handler, log *slog.Logger, grace time.Duration) *Server {
	s := &Server{grace: grace, fresh: map[net.Conn]bool{}}
	s.base, s.cancelBase = context.WithCancel(context.Background())
	s.srv = &http.Server{
		Handler:           handler,
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       15 * time.Second,
		WriteTimeout:      30 * time.Second,
		IdleTimeout:       60 * time.Second,
		MaxHeaderBytes:    32 << 10,
		ErrorLog:          slog.NewLogLogger(log.Handler(), slog.LevelWarn),
		ConnState:         s.track,
		BaseContext:       func(net.Listener) context.Context { return s.base },
	}
	return s
}

// track remembers the connections that have not sent a request yet:
// net/http would wait five seconds before treating them as idle at shutdown.
func (s *Server) track(c net.Conn, state http.ConnState) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if state == http.StateNew {
		s.fresh[c] = true
	} else {
		delete(s.fresh, c)
	}
}

// Serve answers on ln until ctx ends, then stops accepting connections and
// waits at most the grace period for the requests in flight; the requests
// still running then are cancelled and their connections closed, so the stop
// never waits longer (an error reports it).
func (s *Server) Serve(ctx context.Context, ln net.Listener) error {
	done := make(chan error, 1)
	go func() { done <- s.srv.Serve(ln) }()
	select {
	case err := <-done:
		return err
	case <-ctx.Done():
	}
	stop, cancel := context.WithTimeout(context.WithoutCancel(ctx), s.grace)
	defer cancel()
	s.srv.SetKeepAlivesEnabled(false)
	s.mu.Lock()
	for c := range s.fresh { // no request on them: closing loses nothing
		_ = c.Close()
	}
	s.mu.Unlock()
	err := s.srv.Shutdown(stop)
	if err != nil { // grace period over: cancel what still runs
		s.cancelBase()
		_ = s.srv.Close()
		err = fmt.Errorf("requests still running after the grace period of %s were cancelled: %w", s.grace, err)
	}
	s.cancelBase()
	if serveErr := <-done; !errors.Is(serveErr, http.ErrServerClosed) {
		return serveErr
	}
	return err
}
