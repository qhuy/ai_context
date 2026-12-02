// Command conformance is the conformance suite of the starter code
// (core/starter-api-contract): the acceptance criterion of every back, whatever
// its technology. It tests a back over HTTP only, as a black box.
//
//	conformance lint   [--openapi FILE] [--profile core|full]
//	conformance run    [--base-url URL] [--issuer URL] [--openapi FILE] [--profile P] [--log-file FILE]
//	conformance exec   [--openapi FILE] [--profile P] [--work-dir DIR] -- <command that starts the back>
//	conformance issuer [--addr HOST:PORT] [--url-file FILE]
//
// Every flag of run has an environment variable: CONFORMANCE_BASE_URL,
// CONFORMANCE_ISSUER_URL, CONFORMANCE_OPENAPI, CONFORMANCE_PROFILE,
// CONFORMANCE_LOG_FILE, CONFORMANCE_METRICS_URL, CONFORMANCE_METRICS,
// CONFORMANCE_ALLOWED_ORIGIN, CONFORMANCE_ROUTES_FILE. Exit code: 0 conforming, 1 not conforming,
// 2 usage error. docs/starter.md describes the contract and the suite.
package main

import (
	"context"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"os"
	"os/signal"
	"path/filepath"
	"strings"
	"syscall"
	"time"
)

func main() {
	os.Exit(dispatch(os.Args[1:], os.Stdout, os.Stderr))
}

func dispatch(args []string, stdout, stderr io.Writer) int {
	if len(args) == 0 {
		fmt.Fprintln(stderr, "usage: conformance lint|run|exec|issuer [flags] (see docs/starter.md)")
		return 2
	}
	switch args[0] {
	case "lint":
		return cmdLint(args[1:], stdout, stderr)
	case "run":
		return cmdRun(args[1:], stdout, stderr)
	case "exec":
		return cmdExec(args[1:], stdout, stderr)
	case "issuer":
		return cmdIssuer(args[1:], stdout, stderr)
	}
	fmt.Fprintf(stderr, "unknown command %q: expected lint, run, exec or issuer\n", args[0])
	return 2
}

func env(name, fallback string) string {
	if v, ok := os.LookupEnv(name); ok && v != "" {
		return v
	}
	return fallback
}

func checkProfile(p string) error {
	if p != "" && p != "core" && p != "full" {
		return fmt.Errorf("profile must be core or full, got %q", p)
	}
	return nil
}

// parseOnly reads a selection of requirement identifiers; an unknown one, or
// one this mode cannot check (AUT-8 and CTR-4 need exec), is refused.
func parseOnly(v string, execMode bool) (map[string]bool, error) {
	if v == "" {
		return nil, nil
	}
	known := map[string]bool{"CTR-4": true}
	for _, id := range suiteIDs {
		known[id] = true
	}
	out := map[string]bool{}
	for _, id := range strings.Split(v, ",") {
		id = strings.TrimSpace(id)
		switch {
		case !known[id]:
			return nil, fmt.Errorf("--only: unknown requirement %q", id)
		case !execMode && (id == "AUT-8" || id == "CTR-4"):
			return nil, fmt.Errorf("--only: %s is checked by exec only (two issuers, restarts)", id)
		}
		out[id] = true
	}
	if execMode && (out["AUT-8"] || out["CTR-4"]) {
		return nil, nil // the comparison of the passes needs every case
	}
	return out, nil
}

func cmdLint(args []string, stdout, stderr io.Writer) int {
	fs := flag.NewFlagSet("lint", flag.ContinueOnError)
	fs.SetOutput(stderr)
	file := fs.String("openapi", env("CONFORMANCE_OPENAPI", "apps/api/openapi.yaml"), "OpenAPI 3.1 contract")
	profile := fs.String("profile", env("CONFORMANCE_PROFILE", ""), "core or full (default: deduced from the contract)")
	if err := fs.Parse(args); err != nil {
		return 2
	}
	if err := checkProfile(*profile); err != nil {
		fmt.Fprintln(stderr, err)
		return 2
	}
	c, err := loadContract(*file)
	if err != nil {
		fmt.Fprintf(stdout, "FAIL CTR-1 load: %v\nLINT: fail file=%s\n", err, *file)
		return 1
	}
	if runLint(stdout, c, *profile) > 0 {
		return 1
	}
	return 0
}

func cmdRun(args []string, stdout, stderr io.Writer) int {
	fs := flag.NewFlagSet("run", flag.ContinueOnError)
	fs.SetOutput(stderr)
	cfg := config{timeout: 10 * time.Second}
	fs.StringVar(&cfg.baseURL, "base-url", env("CONFORMANCE_BASE_URL", ""), "base URL of the back under test")
	fs.StringVar(&cfg.issuerURL, "issuer", env("CONFORMANCE_ISSUER_URL", ""), "test issuer trusted by the back (conformance issuer)")
	fs.StringVar(&cfg.openapi, "openapi", env("CONFORMANCE_OPENAPI", "apps/api/openapi.yaml"), "OpenAPI 3.1 contract")
	fs.StringVar(&cfg.profile, "profile", env("CONFORMANCE_PROFILE", ""), "core or full (default: deduced from the contract)")
	fs.StringVar(&cfg.logFile, "log-file", env("CONFORMANCE_LOG_FILE", ""), "log file of the back (its standard output)")
	fs.StringVar(&cfg.metricsURL, "metrics-url", env("CONFORMANCE_METRICS_URL", ""), "metrics address of the back")
	metrics := fs.String("metrics", env("CONFORMANCE_METRICS", "on"), "on or off: expected state of the metrics")
	fs.StringVar(&cfg.origin, "origin", env("CONFORMANCE_ALLOWED_ORIGIN", webAppURL), "CORS origin allowed by the back")
	fs.StringVar(&cfg.routesFile, "routes-file", env("CONFORMANCE_ROUTES_FILE", ""), "routes the back wrote at start-up (ROUTES_FILE)")
	only := fs.String("only", "", "comma-separated requirement identifiers to run")
	jsonOut := fs.String("json", "", "write the results as JSON to this file")
	if err := fs.Parse(args); err != nil {
		return 2
	}
	if cfg.baseURL == "" || cfg.issuerURL == "" {
		fmt.Fprintln(stderr, "run: CONFORMANCE_BASE_URL and CONFORMANCE_ISSUER_URL are required")
		return 2
	}
	if err := checkProfile(cfg.profile); err != nil {
		fmt.Fprintln(stderr, err)
		return 2
	}
	cfg.metricsOn = *metrics != "off"
	var err error
	if cfg.only, err = parseOnly(*only, false); err != nil {
		fmt.Fprintln(stderr, err)
		return 2
	}
	cfg.issuerLabel = cfg.issuerURL
	c, err := loadContract(cfg.openapi)
	if err != nil {
		fmt.Fprintf(stdout, "FAIL CTR-1 load: %v\nCONFORMANCE: fail\n", err)
		return 1
	}
	s := newSuite(cfg, c, stdout)
	ok := s.run(allCases())
	if *jsonOut != "" {
		raw, _ := json.MarshalIndent(s.results, "", "  ")
		if err := os.WriteFile(*jsonOut, raw, 0o644); err != nil {
			fmt.Fprintln(stderr, err)
			return 2
		}
	}
	if !ok {
		return 1
	}
	return 0
}

func cmdExec(args []string, stdout, stderr io.Writer) int {
	fs := flag.NewFlagSet("exec", flag.ContinueOnError)
	fs.SetOutput(stderr)
	cfg := execConfig{}
	fs.StringVar(&cfg.openapi, "openapi", env("CONFORMANCE_OPENAPI", "apps/api/openapi.yaml"), "OpenAPI 3.1 contract")
	fs.StringVar(&cfg.profile, "profile", env("CONFORMANCE_PROFILE", ""), "core or full (default: deduced from the contract)")
	fs.StringVar(&cfg.workDir, "work-dir", "", "directory of the logs (default: a new temporary directory)")
	fs.StringVar(&cfg.origin, "origin", env("CONFORMANCE_ALLOWED_ORIGIN", webAppURL), "CORS origin given to the back")
	fs.DurationVar(&cfg.readyTimeout, "ready-timeout", 60*time.Second, "time allowed for GET /readyz to answer 200")
	only := fs.String("only", "", "comma-separated requirement identifiers to run")
	if err := fs.Parse(args); err != nil {
		return 2
	}
	cfg.command = fs.Args()
	if len(cfg.command) == 0 {
		fmt.Fprintln(stderr, "exec: give the command that starts the back after --")
		return 2
	}
	if err := checkProfile(cfg.profile); err != nil {
		fmt.Fprintln(stderr, err)
		return 2
	}
	var err error
	if cfg.only, err = parseOnly(*only, true); err != nil {
		fmt.Fprintln(stderr, err)
		return 2
	}
	if cfg.workDir == "" {
		dir, err := os.MkdirTemp("", "conformance-")
		if err != nil {
			fmt.Fprintln(stderr, err)
			return 2
		}
		cfg.workDir = dir
	}
	if abs, err := filepath.Abs(cfg.workDir); err == nil {
		cfg.workDir = abs
	}
	return runExec(cfg, stdout)
}

func cmdIssuer(args []string, stdout, stderr io.Writer) int {
	fs := flag.NewFlagSet("issuer", flag.ContinueOnError)
	fs.SetOutput(stderr)
	addr := fs.String("addr", "127.0.0.1:8090", "listen address (127.0.0.1 only: test keys, test tokens)")
	urlFile := fs.String("url-file", "", "write the base URL to this file once listening")
	if err := fs.Parse(args); err != nil {
		return 2
	}
	if !strings.HasPrefix(*addr, "127.0.0.1:") && !strings.HasPrefix(*addr, "localhost:") {
		fmt.Fprintln(stderr, "issuer: listens on 127.0.0.1 only")
		return 2
	}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	if err := serveIssuer(ctx, *addr, *urlFile, stdout); err != nil && !errors.Is(err, context.Canceled) {
		fmt.Fprintln(stderr, err)
		return 1
	}
	return 0
}
