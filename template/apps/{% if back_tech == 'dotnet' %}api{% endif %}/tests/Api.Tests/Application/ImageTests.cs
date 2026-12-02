using System.Diagnostics;
using System.Globalization;
using System.Text.RegularExpressions;

namespace Api.Tests.Application;

/// <summary>
/// Production image checks (SEC-7, PRF-3, EXP-1), run by `make build` with
/// API_IMAGE=&lt;image&gt;: unprivileged user, start with a read-only file
/// system and no capability, clean stop, size and idle memory against the
/// reference. API_IMAGE_NETWORK, set by the toolchain container, runs the
/// image on that network instead of publishing its ports on this machine.
/// PERF_BASELINE_IMAGE, the image of the base version built on the same
/// machine (CI), is run in turn: idle memory compared within +20 %.
/// </summary>
public sealed partial class ImageTests(ITestOutputHelper output)
{
    [Fact]
    public async Task ImageIsMinimalUnprivilegedAndReadOnly()
    {
        var image = Environment.GetEnvironmentVariable("API_IMAGE");
        if (string.IsNullOrEmpty(image))
        {
            Assert.Skip("API_IMAGE not set: run by `make build` once the image is built");
        }

        var reference = PerfReference.Load();
        var arch = await DockerAsync("image", "inspect", "-f", "{{.Architecture}}", image!);
        var user = await DockerAsync("image", "inspect", "-f", "{{.Config.User}}", image!);
        Assert.False(user.Length == 0 || user is "root" or "0" || user.StartsWith("0:", StringComparison.Ordinal) || user.StartsWith("root:", StringComparison.Ordinal), $"the image runs as \"{user}\": an unprivileged user is required");

        // Uncompressed size: the bytes of the exported file system.
        var name = "api-image-test-" + Guid.NewGuid().ToString("N");
        double size;
        try
        {
            await DockerAsync("create", "--name", name + "-export", image!);
            using var export = Process.Start(new ProcessStartInfo("docker", ["export", name + "-export"]) { RedirectStandardOutput = true, UseShellExecute = false })!;
            size = await CountAsync(export.StandardOutput.BaseStream);
            await export.WaitForExitAsync();
            Assert.Equal(0, export.ExitCode);
        }
        finally
        {
            await RemoveAsync(name + "-export");
        }

        Assert.True(size <= reference.MaxImageBytes, $"image of {size} bytes, above the {reference.MaxImageBytes} bytes ceiling (PRF-3)");

        var network = Environment.GetEnvironmentVariable("API_IMAGE_NETWORK");
        var current = await RunAsync(image!, name, network);
        var line = string.Create(CultureInfo.InvariantCulture, $"arch={arch} image_bytes={size:0} idle_memory_bytes={current.Memory:0} gc_committed_bytes={current.Managed:0} container_memory=\"{current.Stats}\"");

        // A memory reading only compares on one machine: the CI builds the image of
        // the base version on its runner (PERF_BASELINE_IMAGE) and both run in turn.
        var baseline = Environment.GetEnvironmentVariable("PERF_BASELINE_IMAGE");
        var before = string.IsNullOrEmpty(baseline) ? null : await RunAsync(baseline, name + "-base", network);
        if (before is not null)
        {
            line += string.Create(CultureInfo.InvariantCulture, $" base_idle_memory_bytes={before.Memory:0}");
        }

        output.WriteLine("PRF-3: " + line);
        if (Environment.GetEnvironmentVariable("PERF_REPORT") is { Length: > 0 } report)
        {
            await File.WriteAllTextAsync(report, line + "\n");
        }

        if (before is not null)
        {
            PerfReference.Check(output, "PRF-3 idle memory of the container against the base version (bytes)", current.Memory, before.Memory, reference.Tolerance);
        }

        var mine = reference.Arch.GetValueOrDefault(arch);
        PerfReference.Check(output, "PRF-3 image size (bytes)", size, mine?.ImageBytes ?? 0, reference.Tolerance);
        PerfReference.Check(output, "PRF-3 idle memory of the container (bytes)", current.Memory, mine?.IdleMemoryBytes ?? 0, reference.Tolerance);
        PerfReference.Check(output, "PRF-3 memory committed by the garbage collector (bytes)", current.Managed, mine?.GcCommittedBytes ?? 0, reference.Tolerance);
    }

    /// <summary>
    /// Runs <paramref name="image"/> read-only, without capability: healthy, not ready
    /// without database, idle memory (median of three readings), memory of the
    /// collector after 400 requests, clean stop. The container is removed in every case.
    /// </summary>
    private static async Task<Measure> RunAsync(string image, string name, string? network)
    {
        var args = new List<string>
        {
            "run", "-d", "--name", name, "--read-only", "--cap-drop=ALL", "--security-opt=no-new-privileges",
            "-e", "DATABASE_URL=postgres://app:x@127.0.0.1:1/app?connect_timeout=1", "-e", "OIDC_ISSUER=http://127.0.0.1:1",
            "-e", "OIDC_AUDIENCE=app-api", "-e", "OIDC_CLIENT_ID=app", "-e", "METRICS_ENABLED=true", "-e", "METRICS_ADDR=0.0.0.0:9090",
            "-e", "DOTNET_GCgen0size=80000", // a small first generation: the collector runs, so its gauge is filled
        };
        args.AddRange(string.IsNullOrEmpty(network) ? ["-p", "127.0.0.1::8000", "-p", "127.0.0.1::9090"] : ["--network", network]);
        args.Add(image);
        try
        {
            var id = await DockerAsync([.. args]);
            var api = string.IsNullOrEmpty(network) ? "http://" + await PublishedAsync(id, "8000") : $"http://{name}:8000";
            var metrics = (string.IsNullOrEmpty(network) ? "http://" + await PublishedAsync(id, "9090") : $"http://{name}:9090") + "/metrics";
            using var client = new HttpClient { Timeout = TimeSpan.FromSeconds(1) };
            var healthy = false;
            for (var i = 0; i < 100 && !healthy; i++)
            {
                try
                {
                    healthy = (await client.GetAsync(new Uri(api + "/healthz"))).IsSuccessStatusCode;
                }
                catch (HttpRequestException)
                {
                    await Task.Delay(100);
                }
            }

            Assert.True(healthy, $"{image} does not start with a read-only file system and no capability:\n" + await DockerAsync("logs", id));
            Assert.Equal(503, (int)(await client.GetAsync(new Uri(api + "/readyz"))).StatusCode);
            await Task.Delay(2000); // idle
            var readings = new List<double>();
            var stats = string.Empty;
            for (var i = 0; i < 3; i++)
            {
                stats = await DockerAsync("stats", "--no-stream", "--format", "{{.MemUsage}}", id);
                readings.Add(MemoryOf(stats));
            }

            readings.Sort();
            var memory = readings[1]; // median: one noisy reading never decides

            // The memory the runtime holds once it has worked: independent of the
            // host, so measured under emulation it is worth a native reading.
            for (var i = 0; i < 400; i++)
            {
                (await client.GetAsync(new Uri(api + "/healthz"))).Dispose();
            }

            var gauges = await client.GetStringAsync(new Uri(metrics));
            Assert.Contains("http_requests_total", gauges, StringComparison.Ordinal);
            var managed = double.Parse(Regex.Match(gauges, "(?m)^dotnet_gc_committed_bytes ([0-9]+)$").Groups[1].Value, CultureInfo.InvariantCulture);
            Assert.True(managed > 0, "the gauge of the garbage collector is empty");
            await DockerAsync("stop", "-t", "10", id);
            Assert.Equal("0", await DockerAsync("inspect", "-f", "{{.State.ExitCode}}", id));
            return new Measure(memory, managed, stats);
        }
        finally
        {
            await RemoveAsync(name); // by name: a container whose start failed exists too
        }
    }

    /// <summary>Removes a container of this test, whatever happened to it.</summary>
    private static async Task RemoveAsync(string name)
    {
        using var rm = Process.Start(new ProcessStartInfo("docker", ["rm", "-f", "-v", name]) { RedirectStandardOutput = true, RedirectStandardError = true, UseShellExecute = false })!;
        await rm.StandardOutput.ReadToEndAsync();
        await rm.WaitForExitAsync();
    }

    /// <summary>The memory used by the container (cgroup, without the file cache), from "28.61MiB / 7.6GiB".</summary>
    private static double MemoryOf(string usage)
    {
        var m = Regex.Match(usage, @"^([0-9.]+)\s*([KMG]i?B|B)");
        Assert.True(m.Success, "unreadable memory usage: " + usage);
        var unit = m.Groups[2].Value switch
        {
            "KiB" => 1024d,
            "MiB" => 1024d * 1024,
            "GiB" => 1024d * 1024 * 1024,
            "kB" or "KB" => 1e3,
            "MB" => 1e6,
            "GB" => 1e9,
            _ => 1d,
        };
        return double.Parse(m.Groups[1].Value, CultureInfo.InvariantCulture) * unit;
    }

    private static async Task<double> CountAsync(Stream stream)
    {
        var buffer = new byte[1 << 16];
        long total = 0;
        int n;
        while ((n = await stream.ReadAsync(buffer)) > 0)
        {
            total += n;
        }

        return total;
    }

    private static async Task<string> PublishedAsync(string id, string port)
    {
        var mapped = (await DockerAsync("port", id, port + "/tcp")).Split('\n')[0].Trim();
        return "127.0.0.1:" + mapped[(mapped.LastIndexOf(':') + 1)..];
    }

    private static async Task<string> DockerAsync(params string[] args)
    {
        using var docker = Process.Start(new ProcessStartInfo("docker", args) { RedirectStandardOutput = true, RedirectStandardError = true, UseShellExecute = false })!;
        var stdout = docker.StandardOutput.ReadToEndAsync();
        var stderr = docker.StandardError.ReadToEndAsync();
        await docker.WaitForExitAsync();
        Assert.True(docker.ExitCode == 0, $"docker {string.Join(' ', args)}: {await stderr}");
        return (await stdout).Trim();
    }

    /// <summary>What one run of an image measured.</summary>
    /// <param name="Memory">Idle memory of the container (bytes).</param>
    /// <param name="Managed">Memory committed by the garbage collector after 400 requests (bytes).</param>
    /// <param name="Stats">The last docker stats reading, as printed.</param>
    private sealed record Measure(double Memory, double Managed, string Stats);
}
