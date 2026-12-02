using System.Diagnostics;
using System.Globalization;
using System.Reflection;
using Api.Tests.Architecture;
using Api.Tests.TestSupport;

namespace Api.Tests.Application;

/// <summary>A real process of the back, started with its own environment and stopped by SIGTERM.</summary>
public sealed class BackProcess : IAsyncDisposable
{
    private readonly Process process;
    private readonly StringWriter output = new();

    private BackProcess(Process process, int port, TimeSpan ready)
    {
        this.process = process;
        Port = port;
        ReadyAfter = ready;
    }

    /// <summary>Gets the port of the API.</summary>
    public int Port { get; }

    /// <summary>Gets the time until /readyz answered 200.</summary>
    public TimeSpan Ready => ReadyAfter;

    private TimeSpan ReadyAfter { get; set; }

    /// <summary>Gets what the back wrote on its standard output.</summary>
    public string Output
    {
        get
        {
            lock (output)
            {
                return output.ToString();
            }
        }
    }

    /// <summary>The apphost of the back built with the tests (src/Api/bin/&lt;configuration&gt;/net10.0/Api).</summary>
    public static string Binary()
    {
        var configured = Environment.GetEnvironmentVariable("API_BINARY");
        if (!string.IsNullOrEmpty(configured))
        {
            return configured;
        }

        var configuration = typeof(BackProcess).Assembly.GetCustomAttribute<AssemblyConfigurationAttribute>()?.Configuration ?? "Release";
        return Path.Combine(ArchitectureTests.SourcesRoot(), "src", "Api", "bin", configuration, "net10.0", OperatingSystem.IsWindows() ? "Api.exe" : "Api");
    }

    /// <summary>Starts <paramref name="binary"/> and waits until /readyz answers 200, polling every 2 ms.</summary>
    public static async Task<BackProcess> StartAsync(string binary, IDictionary<string, string> env, string readyPath = "/readyz")
    {
        var port = Ports.Free();
        var info = new ProcessStartInfo(binary) { RedirectStandardOutput = true, RedirectStandardError = true, UseShellExecute = false };
        foreach (var (key, value) in env)
        {
            info.Environment[key] = value;
        }

        info.Environment["PORT"] = port.ToString(CultureInfo.InvariantCulture);
        var began = Stopwatch.GetTimestamp();
        var process = Process.Start(info) ?? throw new InvalidOperationException("cannot start " + binary);
        var back = new BackProcess(process, port, TimeSpan.Zero);
        process.OutputDataReceived += (_, e) => back.Append(e.Data);
        process.ErrorDataReceived += (_, e) => back.Append(e.Data);
        process.BeginOutputReadLine();
        process.BeginErrorReadLine();
        using var client = new HttpClient { Timeout = TimeSpan.FromSeconds(1) };
        var deadline = DateTime.UtcNow.AddSeconds(20);
        while (DateTime.UtcNow < deadline && !process.HasExited)
        {
            try
            {
                using var answer = await client.GetAsync(new Uri($"http://127.0.0.1:{port}{readyPath}"));
                if (answer.IsSuccessStatusCode)
                {
                    back.ReadyAfter = Stopwatch.GetElapsedTime(began);
                    return back;
                }
            }
            catch (HttpRequestException)
            {
            }

            await Task.Delay(2);
        }

        await back.DisposeAsync();
        throw new InvalidOperationException("the back is not ready: " + back.Output);
    }

    /// <summary>Sends SIGTERM and waits for the exit; returns the exit code and the time it took.</summary>
    public async Task<(int ExitCode, TimeSpan Took)> StopAsync()
    {
        var began = Stopwatch.GetTimestamp();
        using (var kill = Process.Start("kill", ["-TERM", process.Id.ToString(CultureInfo.InvariantCulture)]))
        {
            await kill!.WaitForExitAsync();
        }

        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(10));
        try
        {
            await process.WaitForExitAsync(timeout.Token);
        }
        catch (OperationCanceledException)
        {
            process.Kill(true);
            return (-1, Stopwatch.GetElapsedTime(began));
        }

        return (process.ExitCode, Stopwatch.GetElapsedTime(began));
    }

    /// <inheritdoc/>
    public async ValueTask DisposeAsync()
    {
        if (!process.HasExited)
        {
            process.Kill(true);
            await process.WaitForExitAsync();
        }

        process.Dispose();
        output.Dispose();
    }

    private void Append(string? line)
    {
        if (line is null)
        {
            return;
        }

        lock (output)
        {
            output.WriteLine(line);
        }
    }
}
