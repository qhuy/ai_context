package main

import (
	"fmt"
	"io"
	"net/http"
	"os"
	"os/exec"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"testing"
	"time"
)

// Production image checks (SEC-7, PRF-3, EXP-1), run by `make build` with
// API_IMAGE=<image>: unprivileged user, start with a read-only file system and
// no capability, clean stop, size and idle memory against the reference of
// testdata/perf-reference.json (perf_test.go). API_IMAGE_NETWORK, set by the
// toolchain container, runs the image on that network instead of publishing
// its ports on this machine.

func docker(t *testing.T, args ...string) string {
	t.Helper()
	var stderr strings.Builder
	cmd := exec.Command("docker", args...)
	cmd.Stderr = &stderr
	out, err := cmd.Output() // stdout only: warnings stay out of the values
	if err != nil {
		t.Fatalf("docker %s: %v\n%s%s", strings.Join(args, " "), err, out, stderr.String())
	}
	return strings.TrimSpace(string(out))
}

func TestImage(t *testing.T) {
	image := os.Getenv("API_IMAGE")
	if image == "" {
		t.Skip("API_IMAGE not set: run by `make build` once the image is built")
	}
	ref := loadReference(t)
	arch := docker(t, "image", "inspect", "-f", "{{.Architecture}}", image)
	user := docker(t, "image", "inspect", "-f", "{{.Config.User}}", image)
	if user == "" || user == "root" || user == "0" || strings.HasPrefix(user, "0:") || strings.HasPrefix(user, "root:") {
		t.Errorf("the image runs as %q: an unprivileged user is required", user)
	}
	// Uncompressed size: the bytes of the exported file system, whatever the
	// storage driver, the Docker client or the platform of the image.
	created := docker(t, "create", image)
	t.Cleanup(func() { _ = exec.Command("docker", "rm", "-f", created).Run() })
	export := exec.Command("docker", "export", created)
	out, err := export.StdoutPipe()
	if err != nil {
		t.Fatal(err)
	}
	if err := export.Start(); err != nil {
		t.Fatal(err)
	}
	n, err := io.Copy(io.Discard, out)
	if err != nil || export.Wait() != nil {
		t.Fatalf("docker export: %v", err)
	}
	size := float64(n)
	if size > ref.MaxImageBytes {
		t.Errorf("image of %.0f bytes, above the %.0f bytes ceiling (PRF-3)", size, ref.MaxImageBytes)
	}

	name := fmt.Sprintf("api-image-test-%d", time.Now().UnixNano())
	args := []string{"run", "-d", "--name", name, "--read-only", "--cap-drop=ALL", "--security-opt=no-new-privileges",
		"-e", "DATABASE_URL=postgres://app:x@127.0.0.1:1/app?connect_timeout=1", "-e", "OIDC_ISSUER=http://127.0.0.1:1",
		"-e", "OIDC_AUDIENCE=app-api", "-e", "OIDC_CLIENT_ID=app", "-e", "METRICS_ENABLED=true", "-e", "METRICS_ADDR=0.0.0.0:9090"}
	network := os.Getenv("API_IMAGE_NETWORK")
	if network != "" {
		args = append(args, "--network", network)
	} else {
		args = append(args, "-p", "127.0.0.1::8000", "-p", "127.0.0.1::9090")
	}
	// Removed by name, registered before the run: a failing `docker run -d`
	// can leave the created container behind.
	t.Cleanup(func() { _ = exec.Command("docker", "rm", "-f", name).Run() })
	id := docker(t, append(args, image)...)
	api, metricsURL := "http://"+name+":8000", "http://"+name+":9090/metrics"
	if network == "" {
		api, metricsURL = "http://"+published(t, id, "8000"), "http://"+published(t, id, "9090")+"/metrics"
	}
	client := &http.Client{Timeout: time.Second}
	healthy := false
	for range 100 {
		if resp, err := client.Get(api + "/healthz"); err == nil {
			_ = resp.Body.Close()
			healthy = resp.StatusCode == http.StatusOK
			break
		}
		time.Sleep(100 * time.Millisecond) // polling the container
	}
	if !healthy {
		t.Fatalf("the image does not start with a read-only file system and no capability:\n%s", docker(t, "logs", id))
	}
	resp, err := client.Get(api + "/readyz")
	if err != nil {
		t.Fatal(err)
	}
	_ = resp.Body.Close()
	if resp.StatusCode != http.StatusServiceUnavailable {
		t.Errorf("without its database the image must report 503 on /readyz: %d", resp.StatusCode)
	}
	time.Sleep(2 * time.Second) // idle
	var goMemory []float64
	for range 5 {
		goMemory = append(goMemory, goMemoryOf(t, client, metricsURL))
		time.Sleep(200 * time.Millisecond)
	}
	slices.Sort(goMemory)
	memory := goMemory[len(goMemory)/2] // median: one noisy reading never decides
	rss := docker(t, "stats", "--no-stream", "--format", "{{.MemUsage}}", id)
	docker(t, "stop", "-t", "10", id)
	if code := docker(t, "inspect", "-f", "{{.State.ExitCode}}", id); code != "0" {
		t.Errorf("exit code %s after docker stop (SIGTERM), want 0", code)
	}
	t.Logf("PRF-3: arch=%s image_bytes=%.0f idle_go_memory_bytes=%.0f container_memory=%q", arch, size, memory, rss)
	if f := os.Getenv("PERF_REPORT"); f != "" {
		if err := os.WriteFile(f, []byte(fmt.Sprintf("arch=%s image_bytes=%.0f idle_go_memory_bytes=%.0f\n", arch, size, memory)), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	want := ref.Arch[arch]
	checkReference(t, "PRF-3 image size (bytes)", size, want.ImageBytes, ref.Tolerance)
	checkReference(t, "PRF-3 idle Go memory (bytes)", memory, want.IdleGoMemoryBytes, ref.Tolerance)
}

// published returns host:port where docker published the container port.
func published(t *testing.T, id, port string) string {
	t.Helper()
	out := strings.TrimSpace(strings.Split(docker(t, "port", id, port+"/tcp"), "\n")[0])
	return "127.0.0.1:" + out[strings.LastIndex(out, ":")+1:]
}

// goMemoryOf reads the gauge go_memory_held_bytes of the metrics.
func goMemoryOf(t *testing.T, client *http.Client, url string) float64 {
	t.Helper()
	resp, err := client.Get(url)
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = resp.Body.Close() }()
	body, _ := io.ReadAll(resp.Body)
	m := regexp.MustCompile(`(?m)^go_memory_held_bytes ([0-9]+)$`).FindSubmatch(body)
	if m == nil {
		t.Fatalf("no go_memory_held_bytes in the metrics:\n%s", body)
	}
	v, _ := strconv.ParseFloat(string(m[1]), 64)
	return v
}
