package main

import (
	"encoding/json"
	"fmt"
	"go/ast"
	"go/parser"
	"go/token"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
	"testing"
)

// Static architecture checks (ARC-2, ARC-3), run by `make lint`: they read the
// import graph (go list) and the syntax of the sources, never run the code.
// Rules of .ai/rules/tech-go.md:
//   - a domain (internal/<domain>) never imports another domain;
//   - internal/platform and internal/auth import no domain, and platform does
//     not import auth;
//   - service.go knows neither net/http nor pgx; http.go never reaches pgx;
//   - every constructor of a domain is wired in cmd/api (single composition
//     point); no pkg/ directory.

const module = "api"

type pkg struct {
	ImportPath string
	Dir        string
	Imports    []string
	GoFiles    []string
}

func listPackages(t *testing.T) []pkg {
	t.Helper()
	cmd := exec.Command("go", "list", "-json", "./...")
	cmd.Dir = moduleRoot(t)
	out, err := cmd.Output()
	if err != nil {
		t.Fatalf("go list: %v", err)
	}
	var pkgs []pkg
	dec := json.NewDecoder(strings.NewReader(string(out)))
	for {
		var p pkg
		if err := dec.Decode(&p); err == io.EOF {
			break
		} else if err != nil {
			t.Fatalf("go list output: %v", err)
		}
		pkgs = append(pkgs, p)
	}
	return pkgs
}

func moduleRoot(t *testing.T) string {
	t.Helper()
	dir, err := filepath.Abs("../..")
	if err != nil {
		t.Fatal(err)
	}
	return dir
}

// layer returns the kind and the domain name of an import path of the module.
func layer(path string) (kind, name string) {
	rest, ok := strings.CutPrefix(path, module+"/internal/")
	if !ok {
		return "outside", ""
	}
	top := strings.Split(rest, "/")[0]
	switch top {
	case "platform", "auth":
		return top, top
	}
	return "domain", top
}

// importViolations lists the forbidden imports of pkgs (the witness test of
// tests/unit/test-starter-go-api.sh plants one and expects this check to fail).
func importViolations(pkgs []pkg) []string {
	var out []string
	for _, p := range pkgs {
		kind, name := layer(p.ImportPath)
		for _, imp := range p.Imports {
			if !strings.HasPrefix(imp, module+"/") {
				continue
			}
			ikind, iname := layer(imp)
			switch {
			case strings.HasPrefix(imp, module+"/cmd/"):
				out = append(out, p.ImportPath+" imports the entry point "+imp)
			case kind == "domain" && ikind == "domain" && iname != name:
				out = append(out, p.ImportPath+" imports another domain "+imp+": declare an interface in the consumer, wire it in cmd/api")
			case (kind == "platform" || kind == "auth") && ikind == "domain":
				out = append(out, p.ImportPath+" ("+kind+") imports the domain "+imp)
			case kind == "platform" && ikind == "auth":
				out = append(out, p.ImportPath+" (platform) imports internal/auth")
			}
		}
	}
	return out
}

func TestArchitectureImports(t *testing.T) {
	pkgs := listPackages(t)
	if len(pkgs) < 5 {
		t.Fatalf("go list found %d packages: the check would prove nothing", len(pkgs))
	}
	for _, v := range importViolations(pkgs) {
		t.Error(v)
	}
	if _, err := os.Stat(filepath.Join(moduleRoot(t), "pkg")); err == nil {
		t.Error("pkg/ is forbidden unless the module really exports code (tech-go.md)")
	}
}

func TestImportViolationsAreDetected(t *testing.T) {
	planted := []pkg{
		{ImportPath: "api/internal/users", Imports: []string{"api/internal/notes"}},
		{ImportPath: "api/internal/platform/web", Imports: []string{"api/internal/users"}},
		{ImportPath: "api/internal/auth", Imports: []string{"api/internal/notes"}},
		{ImportPath: "api/internal/platform/db", Imports: []string{"api/internal/auth"}},
		{ImportPath: "api/internal/notes", Imports: []string{"api/cmd/api"}},
		{ImportPath: "api/internal/notes", Imports: []string{"api/internal/auth", "api/internal/platform/page", "api/internal/notes/sub"}},
	}
	if got := importViolations(planted); len(got) != 5 {
		t.Fatalf("expected the 5 planted violations only, got %d: %v", len(got), got)
	}
}

// fileImports returns the imports of a Go file.
func fileImports(t *testing.T, file string) []string {
	t.Helper()
	f, err := parser.ParseFile(token.NewFileSet(), file, nil, parser.ImportsOnly)
	if err != nil {
		t.Fatal(err)
	}
	var out []string
	for _, imp := range f.Imports {
		path, _ := strconv.Unquote(imp.Path.Value)
		out = append(out, path)
	}
	return out
}

func TestArchitectureLayers(t *testing.T) {
	forbidden := map[string][]string{
		"service.go": {"net/http", "github.com/jackc/pgx"},
		"http.go":    {"github.com/jackc/pgx"},
	}
	checked := 0
	for _, p := range listPackages(t) {
		if kind, _ := layer(p.ImportPath); kind != "domain" {
			continue
		}
		for _, f := range p.GoFiles {
			banned, ok := forbidden[f]
			if !ok {
				continue
			}
			checked++
			for _, imp := range fileImports(t, filepath.Join(p.Dir, f)) {
				for _, b := range banned {
					if imp == b || strings.HasPrefix(imp, b+"/") {
						t.Errorf("%s/%s imports %s: %s", p.ImportPath, f, imp, layerRule(f))
					}
				}
			}
		}
	}
	if checked == 0 {
		t.Fatal("no service.go nor http.go found in any domain: the check would prove nothing")
	}
}

func layerRule(file string) string {
	if file == "service.go" {
		return "the service knows neither net/http nor pgx"
	}
	return "a handler goes through the store interface, never pgx"
}

// TestEveryConstructorIsWired: each exported New... of a domain is called from
// cmd/api, the single composition point (a service or store that exists but
// is not wired is a defect, tech-go.md).
func TestEveryConstructorIsWired(t *testing.T) {
	wired := map[string]bool{} // "users.NewService"
	fset := token.NewFileSet()
	files, _ := filepath.Glob("*.go")
	for _, file := range files {
		if strings.HasSuffix(file, "_test.go") {
			continue
		}
		f, err := parser.ParseFile(fset, file, nil, 0)
		if err != nil {
			t.Fatal(err)
		}
		ast.Inspect(f, func(n ast.Node) bool {
			if sel, ok := n.(*ast.SelectorExpr); ok {
				if id, ok := sel.X.(*ast.Ident); ok {
					wired[id.Name+"."+sel.Sel.Name] = true
				}
			}
			return true
		})
	}
	count := 0
	for _, p := range listPackages(t) {
		if kind, name := layer(p.ImportPath); kind != "domain" || p.ImportPath != module+"/internal/"+name {
			continue
		}
		for _, file := range p.GoFiles {
			f, err := parser.ParseFile(fset, filepath.Join(p.Dir, file), nil, 0)
			if err != nil {
				t.Fatal(err)
			}
			for _, d := range f.Decls {
				fn, ok := d.(*ast.FuncDecl)
				if !ok || fn.Recv != nil || !strings.HasPrefix(fn.Name.Name, "New") || slices.Contains([]string{"New"}, fn.Name.Name) {
					continue // New is the constructor of the sqlc queries, used by the stores
				}
				count++
				if !wired[f.Name.Name+"."+fn.Name.Name] {
					t.Errorf("%s.%s is never wired in cmd/api", f.Name.Name, fn.Name.Name)
				}
			}
		}
	}
	if count == 0 {
		t.Fatal("no domain constructor found: the check would prove nothing")
	}
}

// sqlViolations lists, in the Go files of dir, the calls Exec, Query and
// QueryRow whose SQL text (the argument after the context) is not a string
// literal nor a constant of the package: SQL built by concatenation or
// formatting (SEC-2). gosec only knows database/sql; this check covers pgx. A
// dynamic identifier, sanitized and allow-listed, carries the comment
// "sql: sanitized identifier" on its line.
func sqlViolations(t *testing.T, dir string, files []string) []string {
	t.Helper()
	fset := token.NewFileSet()
	consts := map[string]bool{}
	parsed := map[string]*ast.File{}
	for _, name := range files {
		f, err := parser.ParseFile(fset, filepath.Join(dir, name), nil, parser.ParseComments)
		if err != nil {
			t.Fatal(err)
		}
		parsed[name] = f
		for _, d := range f.Decls {
			if g, ok := d.(*ast.GenDecl); ok && g.Tok == token.CONST {
				for _, s := range g.Specs {
					for _, n := range s.(*ast.ValueSpec).Names {
						consts[n.Name] = true
					}
				}
			}
		}
	}
	var out []string
	for name, f := range parsed {
		allowed := map[int]bool{}
		for _, cg := range f.Comments {
			if strings.Contains(cg.Text(), "sql: sanitized identifier") {
				allowed[fset.Position(cg.Pos()).Line] = true
			}
		}
		ast.Inspect(f, func(n ast.Node) bool {
			call, ok := n.(*ast.CallExpr)
			if !ok || len(call.Args) < 2 {
				return true
			}
			sel, ok := call.Fun.(*ast.SelectorExpr)
			if !ok || (sel.Sel.Name != "Exec" && sel.Sel.Name != "Query" && sel.Sel.Name != "QueryRow") {
				return true
			}
			switch arg := call.Args[1].(type) {
			case *ast.BasicLit:
				return true
			case *ast.Ident:
				if consts[arg.Name] {
					return true
				}
			}
			if line := fset.Position(call.Pos()).Line; !allowed[line] {
				out = append(out, fmt.Sprintf("%s:%d: %s with a SQL text that is not a constant", filepath.Join(dir, name), line, sel.Sel.Name))
			}
			return true
		})
	}
	return out
}

func TestNoSQLBuiltByConcatenation(t *testing.T) {
	scanned := 0
	for _, p := range listPackages(t) {
		scanned += len(p.GoFiles)
		for _, v := range sqlViolations(t, p.Dir, p.GoFiles) {
			t.Error(v)
		}
	}
	if scanned == 0 {
		t.Fatal("no Go file scanned: the check would prove nothing")
	}
	dir := t.TempDir()
	planted := "package x\nconst q = `SELECT 1`\nfunc f(db d, id string) {\n" +
		"\tdb.Exec(ctx, q)\n\tdb.Exec(ctx, \"SELECT 2\")\n" +
		"\tdb.Exec(ctx, \"DELETE FROM notes WHERE id = '\"+id+\"'\")\n" +
		"\tdb.Query(ctx, fmt.Sprintf(\"SELECT %s\", id))\n" +
		"\tdb.QueryRow(ctx, \"SELECT \"+id) // sql: sanitized identifier\n}\n"
	if err := os.WriteFile(filepath.Join(dir, "x.go"), []byte(planted), 0o600); err != nil {
		t.Fatal(err)
	}
	if got := sqlViolations(t, dir, []string{"x.go"}); len(got) != 2 {
		t.Fatalf("the two planted concatenations must be found, and only them: %v", got)
	}
}
