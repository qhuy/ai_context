package main

import (
	"bytes"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"runtime"
	"slices"
	"strconv"
	"strings"
	"testing"
	"time"

	"api/internal/platform/dbtest"
	"api/internal/platform/oidctest"
)

// TestConformance runs the conformance suite of the project (infra/conformance,
// the acceptance criterion of the back, CTR-4) against this back, on a schema
// of its own in the test database: `make conformance` (and `make check`) runs
// it with CONFORMANCE=1 and the profile deduced from apps/api/openapi.yaml.
func TestConformance(t *testing.T) {
	if os.Getenv("CONFORMANCE") != "1" {
		t.Skip("run by `make conformance` (CONFORMANCE=1)")
	}
	suite := os.Getenv("CONFORMANCE_SUITE_DIR")
	if suite == "" {
		suite = filepath.Join("..", "..", "..", "..", "infra", "conformance")
	}
	dbURL := dbtest.URL(t)
	bin := buildBinary(t)
	// A binary of the suite per system and architecture: one built on this
	// machine never runs in the toolchain container, and the reverse.
	args := []string{"--no-print-directory", "-C", suite, "exec", "BACK_CMD=" + filepath.ToSlash(bin),
		"BIN=bin/conformance-" + runtime.GOOS + "-" + runtime.GOARCH}
	if p := os.Getenv("CONFORMANCE_PROFILE"); p != "" {
		args = append(args, "CONFORMANCE_PROFILE="+p)
	}
	cmd := exec.Command("make", args...)
	cmd.Env = append(os.Environ(), "DATABASE_URL="+dbURL)
	var report bytes.Buffer
	cmd.Stdout, cmd.Stderr = io.MultiWriter(os.Stdout, &report), os.Stderr
	if err := cmd.Run(); err != nil {
		t.Fatalf("conformance suite: %v (the report above names every failing case)", err)
	}
	// PRF-1: the launcher measures each start until /readyz answers 200.
	timings := regexp.MustCompile(`(?m)^TIMING issuer=(\S+) ready=([0-9.]+)s`).FindAllStringSubmatch(report.String(), -1)
	if len(timings) == 0 {
		t.Fatal("no TIMING line in the report: start-up time not measured")
	}
	ref := loadReference(t)
	var lines []string
	for _, m := range timings {
		ready, _ := strconv.ParseFloat(m[2], 64)
		lines = append(lines, fmt.Sprintf("issuer=%s ready_s=%s", m[1], m[2]))
		if ready >= ref.MaxReadySeconds {
			t.Errorf("issuer %s: ready after %ss, want less than %.1f s (PRF-1)", m[1], m[2], ref.MaxReadySeconds)
		}
	}
	t.Logf("PRF-1: arch=%s %s", runtime.GOARCH, strings.Join(lines, ", "))
	// PRF-1 against a reference: medians of startRuns starts, nothing else
	// running, compared with no margin beside the tolerance (the launcher of the
	// suite polls every 50 ms, too coarse for that: its times only face the
	// ceiling above). A start time only compares on one machine:
	//   - PERF_BASELINE_BIN (the CI builds it from the base version, on the same
	//     runner): both versions start in turn; failing in CI beyond +20 %;
	//   - testdata/perf-reference.json: measured on the workstation of the lot,
	//     enforced only there, with PERF_ENFORCE=1.
	env := startEnv(t, dbURL)
	if base := os.Getenv("PERF_BASELINE_BIN"); base != "" {
		head, before := pairedMedians(startRuns, func() time.Duration { return startOnce(t, bin, env) },
			func() time.Duration { return startOnce(t, base, env) })
		lines = append(lines, fmt.Sprintf("median_of=%d ready_s=%.4f base_ready_s=%.4f", startRuns, head.Seconds(), before.Seconds()))
		checkReference(t, fmt.Sprintf("PRF-1 ready time against the base version, median of %d starts (s)", startRuns),
			head.Seconds(), before.Seconds(), ref.Tolerance)
	} else {
		median := medianStart(startRuns, func() time.Duration { return startOnce(t, bin, env) })
		lines = append(lines, fmt.Sprintf("median_of=%d ready_s=%.4f", startRuns, median.Seconds()))
		name := fmt.Sprintf("PRF-1 ready time, median of %d starts (s), reference of the workstation of the lot", startRuns)
		err := againstReference(name, median.Seconds(), ref.Arch[runtime.GOARCH].ReadySeconds, ref.Tolerance)
		switch {
		case err != nil && os.Getenv("PERF_ENFORCE") == "1":
			t.Error(err)
		case err != nil:
			t.Logf("not enforced (PERF_ENFORCE=1 on the workstation that measured it; the CI compares with the base version): %v", err)
		default:
			t.Logf("%s: %.4f, reference %.4f", name, median.Seconds(), ref.Arch[runtime.GOARCH].ReadySeconds)
		}
		if os.Getenv("CI") == "true" {
			t.Log("PRF-1: no PERF_BASELINE_BIN (no base version with this back): only the ceiling applies in this CI run")
		}
	}
	if f := os.Getenv("PERF_REPORT"); f != "" {
		if err := os.WriteFile(f, []byte(strings.Join(lines, "\n")+"\n"), 0o600); err != nil {
			t.Fatal(err)
		}
	}
}

// startRuns: starts of the back timed for the PRF-1 reference.
const startRuns = 9

// startEnv is the environment of the timed starts.
func startEnv(t *testing.T, dbURL string) []string {
	t.Helper()
	idp := oidctest.New(t, "app-api", "app")
	return []string{"DATABASE_URL=" + dbURL, "OIDC_ISSUER=" + idp.URL, "OIDC_AUDIENCE=app-api", "OIDC_CLIENT_ID=app",
		"WEB_APP_URL=http://localhost:3000", "METRICS_ENABLED=false"}
}

// startOnce starts bin, waits until /readyz answers 200, stops it, and
// returns the time it took to be ready.
func startOnce(t *testing.T, bin string, env []string) time.Duration {
	t.Helper()
	p := start(t, bin, env...)
	p.stop()
	return p.ready
}

// medianStart returns the median of n starts.
func medianStart(n int, startOne func() time.Duration) time.Duration {
	starts := make([]time.Duration, 0, n)
	for range n {
		starts = append(starts, startOne())
	}
	slices.Sort(starts)
	return starts[len(starts)/2]
}

// pairedMedians starts both versions n times, in turn (base first, then this
// version first, and so on), and returns the median of each.
func pairedMedians(n int, head, base func() time.Duration) (time.Duration, time.Duration) {
	var heads, bases []time.Duration
	for i := range n {
		if i%2 == 0 {
			bases, heads = append(bases, base()), append(heads, head())
		} else {
			heads, bases = append(heads, head()), append(bases, base())
		}
	}
	slices.Sort(heads)
	slices.Sort(bases)
	return heads[len(heads)/2], bases[len(bases)/2]
}
