using System.Collections.Concurrent;
using System.Globalization;
using System.Text;

namespace Api.Platform.Metrics;

/// <summary>
/// Counts the HTTP traffic of the back and exposes it in the Prometheus text
/// format on a separate address (METRICS_ADDR), only when METRICS_ENABLED.
/// Labels carry the route pattern, never the raw path, a token or a personal value.
/// </summary>
public sealed class MetricsRegistry
{
    private readonly ConcurrentDictionary<(string Method, string Route, int Status), long> requests = new();

    /// <summary>Counts one answered request; an unexpected method is folded into OTHER.</summary>
    public void Observe(string method, string route, int status)
    {
        method = method switch
        {
            "GET" or "HEAD" or "POST" or "PATCH" or "DELETE" or "OPTIONS" => method,
            _ => "OTHER",
        };
        requests.AddOrUpdate((method, route, status), 1, static (_, n) => n + 1);
    }

    /// <summary>The metrics in the Prometheus text format, version 0.0.4.</summary>
    public string Render()
    {
        var text = new StringBuilder();
        text.Append("# HELP http_requests_total HTTP requests answered by the API.\n# TYPE http_requests_total counter\n");
        foreach (var ((method, route, status), count) in requests.ToArray()
            .OrderBy(e => e.Key.Route, StringComparer.Ordinal).ThenBy(e => e.Key.Method, StringComparer.Ordinal).ThenBy(e => e.Key.Status))
        {
            text.Append(CultureInfo.InvariantCulture, $"http_requests_total{{method=\"{method}\",route=\"{Escape(route)}\",status=\"{status}\"}} {count}\n");
        }

        // Memory of the process (PRF-3): the managed memory the garbage collector
        // holds (independent of the host, an emulator included) and the working set.
        var gc = GC.GetGCMemoryInfo();
        text.Append(CultureInfo.InvariantCulture, $"# HELP dotnet_gc_committed_bytes Memory committed by the .NET garbage collector.\n# TYPE dotnet_gc_committed_bytes gauge\ndotnet_gc_committed_bytes {gc.TotalCommittedBytes}\n");
        text.Append(CultureInfo.InvariantCulture, $"# HELP process_working_set_bytes Physical memory of the process.\n# TYPE process_working_set_bytes gauge\nprocess_working_set_bytes {Environment.WorkingSet}\n");
        return text.ToString();
    }

    /// <summary>Serves /metrics; any other path is 404.</summary>
    public async Task ServeAsync(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        if (context.Request.Path != "/metrics")
        {
            context.Response.StatusCode = StatusCodes.Status404NotFound;
            return;
        }

        context.Response.ContentType = "text/plain; version=0.0.4; charset=utf-8";
        await context.Response.WriteAsync(Render(), context.RequestAborted).ConfigureAwait(false);
    }

    private static string Escape(string v) => v.Replace("\\", "\\\\", StringComparison.Ordinal).Replace("\"", "\\\"", StringComparison.Ordinal);
}
