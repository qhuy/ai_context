using System.Globalization;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Api.Tests.Application;

/// <summary>Performance references of the back (testdata/perf-reference.json, cahier § 6.5).</summary>
public sealed record PerfReference
{
    /// <summary>Gets the tolerated degradation (0.2: the CI fails beyond +20 %).</summary>
    [JsonPropertyName("tolerance")]
    public double Tolerance { get; init; }

    /// <summary>Gets the ceiling of the image size (PRF-3: 150 MB).</summary>
    [JsonPropertyName("max_image_bytes")]
    public double MaxImageBytes { get; init; }

    /// <summary>Gets the ceiling of the start (PRF-1: three seconds).</summary>
    [JsonPropertyName("max_ready_seconds")]
    public double MaxReadySeconds { get; init; }

    /// <summary>Gets the references per architecture.</summary>
    [JsonPropertyName("arch")]
    public Dictionary<string, ArchReference> Arch { get; init; } = [];

    /// <summary>Reads the references.</summary>
    public static PerfReference Load()
    {
        var file = Path.Combine(AppContext.BaseDirectory, "Application", "testdata", "perf-reference.json");
        return JsonSerializer.Deserialize<PerfReference>(File.ReadAllText(file)) ?? throw new InvalidOperationException("empty " + file);
    }

    /// <summary>The architecture of this process, as Docker names it (arm64, amd64).</summary>
    public static string CurrentArch => RuntimeInformation.ProcessArchitecture == System.Runtime.InteropServices.Architecture.X64 ? "amd64" : "arm64";

    /// <summary>
    /// Compares a measure with its reference: an error when it degrades by
    /// more than the tolerance, null otherwise. The message names the base
    /// version when the reference is its measure.
    /// </summary>
    public static string? Against(string name, double value, double reference, double tolerance)
    {
        if (reference <= 0)
        {
            return string.Create(CultureInfo.InvariantCulture, $"{name}: no reference for this architecture (measured {value:0.####})");
        }

        var limit = reference * (1 + tolerance);
        return value > limit
            ? string.Create(CultureInfo.InvariantCulture, $"{name}: {value:0.####} above the reference {reference:0.####} (+{((value / reference) - 1) * 100:0.#} %, tolerance {tolerance * 100:0} %)")
            : null;
    }

    /// <summary>
    /// Fails beyond the tolerance with PERF_ENFORCE=1, and in CI (CI=true)
    /// when <paramref name="enforcedInCi"/>; elsewhere only reports. A missing
    /// reference is only reported.
    /// </summary>
    public static void Check(ITestOutputHelper? output, string name, double value, double reference, double tolerance, bool enforcedInCi = true)
    {
        var error = Against(name, value, reference, tolerance);
        if (error is null)
        {
            output?.WriteLine(string.Create(CultureInfo.InvariantCulture, $"{name}: {value:0.####}, reference {reference:0.####}"));
        }
        else if (reference > 0 && ((enforcedInCi && Environment.GetEnvironmentVariable("CI") == "true") || Environment.GetEnvironmentVariable("PERF_ENFORCE") == "1"))
        {
            Assert.Fail(error);
        }
        else
        {
            output?.WriteLine("not enforced (CI=true or PERF_ENFORCE=1 enforce it): " + error);
        }
    }
}

/// <summary>References of one architecture.</summary>
public sealed record ArchReference
{
    /// <summary>Gets the bytes of the exported file system of the image.</summary>
    [JsonPropertyName("image_bytes")]
    public double ImageBytes { get; init; }

    /// <summary>Gets the memory of the container at rest (cgroup, without the file cache).</summary>
    [JsonPropertyName("idle_memory_bytes")]
    public double IdleMemoryBytes { get; init; }

    /// <summary>Gets the memory committed by the garbage collector after 400 requests, with a small first generation (same on every host).</summary>
    [JsonPropertyName("gc_committed_bytes")]
    public double GcCommittedBytes { get; init; }

    /// <summary>Gets the median of nine starts until /readyz, on the workstation of the lot.</summary>
    [JsonPropertyName("ready_seconds")]
    public double ReadySeconds { get; init; }
}
