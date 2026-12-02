package main

import (
	"fmt"
	"io"
	"regexp"
	"sort"
	"strings"

	"github.com/pb33f/libopenapi"
	"github.com/pb33f/libopenapi-validator/schema_validation"
)

// finding is one failed rule of the linter, under a requirement identifier.
type finding struct{ id, rule, msg string }

// publicReference is the set of operations the reference contract declares
// public (AUT-2): any other public operation must give its reason in
// `x-public-reason`.
var publicReference = map[string]bool{}

func init() {
	for _, r := range referenceRoutes {
		if r.public {
			publicReference[r.String()] = true
		}
	}
}

var openapi31 = regexp.MustCompile(`^3\.1\.\d+$`)

// lintContract checks the contract and returns its findings, sorted.
// profile is core or full; empty means deduced from the contract.
func lintContract(c *contract, profile string) []finding {
	var out []finding
	add := func(id, rule, format string, args ...any) {
		out = append(out, finding{id, rule, fmt.Sprintf(format, args...)})
	}
	version, _ := c.doc["openapi"].(string)
	if !openapi31.MatchString(version) {
		add("CTR-1", "version", "openapi is %q, expected 3.1.x", version)
	}
	out = append(out, schemaFindings(c)...)

	ops := c.operations()
	schemes, _ := c.resolve(c.pointerOr("#/components/securitySchemes")).(map[string]any)
	ids := map[string]string{}
	for _, op := range ops {
		id, _ := op.node["operationId"].(string)
		if id == "" {
			add("CTR-1", "operationId", "%s has no operationId", op)
		} else if other, dup := ids[id]; dup {
			add("CTR-1", "operationId", "%s and %s share the operationId %s", other, op, id)
		} else {
			ids[id] = op.String()
		}
		reqs, declared := op.security()
		if !declared {
			add("CTR-1", "security", "%s declares no security of its own (rights must be explicit, never inherited)", op)
			continue
		}
		for _, r := range reqs {
			for name := range r {
				if _, ok := schemes[name]; !ok {
					add("CTR-1", "security", "%s uses the unknown security scheme %s", op, name)
				}
			}
		}
		responses, _ := op.node["responses"].(map[string]any)
		if op.isPublic() {
			if !publicReference[op.String()] {
				if reason, _ := op.node["x-public-reason"].(string); strings.TrimSpace(reason) == "" {
					add("AUT-2", "public", "%s is public but is not a reference public route and gives no x-public-reason", op)
				}
			}
		} else {
			for _, alt := range op.rolesByScheme() {
				for scheme, roles := range alt {
					if len(roles) == 0 {
						add("CTR-1", "rights", "%s: the alternative %s names no required role (every way in must require one)", op, scheme)
					}
				}
			}
			for _, code := range []string{"401", "403"} {
				if _, ok := responses[code]; !ok {
					add("CTR-1", "responses", "%s is protected but does not document %s", op, code)
				}
			}
			if r, ok := c.resolve(responses["401"]).(map[string]any); ok {
				if h, _ := r["headers"].(map[string]any); h["WWW-Authenticate"] == nil {
					add("CTR-1", "responses", "%s: response 401 does not document WWW-Authenticate", op)
				}
			}
		}
		out = append(out, redirectFindings(c, op, responses)...)
		out = append(out, errorResponseFindings(c, op, responses)...)
		out = append(out, bodyFindings(c, op)...)
		out = append(out, paginationFindings(c, op, responses)...)
	}
	out = append(out, problemFindings(c)...)
	out = append(out, inventoryFindings(c, profile)...)
	sort.SliceStable(out, func(i, j int) bool { return out[i].id < out[j].id })
	return out
}

// redirectFindings: a response given by reference carries nothing else than
// summary and description (OpenAPI 3.1 ignores the other siblings of $ref, so
// a header written there documents nothing), and every redirection documents
// its Location header as required.
func redirectFindings(c *contract, op operation, responses map[string]any) []finding {
	var out []finding
	codes := make([]string, 0, len(responses))
	for code := range responses {
		codes = append(codes, code)
	}
	sort.Strings(codes)
	for _, code := range codes {
		raw, _ := responses[code].(map[string]any)
		if _, isRef := raw["$ref"]; isRef {
			for key := range raw {
				if key != "$ref" && key != "summary" && key != "description" {
					out = append(out, finding{"CTR-1", "responses", fmt.Sprintf("%s: response %s is a reference with a sibling %q, which OpenAPI 3.1 ignores", op, code, key)})
				}
			}
		}
		if len(code) != 3 || code[0] != '3' {
			continue
		}
		r, _ := c.resolve(responses[code]).(map[string]any)
		headers, _ := r["headers"].(map[string]any)
		location, _ := c.resolve(headers["Location"]).(map[string]any)
		if required, _ := location["required"].(bool); !required {
			out = append(out, finding{"CTR-1", "responses", fmt.Sprintf("%s: redirection %s does not document a required Location header", op, code)})
		}
	}
	return out
}

func (c *contract) pointerOr(ref string) any {
	v, _ := c.pointer(ref)
	return v
}

// schemaFindings validates the document against the official OpenAPI 3.1
// schema embedded in libopenapi and checks that every reference resolves.
func schemaFindings(c *contract) []finding {
	doc, err := libopenapi.NewDocument(c.raw)
	if err != nil {
		return []finding{{"CTR-1", "schema", "not an OpenAPI document: " + err.Error()}}
	}
	var out []finding
	if valid, errs := schema_validation.ValidateOpenAPIDocument(doc); !valid {
		for _, e := range errs {
			if len(e.SchemaValidationErrors) == 0 {
				out = append(out, finding{"CTR-1", "schema", strings.TrimSpace(e.Message + ": " + e.Reason)})
			}
			for _, f := range e.SchemaValidationErrors {
				out = append(out, finding{"CTR-1", "schema", fmt.Sprintf("%s (line %d): %s", f.FieldPath, f.Line, f.Reason)})
			}
		}
	}
	if _, err := doc.BuildV3Model(); err != nil {
		out = append(out, finding{"CTR-1", "references", strings.ReplaceAll(err.Error(), "\n", "; ")})
	}
	return out
}

// errorResponseFindings: every error response is application/problem+json
// with the single Problem schema (CTR-3, single error format).
func errorResponseFindings(c *contract, op operation, responses map[string]any) []finding {
	var out []finding
	for code, raw := range responses {
		if !(code == "default" || strings.HasPrefix(code, "4") || strings.HasPrefix(code, "5")) {
			continue
		}
		resp, _ := c.resolve(raw).(map[string]any)
		content, _ := resp["content"].(map[string]any)
		media, _ := content["application/problem+json"].(map[string]any)
		schema, _ := media["schema"].(map[string]any)
		if len(content) != 1 || schema["$ref"] != "#/components/schemas/Problem" {
			out = append(out, finding{"CTR-3", "errors", fmt.Sprintf("%s: response %s is not application/problem+json with #/components/schemas/Problem only", op, code)})
		}
	}
	if _, ok := responses["default"]; !ok {
		out = append(out, finding{"CTR-3", "errors", fmt.Sprintf("%s has no default error response", op)})
	}
	return out
}

// problemFindings: the Problem schema and its enumerated codes (CTR-3).
func problemFindings(c *contract) []finding {
	var out []finding
	problem, _ := c.resolve(c.pointerOr("#/components/schemas/Problem")).(map[string]any)
	required := map[string]bool{}
	list, _ := problem["required"].([]any)
	for _, r := range list {
		required[fmt.Sprint(r)] = true
	}
	for _, f := range []string{"type", "title", "status", "code"} {
		if !required[f] {
			out = append(out, finding{"CTR-3", "problem", "components.schemas.Problem does not require " + f})
		}
	}
	props, _ := problem["properties"].(map[string]any)
	if code, _ := props["code"].(map[string]any); code["$ref"] != "#/components/schemas/ErrorCode" {
		out = append(out, finding{"CTR-3", "problem", "Problem.code does not reference #/components/schemas/ErrorCode"})
	}
	codes := c.errorCodes()
	if len(codes) == 0 {
		out = append(out, finding{"CTR-3", "codes", "components.schemas.ErrorCode enumerates no error code"})
	}
	for _, want := range []string{"unauthenticated", "forbidden", "csrf_failed", "not_found", "validation_failed", "invalid_cursor", "rate_limited", "internal_error"} {
		if !contains(codes, want) {
			out = append(out, finding{"CTR-3", "codes", "ErrorCode does not enumerate " + want})
		}
	}
	return out
}

// bodyFindings: request bodies are JSON objects that refuse unknown fields (SEC-1).
func bodyFindings(c *contract, op operation) []finding {
	body, _ := c.resolve(op.node["requestBody"]).(map[string]any)
	if body == nil {
		return nil
	}
	content, _ := body["content"].(map[string]any)
	media, _ := content["application/json"].(map[string]any)
	schema, _ := c.resolve(media["schema"]).(map[string]any)
	if len(content) != 1 || schema == nil || schema["additionalProperties"] != false {
		return []finding{{"SEC-1", "body", fmt.Sprintf("%s: request body is not a single application/json object with additionalProperties: false", op)}}
	}
	return nil
}

// paginationFindings: a list (200 with items and nextCursor) takes cursor and a
// bounded limit (CTR-3).
func paginationFindings(c *contract, op operation, responses map[string]any) []finding {
	if op.method != "get" {
		return nil
	}
	resp, _ := c.resolve(responses["200"]).(map[string]any)
	content, _ := resp["content"].(map[string]any)
	media, _ := content["application/json"].(map[string]any)
	schema, _ := c.resolve(media["schema"]).(map[string]any)
	props, _ := schema["properties"].(map[string]any)
	if props["items"] == nil {
		return nil
	}
	var out []finding
	if props["nextCursor"] == nil {
		out = append(out, finding{"CTR-3", "pagination", fmt.Sprintf("%s returns items without nextCursor", op)})
	}
	params := map[string]map[string]any{}
	for _, list := range []any{op.pathItem["parameters"], op.node["parameters"]} {
		items, _ := list.([]any)
		for _, p := range items {
			if m, ok := c.resolve(p).(map[string]any); ok {
				params[fmt.Sprint(m["name"])] = m
			}
		}
	}
	if p := params["cursor"]; p == nil || p["in"] != "query" {
		out = append(out, finding{"CTR-3", "pagination", fmt.Sprintf("%s returns a list without the query parameter cursor", op)})
	}
	limit := params["limit"]
	schemaLimit, _ := limit["schema"].(map[string]any)
	if limit == nil || schemaLimit["maximum"] == nil || schemaLimit["minimum"] == nil {
		out = append(out, finding{"CTR-3", "pagination", fmt.Sprintf("%s returns a list without a bounded limit parameter", op)})
	}
	return out
}

// inventoryFindings compares the contract to the reference inventory of the
// profile: every reference route present, with the same public or protected
// status and the same role (CTR-2).
func inventoryFindings(c *contract, profile string) []finding {
	if profile == "" {
		profile = c.profile()
	}
	var out []finding
	for _, r := range routesFor(profile) {
		op, ok := c.find(r.method, r.path)
		switch {
		case !ok:
			out = append(out, finding{"CTR-2", "inventory", fmt.Sprintf("reference route %s is missing (profile %s)", r, profile)})
		case r.public && !op.isPublic():
			out = append(out, finding{"CTR-2", "rights", fmt.Sprintf("%s must be public (security: [])", r)})
		case !r.public && op.isPublic():
			out = append(out, finding{"CTR-2", "rights", fmt.Sprintf("%s must be protected, it is declared public", r)})
		case !r.public && !op.requiresEverywhere(r.role):
			out = append(out, finding{"CTR-2", "rights", fmt.Sprintf("%s must require the role %s in every security alternative, it declares %v", r, r.role, op.rolesByScheme())})
		}
	}
	return out
}

func contains(list []string, s string) bool {
	for _, v := range list {
		if v == s {
			return true
		}
	}
	return false
}

// runLint prints one line per finding and the final verdict; it returns the
// number of findings.
func runLint(w io.Writer, c *contract, profile string) int {
	effective := profile
	if effective == "" {
		effective = c.profile()
	}
	findings := lintContract(c, profile)
	failed := map[string]bool{}
	for _, f := range findings {
		fmt.Fprintf(w, "FAIL %s %s: %s\n", f.id, f.rule, f.msg)
		failed[f.id] = true
	}
	for _, id := range []string{"CTR-1", "CTR-2", "CTR-3", "AUT-2", "SEC-1"} {
		if !failed[id] {
			fmt.Fprintf(w, "PASS %s contract rules\n", id)
		}
	}
	verdict := "ok"
	if len(findings) > 0 {
		verdict = "fail"
	}
	fmt.Fprintf(w, "LINT: %s profile=%s routes=%d operations=%d findings=%d file=%s\n",
		verdict, effective, len(routesFor(effective)), len(c.operations()), len(findings), c.file)
	return len(findings)
}
