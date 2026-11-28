package web

import (
	"math"
	"net"
	"net/http"
	"strconv"
	"strings"
	"sync"
	"time"

	"api/internal/platform/problem"
)

// Limiter bounds the calls of each client to a sensitive endpoint: a token
// bucket of Burst calls refilled over Window. A client that keeps calling
// once refused is blocked progressively longer (the refill time plus 2, 4,
// 8… seconds, at most five minutes): the slowdown asked by stack-auth.md. The state is per instance
// and only protective: losing it on a restart never breaks a request.
type Limiter struct {
	burst    float64
	perSec   float64
	maxBlock time.Duration
	header   string
	now      func() time.Time

	mu      sync.Mutex
	clients map[string]*bucket
}

type bucket struct {
	tokens  float64
	last    time.Time
	blocked time.Time // refused until then
	strikes int       // refusals in a row
}

// maxClients bounds the memory of a limiter under a flood of addresses.
const maxClients = 10000

// NewLimiter allows burst calls per window and per client. clientIPHeader,
// when set, names the header of a trusted proxy that carries the client
// address (CLIENT_IP_HEADER); otherwise the peer address is used.
func NewLimiter(burst int, window time.Duration, clientIPHeader string) *Limiter {
	return &Limiter{
		burst: float64(burst), perSec: float64(burst) / window.Seconds(), maxBlock: 5 * time.Minute,
		header: clientIPHeader, now: time.Now, clients: map[string]*bucket{},
	}
}

// Allow takes one call of client; when refused, it returns the seconds to wait.
func (l *Limiter) Allow(client string) (bool, int) {
	l.mu.Lock()
	defer l.mu.Unlock()
	now := l.now()
	b, ok := l.clients[client]
	if !ok {
		if len(l.clients) >= maxClients {
			l.prune(now)
		}
		b = &bucket{tokens: l.burst, last: now}
		l.clients[client] = b
	}
	b.tokens = math.Min(l.burst, b.tokens+now.Sub(b.last).Seconds()*l.perSec)
	b.last = now
	if now.Before(b.blocked) || b.tokens < 1 {
		b.strikes++
		refill := time.Duration(math.Max(0, 1-b.tokens) / l.perSec * float64(time.Second))
		block := min(refill+time.Duration(1<<min(b.strikes, 16))*time.Second, l.maxBlock)
		b.blocked = now.Add(block)
		return false, max(1, int(math.Ceil(block.Seconds())))
	}
	b.strikes = 0
	b.tokens--
	return true, 0
}

// prune forgets the clients whose bucket is full again; if the map is still
// full (a flood of addresses), it starts over rather than grow.
func (l *Limiter) prune(now time.Time) {
	for k, b := range l.clients {
		if now.After(b.blocked) && b.tokens+now.Sub(b.last).Seconds()*l.perSec >= l.burst {
			delete(l.clients, k)
		}
	}
	if len(l.clients) >= maxClients {
		l.clients = map[string]*bucket{}
	}
}

// Limit answers 429 rate_limited with Retry-After when the client of r is
// over its budget, and returns false; otherwise it returns true.
func (l *Limiter) Limit(w http.ResponseWriter, r *http.Request) bool {
	ok, wait := l.Allow(l.ClientIP(r))
	if ok {
		return true
	}
	w.Header().Set("Retry-After", strconv.Itoa(wait))
	problem.Write(w, problem.RateLimited)
	return false
}

// Wrap limits every call of h.
func (l *Limiter) Wrap(h http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		if l.Limit(w, r) {
			h(w, r)
		}
	}
}

// ClientIP is the address of the client: the trusted proxy header when
// configured and well formed (for a list such as X-Forwarded-For, its last
// value, the one the trusted proxy appended), otherwise the peer address.
func (l *Limiter) ClientIP(r *http.Request) string {
	if l.header != "" {
		values := strings.Split(r.Header.Get(l.header), ",")
		v := strings.TrimSpace(values[len(values)-1])
		if ip := net.ParseIP(v); ip != nil {
			return ip.String()
		}
	}
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil {
		return r.RemoteAddr
	}
	return host
}
