// Package web is the HTTP layer shared by every domain: the router (deny by
// default, route inventory), the middleware chain and the server.
package web

import (
	"encoding/json"
	"fmt"
	"net/http"
	"net/url"
	"os"
	"slices"
	"sort"
	"strings"

	"api/internal/platform/problem"
)

// Access is the access rule of a route. A route has exactly one: it is public,
// or it requires an authenticated caller with Role. The zero value is refused
// at registration, so no route can be added without an explicit rule.
type Access struct {
	public bool
	role   string
}

// Public marks a route that anyone may call (health, sign-in).
func Public() Access { return Access{public: true} }

// Role marks a route that requires an authenticated caller holding role.
func Role(role string) Access { return Access{role: role} }

// IsPublic reports whether the route needs no caller.
func (a Access) IsPublic() bool { return a.public }

// RequiredRole is the role a protected route requires.
func (a Access) RequiredRole() string { return a.role }

// Route is one operation of the contract: method, path in the syntax of the
// contract (/v1/notes/{id}), access rule and handler.
type Route struct {
	Method string
	Path   string
	Access Access
	// Query lists the query parameters the route takes, each at most once;
	// any other parameter, or a repeated one, is refused with 400 bad_request
	// (ASVS V5.1.1). Empty: the route takes none.
	Query   []string
	Handler http.HandlerFunc
}

// Guard enforces the access rule of protected routes (internal/auth).
type Guard interface {
	Protect(access Access, next http.Handler) http.Handler
}

type compiled struct {
	segments []string
	methods  map[string]http.Handler
	path     string
}

// Router dispatches by contract path, then by method.
type Router struct {
	routes []*compiled
	guard  Guard
}

// NewRouter returns a router whose protected routes go through guard.
func NewRouter(guard Guard) *Router {
	return &Router{guard: guard}
}

// Handle registers routes. It panics on a programming error at start-up: an
// access rule missing, a role missing, or a route registered twice.
func (rt *Router) Handle(routes ...Route) {
	for _, route := range routes {
		if route.Access == (Access{}) {
			panic(fmt.Sprintf("web: route %s %s has no access rule", route.Method, route.Path))
		}
		h := declaredQuery(route.Query, route.Handler)
		if !route.Access.public { // the access rule first, then the query
			h = rt.guard.Protect(route.Access, h)
		}
		c := rt.find(route.Path)
		if c == nil {
			c = &compiled{segments: strings.Split(strings.Trim(route.Path, "/"), "/"), methods: map[string]http.Handler{}, path: route.Path}
			rt.routes = append(rt.routes, c)
		}
		if _, dup := c.methods[route.Method]; dup {
			panic(fmt.Sprintf("web: route %s %s registered twice", route.Method, route.Path))
		}
		c.methods[route.Method] = h
	}
}

// declaredQuery refuses, with 400 bad_request, a query string that cannot be
// read, a parameter not in allowed, or a parameter given more than once.
func declaredQuery(allowed []string, next http.HandlerFunc) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		q, err := url.ParseQuery(r.URL.RawQuery)
		ok := err == nil
		for name, values := range q {
			ok = ok && len(values) == 1 && slices.Contains(allowed, name)
		}
		if !ok {
			problem.Write(w, problem.BadRequest)
			return
		}
		next(w, r)
	})
}

func (rt *Router) find(path string) *compiled {
	for _, c := range rt.routes {
		if c.path == path {
			return c
		}
	}
	return nil
}

// ServeHTTP matches the path, then the method. HEAD is served by the GET
// handler, with all its checks; an unknown path is 404, a known path with
// another method is 405 with Allow, both in the single error format.
func (rt *Router) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	for _, c := range rt.routes {
		params, ok := match(c.segments, r.URL.Path)
		if !ok {
			continue
		}
		method := r.Method
		if method == http.MethodHead {
			method = http.MethodGet
		}
		h, found := c.methods[method]
		if !found {
			w.Header().Set("Allow", strings.Join(c.allowed(), ", "))
			problem.Write(w, problem.MethodNotAllowed)
			return
		}
		for name, value := range params {
			r.SetPathValue(name, value)
		}
		setRoute(r.Context(), c.path)
		h.ServeHTTP(w, r)
		return
	}
	problem.Write(w, problem.NotFound)
}

func (c *compiled) allowed() []string {
	out := make([]string, 0, len(c.methods)+1)
	for m := range c.methods {
		out = append(out, m)
	}
	if c.methods[http.MethodGet] != nil {
		out = append(out, http.MethodHead)
	}
	sort.Strings(out)
	return out
}

// match compares a path with the segments of a pattern; {name} matches one
// non-empty segment.
func match(segments []string, path string) (map[string]string, bool) {
	parts := strings.Split(strings.Trim(path, "/"), "/")
	if len(parts) != len(segments) || (path != "/" && strings.HasSuffix(path, "/")) || strings.Contains(path, "//") {
		return nil, false
	}
	var params map[string]string
	for i, seg := range segments {
		if strings.HasPrefix(seg, "{") && strings.HasSuffix(seg, "}") {
			if parts[i] == "" {
				return nil, false
			}
			if params == nil {
				params = map[string]string{}
			}
			params[seg[1:len(seg)-1]] = parts[i]
			continue
		}
		if seg != parts[i] {
			return nil, false
		}
	}
	return params, true
}

// Inventory lists the served routes, HEAD included for every GET.
func (rt *Router) Inventory() []Route {
	var out []Route
	for _, c := range rt.routes {
		for m := range c.methods {
			out = append(out, Route{Method: m, Path: c.path})
			if m == http.MethodGet {
				out = append(out, Route{Method: http.MethodHead, Path: c.path})
			}
		}
	}
	slices.SortFunc(out, func(a, b Route) int {
		if c := strings.Compare(a.Path, b.Path); c != 0 {
			return c
		}
		return strings.Compare(a.Method, b.Method)
	})
	return out
}

// WriteInventory writes the served routes to file, one JSON line per route
// ({"method":"GET","path":"/v1/notes/{id}"}), for the conformance suite.
func (rt *Router) WriteInventory(file string) error {
	var b strings.Builder
	for _, route := range rt.Inventory() {
		line, err := json.Marshal(map[string]string{"method": route.Method, "path": route.Path})
		if err != nil {
			return err
		}
		b.Write(line)
		b.WriteByte('\n')
	}
	return os.WriteFile(file, []byte(b.String()), 0o600)
}
