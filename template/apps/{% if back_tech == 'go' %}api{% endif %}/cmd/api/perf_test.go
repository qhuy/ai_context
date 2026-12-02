package main

import (
	"encoding/json"
	"fmt"
	"os"
	"runtime"
	"strings"
	"testing"
	"time"
)

// Performance references (cahier § 6.5, PRF-1, PRF-3): measured in the lot,
// kept in testdata/perf-reference.json per architecture. The absolute
// ceilings always apply; the comparison with the reference (+20 % at most)
// fails in CI (CI=true, or PERF_ENFORCE=1) and is reported elsewhere, since a
// reference only holds for the kind of machine that measured it.

type archReference struct {
	ImageBytes        float64 `json:"image_bytes"`
	IdleGoMemoryBytes float64 `json:"idle_go_memory_bytes"`
	ReadySeconds      float64 `json:"ready_seconds"`
}

type perfReference struct {
	Tolerance       float64                  `json:"tolerance"`
	MaxImageBytes   float64                  `json:"max_image_bytes"`
	MaxReadySeconds float64                  `json:"max_ready_seconds"`
	Arch            map[string]archReference `json:"arch"`
}

func loadReference(t *testing.T) perfReference {
	t.Helper()
	raw, err := os.ReadFile("testdata/perf-reference.json")
	if err != nil {
		t.Fatal(err)
	}
	var ref perfReference
	if err := json.Unmarshal(raw, &ref); err != nil {
		t.Fatal(err)
	}
	if ref.Tolerance <= 0 || ref.MaxImageBytes <= 0 || ref.MaxReadySeconds <= 0 {
		t.Fatal("testdata/perf-reference.json: tolerance and ceilings are required")
	}
	return ref
}

// againstReference returns an error when measured exceeds reference by more
// than the tolerance, with no other margin (a noisy measure is stabilized by
// repeating it, never widened); a missing reference is an error too.
func againstReference(name string, measured, reference, tolerance float64) error {
	if reference <= 0 {
		return fmt.Errorf("%s: no reference for this architecture (measured %.4g): record it in testdata/perf-reference.json", name, measured)
	}
	if limit := reference * (1 + tolerance); measured > limit {
		return fmt.Errorf("%s: %.4g, more than %.0f %% above the reference %.4g", name, measured, tolerance*100, reference)
	}
	return nil
}

// checkReference applies againstReference: an error fails the test in CI,
// and is logged otherwise.
func checkReference(t *testing.T, name string, measured, reference, tolerance float64) {
	t.Helper()
	err := againstReference(name, measured, reference, tolerance)
	switch {
	case err == nil:
		t.Logf("%s: %.4g, reference %.4g", name, measured, reference)
	case os.Getenv("CI") == "true" || os.Getenv("PERF_ENFORCE") == "1":
		t.Error(err)
	default:
		t.Logf("not enforced outside CI (CI=true or PERF_ENFORCE=1 enforces it): %v", err)
	}
}

// TestPerfComparisonRefusesARegression: the comparison refuses a measure
// beyond +20 % and a missing reference, and accepts the measure itself.
func TestPerfComparisonRefusesARegression(t *testing.T) {
	ref := loadReference(t)
	if err := againstReference("x", 1.21, 1, ref.Tolerance); err == nil {
		t.Fatal("a measure 21 % above the reference must be refused")
	}
	if err := againstReference("x", 1.2, 1, ref.Tolerance); err != nil {
		t.Fatalf("a measure 20 %% above the reference is within the tolerance: %v", err)
	}
	if err := againstReference("x", 1, 0, ref.Tolerance); err == nil {
		t.Fatal("a missing reference must be refused")
	}
	if err := againstReference("ready", 0.0605, 0.05, ref.Tolerance); err == nil {
		t.Fatal("a start 21 % slower than a 50 ms reference must be refused: no absolute margin")
	}
	var raw map[string]any
	if b, err := os.ReadFile("testdata/perf-reference.json"); err != nil || json.Unmarshal(b, &raw) != nil {
		t.Fatal("testdata/perf-reference.json unreadable")
	}
	for key := range raw {
		if key != "_comment" && key != "tolerance" && key != "max_image_bytes" && key != "max_ready_seconds" && key != "arch" {
			t.Errorf("testdata/perf-reference.json: unexpected key %q (no margin beside the tolerance)", key)
		}
	}
	for _, arch := range []string{"arm64", "amd64"} {
		r := ref.Arch[arch]
		if r.ImageBytes <= 0 || r.IdleGoMemoryBytes <= 0 || r.ReadySeconds <= 0 {
			t.Errorf("%s: every reference must be a measure (image, idle Go memory, ready time)", arch)
		}
	}
	if _, ok := ref.Arch[runtime.GOARCH]; !ok {
		t.Logf("no reference for the architecture of this machine (%s)", runtime.GOARCH)
	}
}

// TestPairedStartsCompareOnTheSameMachine: the base version and this one
// start in turn (so that a slower moment of the machine weighs on both); a
// start 21 % slower than the base is refused, 20 % is accepted.
func TestPairedStartsCompareOnTheSameMachine(t *testing.T) {
	var order []string
	fake := func(name string, d time.Duration) func() time.Duration {
		return func() time.Duration { order = append(order, name); return d }
	}
	head, base := pairedMedians(4, fake("head", 121*time.Millisecond), fake("base", 100*time.Millisecond))
	if strings.Join(order, " ") != "base head head base base head head base" {
		t.Fatalf("starts are not taken in turn: %v", order)
	}
	if err := againstReference("ready", head.Seconds(), base.Seconds(), 0.2); err == nil {
		t.Fatal("a start 21 % slower than the base version must be refused")
	}
	head, base = pairedMedians(3, fake("head", 120*time.Millisecond), fake("base", 100*time.Millisecond))
	if err := againstReference("ready", head.Seconds(), base.Seconds(), 0.2); err != nil {
		t.Fatalf("20 %% slower is within the tolerance: %v", err)
	}
}
