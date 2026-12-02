package main

import (
	"fmt"
	"os"
	"sort"
	"strings"

	yaml "go.yaml.in/yaml/v3"
)

// refRoute is one reference route of the contract (CTR-2): its method, path,
// whether it is public and, when protected, the role it requires.
type refRoute struct {
	method, path string
	public       bool
	role         string
	notes        bool // example module: required by the full profile only
}

func (r refRoute) String() string { return r.method + " " + r.path }

// referenceRoutes is the inventory of the suite: 13 routes in the full profile,
// 8 in the core profile (no /v1/notes).
var referenceRoutes = []refRoute{
	{method: "GET", path: "/healthz", public: true},
	{method: "GET", path: "/readyz", public: true},
	{method: "GET", path: "/v1/me", role: "user"},
	{method: "DELETE", path: "/v1/me", role: "user"},
	{method: "GET", path: "/v1/notes", role: "user", notes: true},
	{method: "POST", path: "/v1/notes", role: "user", notes: true},
	{method: "GET", path: "/v1/notes/{id}", role: "user", notes: true},
	{method: "PATCH", path: "/v1/notes/{id}", role: "user", notes: true},
	{method: "DELETE", path: "/v1/notes/{id}", role: "user", notes: true},
	{method: "GET", path: "/auth/login", public: true},
	{method: "GET", path: "/auth/callback", public: true},
	{method: "POST", path: "/auth/logout", public: true},
	{method: "GET", path: "/auth/session", public: true},
}

func routesFor(profile string) []refRoute {
	var out []refRoute
	for _, r := range referenceRoutes {
		if profile == "full" || !r.notes {
			out = append(out, r)
		}
	}
	return out
}

var httpMethods = []string{"get", "put", "post", "delete", "options", "head", "patch", "trace"}

// operation is one operation of the contract as read from the YAML file.
type operation struct {
	method, path string
	node         map[string]any
	pathItem     map[string]any
}

func (o operation) String() string { return strings.ToUpper(o.method) + " " + o.path }

// contract is the OpenAPI document, kept as plain YAML values: the suite needs
// the routes, their security and the error codes, not a full object model.
type contract struct {
	file string
	raw  []byte
	doc  map[string]any
}

func loadContract(file string) (*contract, error) {
	raw, err := os.ReadFile(file)
	if err != nil {
		return nil, fmt.Errorf("read contract: %w", err)
	}
	var doc map[string]any
	if err := yaml.Unmarshal(raw, &doc); err != nil {
		return nil, fmt.Errorf("contract %s is not valid YAML: %w", file, err)
	}
	if doc == nil {
		return nil, fmt.Errorf("contract %s is empty", file)
	}
	return &contract{file: file, raw: raw, doc: doc}, nil
}

func (c *contract) paths() map[string]any {
	p, _ := c.doc["paths"].(map[string]any)
	return p
}

// operations lists every operation, sorted by path then method.
func (c *contract) operations() []operation {
	var ops []operation
	paths := c.paths()
	keys := make([]string, 0, len(paths))
	for k := range paths {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	for _, p := range keys {
		item, _ := c.resolve(paths[p]).(map[string]any)
		for _, m := range httpMethods {
			if node, ok := item[m].(map[string]any); ok {
				ops = append(ops, operation{method: m, path: p, node: node, pathItem: item})
			}
		}
	}
	return ops
}

func (c *contract) find(method, path string) (operation, bool) {
	for _, op := range c.operations() {
		if op.path == path && strings.EqualFold(op.method, method) {
			return op, true
		}
	}
	return operation{}, false
}

// profile deduces the conformance profile: full when the paths declare the
// exact key /v1/notes (same rule as starter.mk), core otherwise.
func (c *contract) profile() string {
	if _, ok := c.paths()["/v1/notes"]; ok {
		return "full"
	}
	return "core"
}

// resolve follows a local $ref (#/...) until a value without $ref.
func (c *contract) resolve(v any) any {
	for i := 0; i < 32; i++ {
		m, ok := v.(map[string]any)
		if !ok {
			return v
		}
		ref, ok := m["$ref"].(string)
		if !ok {
			return v
		}
		target, found := c.pointer(ref)
		if !found {
			return nil
		}
		v = target
	}
	return nil
}

// pointer reads a local JSON pointer such as #/components/schemas/Problem.
func (c *contract) pointer(ref string) (any, bool) {
	if !strings.HasPrefix(ref, "#/") {
		return nil, false
	}
	var cur any = c.doc
	for _, part := range strings.Split(strings.TrimPrefix(ref, "#/"), "/") {
		part = strings.ReplaceAll(strings.ReplaceAll(part, "~1", "/"), "~0", "~")
		m, ok := cur.(map[string]any)
		if !ok {
			return nil, false
		}
		if cur, ok = m[part]; !ok {
			return nil, false
		}
	}
	return cur, true
}

// security returns the security requirements of an operation: nil when the
// operation declares none of its own, an empty slice when it is public.
func (op operation) security() ([]map[string]any, bool) {
	raw, declared := op.node["security"]
	if !declared {
		return nil, false
	}
	list, _ := raw.([]any)
	out := []map[string]any{}
	for _, item := range list {
		if m, ok := item.(map[string]any); ok {
			out = append(out, m)
		}
	}
	return out, true
}

// isPublic tells whether the operation declares `security: []` (or only an
// empty requirement, which OpenAPI also reads as anonymous access).
func (op operation) isPublic() bool {
	reqs, declared := op.security()
	if !declared {
		return false
	}
	if len(reqs) == 0 {
		return true
	}
	for _, r := range reqs {
		if len(r) == 0 {
			return true
		}
	}
	return false
}

// roles lists the roles required by each security requirement.
func (op operation) roles() []string {
	reqs, _ := op.security()
	seen := map[string]bool{}
	var out []string
	for _, r := range reqs {
		for _, scopes := range r {
			list, _ := scopes.([]any)
			for _, s := range list {
				if str, ok := s.(string); ok && !seen[str] {
					seen[str] = true
					out = append(out, str)
				}
			}
		}
	}
	sort.Strings(out)
	return out
}

// rolesByScheme lists, for every alternative of the security requirements,
// the roles each scheme of that alternative requires. Rights hold only when
// every way in (bearer token, session cookie) requires the role.
func (op operation) rolesByScheme() []map[string][]string {
	reqs, _ := op.security()
	var out []map[string][]string
	for _, r := range reqs {
		alt := map[string][]string{}
		for scheme, scopes := range r {
			list, _ := scopes.([]any)
			roles := []string{}
			for _, v := range list {
				if str, ok := v.(string); ok {
					roles = append(roles, str)
				}
			}
			alt[scheme] = roles
		}
		out = append(out, alt)
	}
	return out
}

// requiresEverywhere tells whether every scheme of every alternative requires the role.
func (op operation) requiresEverywhere(role string) bool {
	alts := op.rolesByScheme()
	if len(alts) == 0 {
		return false
	}
	for _, alt := range alts {
		if len(alt) == 0 {
			return false
		}
		for _, roles := range alt {
			if !contains(roles, role) {
				return false
			}
		}
	}
	return true
}

// errorCodes returns the enumerated error codes (components.schemas.ErrorCode).
func (c *contract) errorCodes() []string {
	node, _ := c.resolve(map[string]any{"$ref": "#/components/schemas/ErrorCode"}).(map[string]any)
	list, _ := node["enum"].([]any)
	var out []string
	for _, v := range list {
		if s, ok := v.(string); ok {
			out = append(out, s)
		}
	}
	return out
}

// concretePath replaces path parameters by a value, for the anonymous inventory.
func concretePath(path, value string) string {
	var b strings.Builder
	for {
		i := strings.Index(path, "{")
		if i < 0 {
			b.WriteString(path)
			return b.String()
		}
		j := strings.Index(path[i:], "}")
		if j < 0 {
			b.WriteString(path)
			return b.String()
		}
		b.WriteString(path[:i])
		b.WriteString(value)
		path = path[i+j+1:]
	}
}
