// Package metrics counts the HTTP traffic of the back and exposes it in the
// Prometheus text format on a separate address. Labels carry the route
// pattern, never the raw path, a token or a personal value.
package metrics

import (
	"fmt"
	"net/http"
	rtmetrics "runtime/metrics"
	"sort"
	"strconv"
	"sync"
)

// Registry holds the counters; the zero value is not usable, use New.
type Registry struct {
	mu       sync.Mutex
	requests map[key]uint64
}

type key struct {
	method, route string
	status        int
}

// New returns an empty registry.
func New() *Registry {
	return &Registry{requests: map[key]uint64{}}
}

// Observe counts one answered request. route is the pattern of the matched
// route ("unmatched" otherwise); an unexpected method is folded into "OTHER".
func (r *Registry) Observe(method, route string, status int) {
	switch method {
	case http.MethodGet, http.MethodHead, http.MethodPost, http.MethodPatch, http.MethodDelete, http.MethodOptions:
	default:
		method = "OTHER"
	}
	r.mu.Lock()
	r.requests[key{method, route, status}]++
	r.mu.Unlock()
}

// Handler serves /metrics in the Prometheus text format, version 0.0.4.
func (r *Registry) Handler() http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, req *http.Request) {
		if req.URL.Path != "/metrics" {
			http.NotFound(w, req)
			return
		}
		r.mu.Lock()
		keys := make([]key, 0, len(r.requests))
		for k := range r.requests {
			keys = append(keys, k)
		}
		counts := make([]uint64, len(keys))
		sort.Slice(keys, func(i, j int) bool {
			a, b := keys[i], keys[j]
			if a.route != b.route {
				return a.route < b.route
			}
			if a.method != b.method {
				return a.method < b.method
			}
			return a.status < b.status
		})
		for i, k := range keys {
			counts[i] = r.requests[k]
		}
		r.mu.Unlock()
		w.Header().Set("Content-Type", "text/plain; version=0.0.4; charset=utf-8")
		_, _ = fmt.Fprint(w, "# HELP http_requests_total HTTP requests answered by the API.\n# TYPE http_requests_total counter\n")
		for i, k := range keys {
			_, _ = fmt.Fprintf(w, "http_requests_total{method=%q,route=%q,status=%q} %d\n", k.method, k.route, strconv.Itoa(k.status), counts[i])
		}
		// Memory the Go runtime holds (mapped, minus what it gave back to the
		// system): the idle-memory reference of the back (PRF-3), independent
		// of the host, an emulator included.
		sample := []rtmetrics.Sample{{Name: "/memory/classes/total:bytes"}, {Name: "/memory/classes/heap/released:bytes"}}
		rtmetrics.Read(sample)
		if sample[0].Value.Kind() == rtmetrics.KindUint64 && sample[1].Value.Kind() == rtmetrics.KindUint64 {
			_, _ = fmt.Fprintf(w, "# HELP go_memory_held_bytes Memory held by the Go runtime.\n# TYPE go_memory_held_bytes gauge\ngo_memory_held_bytes %d\n",
				sample[0].Value.Uint64()-sample[1].Value.Uint64())
		}
	})
}
