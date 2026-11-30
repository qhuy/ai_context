using System.Diagnostics;
using System.Globalization;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using Api.Tests.Architecture;
using Api.Tests.TestSupport;

namespace Api.Tests.Application;

/// <summary>
/// Runs the conformance suite of the project (infra/conformance, the
/// acceptance criterion of the back, CTR-4) against the published back, on a
/// schema of its own in the test database: `make conformance` (and `make
/// check`) runs it with CONFORMANCE=1, API_BINARY and the profile deduced from
/// apps/api/openapi.yaml. Then measures the start (PRF-1).
/// </summary>
public sealed partial class ConformanceTests(ITestOutputHelper output)
{
    private const int StartRuns = 9;

    [Fact]
    public async Task RunsTheSuiteAndMeasuresTheStart()
    {
        if (Environment.GetEnvironmentVariable("CONFORMANCE") != "1")
        {
            Assert.Skip("run by `make conformance` (CONFORMANCE=1)");
        }

        var binary = BackProcess.Binary();
        await using var db = await TestDatabase.CreateAsync();
        var suite = Environment.GetEnvironmentVariable("CONFORMANCE_SUITE_DIR") ?? Path.Combine(ArchitectureTests.SourcesRoot(), "..", "..", "infra", "conformance");
        var os = RuntimeInformation.IsOSPlatform(OSPlatform.OSX) ? "darwin" : "linux";
        var args = new List<string> { "--no-print-directory", "-C", suite, "exec", "BACK_CMD=" + binary, $"BIN=bin/conformance-{os}-{PerfReference.CurrentArch}" };
        if (Environment.GetEnvironmentVariable("CONFORMANCE_PROFILE") is { Length: > 0 } profile)
        {
            args.Add("CONFORMANCE_PROFILE=" + profile);
        }

        var info = new ProcessStartInfo("make", args) { RedirectStandardOutput = true, RedirectStandardError = true, UseShellExecute = false };
        info.Environment["DATABASE_URL"] = db.Url;
        using var make = Process.Start(info)!;
        var stdout = make.StandardOutput.ReadToEndAsync();
        var stderr = make.StandardError.ReadToEndAsync();
        await make.WaitForExitAsync();
        var report = await stdout + await stderr;
        if (Environment.GetEnvironmentVariable("CONFORMANCE_REPORT") is { Length: > 0 } reportFile)
        {
            await File.WriteAllTextAsync(reportFile, report);
        }

        Assert.True(make.ExitCode == 0, "conformance suite failed (the report names every failing case):\n" + Failures(report));

        // PRF-1: the launcher measures each start until /readyz answers 200.
        var reference = PerfReference.Load();
        var lines = new List<string>();
        var timings = Timing().Matches(report);
        Assert.NotEmpty(timings);
        foreach (Match m in timings)
        {
            var ready = double.Parse(m.Groups[2].Value, CultureInfo.InvariantCulture);
            lines.Add($"issuer={m.Groups[1].Value} ready_s={m.Groups[2].Value}");
            Assert.True(ready < reference.MaxReadySeconds, $"issuer {m.Groups[1].Value}: ready after {ready} s, want less than {reference.MaxReadySeconds} s (PRF-1)");
        }

        // PRF-1 against a reference: medians of nine starts, nothing else running.
        // A start time only compares on one machine: with PERF_BASELINE_BIN (the
        // back of the base version, built on the same runner by the CI), both
        // versions start in turn; otherwise the reference of the workstation of
        // the lot applies, enforced only there (PERF_ENFORCE=1).
        var env = ApplicationTests.Env(db.Url);
        if (Environment.GetEnvironmentVariable("PERF_BASELINE_BIN") is { Length: > 0 } baseline)
        {
            var (head, before) = await PairedMediansAsync(binary, baseline, env);
            lines.Add(string.Create(CultureInfo.InvariantCulture, $"median_of={StartRuns} ready_s={head:0.####} base_ready_s={before:0.####}"));
            PerfReference.Check(output, $"PRF-1 ready time against the base version, median of {StartRuns} starts (s)", head, before, reference.Tolerance);
        }
        else
        {
            var median = await MedianStartAsync(binary, env);
            lines.Add(string.Create(CultureInfo.InvariantCulture, $"median_of={StartRuns} ready_s={median:0.####}"));
            var mine = reference.Arch.GetValueOrDefault(PerfReference.CurrentArch)?.ReadySeconds ?? 0;
            PerfReference.Check(output, $"PRF-1 ready time, median of {StartRuns} starts (s), reference of the workstation of the lot", median, mine, reference.Tolerance, enforcedInCi: false);
        }

        if (Environment.GetEnvironmentVariable("PERF_REPORT") is { Length: > 0 } perf)
        {
            await File.WriteAllTextAsync(perf, string.Join('\n', lines) + "\n");
        }
    }

    private static string Failures(string report) =>
        string.Join('\n', report.Split('\n').Where(l => l.StartsWith("FAIL", StringComparison.Ordinal) || l.StartsWith("VERDICT", StringComparison.Ordinal) || l.StartsWith("CONFORMANCE", StringComparison.Ordinal)));

    private static async Task<double> StartOnceAsync(string binary, Dictionary<string, string> env)
    {
        await using var back = await BackProcess.StartAsync(binary, env);
        var ready = back.Ready.TotalSeconds;
        await back.StopAsync();
        return ready;
    }

    private static async Task<double> MedianStartAsync(string binary, Dictionary<string, string> env)
    {
        var starts = new List<double>();
        for (var i = 0; i < StartRuns; i++)
        {
            starts.Add(await StartOnceAsync(binary, env));
        }

        starts.Sort();
        return starts[starts.Count / 2];
    }

    /// <summary>Starts both versions in turn (base first, then this version first, and so on); the median of each.</summary>
    private static async Task<(double Head, double Base)> PairedMediansAsync(string head, string baseline, Dictionary<string, string> env)
    {
        var heads = new List<double>();
        var bases = new List<double>();
        for (var i = 0; i < StartRuns; i++)
        {
            if (i % 2 == 0)
            {
                bases.Add(await StartOnceAsync(baseline, env));
                heads.Add(await StartOnceAsync(head, env));
            }
            else
            {
                heads.Add(await StartOnceAsync(head, env));
                bases.Add(await StartOnceAsync(baseline, env));
            }
        }

        heads.Sort();
        bases.Sort();
        return (heads[StartRuns / 2], bases[StartRuns / 2]);
    }

    [GeneratedRegex(@"(?m)^TIMING issuer=(\S+) ready=([0-9.]+)s")]
    private static partial Regex Timing();
}
