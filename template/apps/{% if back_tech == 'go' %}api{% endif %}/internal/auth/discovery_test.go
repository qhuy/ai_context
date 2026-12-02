package auth

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

// TestDiscoveryIsSharedAndBounded: concurrent logins against a slow, then
// failing, identity provider cost one network call each time; a cancelled
// caller returns at once; a failure is shared and retried only after a delay;
// the provider is used again as soon as it is back.
func TestDiscoveryIsSharedAndBounded(t *testing.T) {
	var calls atomic.Int32
	var mu sync.Mutex
	release := make(chan struct{})
	failing := false
	var srv *httptest.Server
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		calls.Add(1)
		mu.Lock()
		gate, fail := release, failing
		mu.Unlock()
		select {
		case <-gate:
		case <-r.Context().Done():
			return
		}
		if fail {
			http.Error(w, "down", http.StatusServiceUnavailable)
			return
		}
		_ = json.NewEncoder(w).Encode(discovery{Issuer: srv.URL, Authorize: srv.URL + "/auth",
			Token: srv.URL + "/token", JWKS: srv.URL + "/jwks"})
	}))
	t.Cleanup(srv.Close)

	clock := time.Unix(1_700_000_000, 0)
	var cmu sync.Mutex
	p := NewProvider(srv.URL, "", srv.Client())
	p.now = func() time.Time { cmu.Lock(); defer cmu.Unlock(); return clock }
	advance := func(d time.Duration) { cmu.Lock(); clock = clock.Add(d); cmu.Unlock() }

	concurrent := func(n int) []error {
		errs := make([]error, n)
		var wg sync.WaitGroup
		for i := range n {
			wg.Add(1)
			go func() { defer wg.Done(); _, errs[i] = p.metadata(context.Background()) }()
		}
		// Every caller is waiting before the provider answers.
		waitUntil(t, func() bool { return calls.Load() >= 1 })
		time.Sleep(50 * time.Millisecond)
		mu.Lock()
		close(release)
		mu.Unlock()
		wg.Wait()
		return errs
	}

	// Slow then failing: one call for all the callers, all refused.
	mu.Lock()
	failing = true
	mu.Unlock()
	// A cancelled caller is released at once while the download goes on.
	ctx, cancel := context.WithCancel(context.Background())
	done := make(chan error, 1)
	go func() { _, err := p.metadata(ctx); done <- err }()
	waitUntil(t, func() bool { return calls.Load() == 1 })
	cancel()
	select {
	case err := <-done:
		if !errors.Is(err, context.Canceled) {
			t.Fatalf("cancelled caller: %v", err)
		}
	case <-time.After(time.Second):
		t.Fatal("a cancelled caller still waits for the discovery")
	}
	for i, err := range concurrent(10) {
		if err == nil {
			t.Fatalf("caller %d: a failing discovery was accepted", i)
		}
	}
	if got := calls.Load(); got != 1 {
		t.Fatalf("network calls for concurrent callers = %d, want 1", got)
	}

	// The failure is shared: no new call until the retry delay is over.
	if _, err := p.metadata(context.Background()); err == nil {
		t.Fatal("discovery accepted during the retry delay")
	}
	if got := calls.Load(); got != 1 {
		t.Fatalf("network calls during the retry delay = %d, want 1", got)
	}

	// The provider is back: the next use after the delay succeeds, once.
	mu.Lock()
	failing = false
	release = make(chan struct{})
	close(release)
	mu.Unlock()
	advance(time.Second)
	if _, err := p.metadata(context.Background()); err != nil {
		t.Fatalf("discovery after the provider is back: %v", err)
	}
	if _, err := p.JWKSURL(context.Background()); err != nil {
		t.Fatalf("jwks_uri: %v", err)
	}
	if got := calls.Load(); got != 2 {
		t.Fatalf("network calls after recovery = %d, want 2", got)
	}
}

// TestDiscoveryRetryDelayGrows: each new failure doubles the delay, up to a
// ceiling, so a provider that stays down is not called in a loop.
func TestDiscoveryRetryDelayGrows(t *testing.T) {
	var calls atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		calls.Add(1)
		http.Error(w, "down", http.StatusServiceUnavailable)
	}))
	t.Cleanup(srv.Close)
	clock := time.Unix(1_700_000_000, 0)
	p := NewProvider(srv.URL, "", srv.Client())
	p.now = func() time.Time { return clock }

	wantDelays := []time.Duration{time.Second, 2 * time.Second, 4 * time.Second, 8 * time.Second,
		16 * time.Second, 30 * time.Second, 30 * time.Second}
	for i, delay := range wantDelays {
		if _, err := p.metadata(context.Background()); err == nil {
			t.Fatal("a failing discovery was accepted")
		}
		if got := calls.Load(); got != int32(i+1) {
			t.Fatalf("failure %d: network calls = %d", i+1, got)
		}
		clock = clock.Add(delay - time.Millisecond)
		if _, err := p.metadata(context.Background()); err == nil || calls.Load() != int32(i+1) {
			t.Fatalf("failure %d: retried before %s", i+1, delay)
		}
		clock = clock.Add(time.Millisecond)
	}
}

func waitUntil(t *testing.T, cond func() bool) {
	t.Helper()
	deadline := time.Now().Add(5 * time.Second)
	for !cond() {
		if time.Now().After(deadline) {
			t.Fatal("condition not reached")
		}
		time.Sleep(5 * time.Millisecond)
	}
}
