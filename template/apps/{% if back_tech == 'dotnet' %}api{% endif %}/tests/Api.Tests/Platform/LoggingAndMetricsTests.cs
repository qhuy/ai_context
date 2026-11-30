using System.Text.Json;
using Api.Platform.Logging;
using Api.Platform.Metrics;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Logging;

namespace Api.Tests.Platform;

public sealed class LoggingAndMetricsTests
{
    [Fact]
    public void WritesOneJsonEventPerLineWithTheRequestId()
    {
        var scopes = new LoggerExternalScopeProvider();
        using var scope = scopes.Push(new RequestScope("req-1"));
        var line = JsonLogFormatter.Format(DateTimeOffset.UnixEpoch, LogLevel.Warning, "dependency unavailable",
            [new("count", 3), new("versions", new[] { "a" }), new("ok", true), new("ratio", 0.5), new("big", 5L), new("none", null), new("guid", Guid.Empty)],
            new InvalidOperationException("boom"), scopes);
        Assert.DoesNotContain('\n', line);
        var e = JsonDocument.Parse(line).RootElement;
        Assert.Equal("1970-01-01T00:00:00.000Z", e.GetProperty("time").GetString());
        Assert.Equal("WARN", e.GetProperty("level").GetString());
        Assert.Equal("dependency unavailable", e.GetProperty("msg").GetString());
        Assert.Equal(3, e.GetProperty("count").GetInt32());
        Assert.Equal("a", e.GetProperty("versions")[0].GetString());
        Assert.Equal("InvalidOperationException: boom", e.GetProperty("error").GetString());
        Assert.Equal("req-1", e.GetProperty("request_id").GetString());
    }

    [Theory]
    [InlineData(LogLevel.Debug, "DEBUG")]
    [InlineData(LogLevel.Information, "INFO")]
    [InlineData(LogLevel.Error, "ERROR")]
    [InlineData(LogLevel.Critical, "ERROR")]
    public void NamesTheLevels(LogLevel level, string name) =>
        Assert.Equal(name, JsonDocument.Parse(JsonLogFormatter.Format(DateTimeOffset.UnixEpoch, level, "m", null, null, null)).RootElement.GetProperty("level").GetString());

    [Theory]
    [InlineData("debug", LogLevel.Debug)]
    [InlineData("info", LogLevel.Information)]
    [InlineData("warn", LogLevel.Warning)]
    [InlineData("error", LogLevel.Error)]
    public void ReadsTheLogLevel(string name, LogLevel level) => Assert.Equal(level, Log.Level(name));

    [Fact]
    public void StandaloneLoggerWritesJsonLines()
    {
        var output = new StringWriter();
        var logger = Log.Standalone(output, "warn");
        Log.Event(logger, LogLevel.Information, "hidden");
        Log.Event(logger, LogLevel.Error, "shown", ("n", 1));
        Log.Failure(logger, LogLevel.Error, "failed", new InvalidOperationException("x"));
        var lines = output.ToString().Split('\n', StringSplitOptions.RemoveEmptyEntries);
        Assert.Equal(2, lines.Length);
        Assert.Equal("shown", JsonDocument.Parse(lines[0]).RootElement.GetProperty("msg").GetString());
        using var scope = logger.BeginScope("s");
    }

    [Fact]
    public async Task MetricsCountRequestsByRoute()
    {
        var registry = new MetricsRegistry();
        registry.Observe("GET", "/v1/notes/{id}", 200);
        registry.Observe("GET", "/v1/notes/{id}", 200);
        registry.Observe("BREW", "unmatched", 404);
        var text = registry.Render();
        Assert.Contains("http_requests_total{method=\"GET\",route=\"/v1/notes/{id}\",status=\"200\"} 2\n", text, StringComparison.Ordinal);
        Assert.Contains("http_requests_total{method=\"OTHER\",route=\"unmatched\",status=\"404\"} 1\n", text, StringComparison.Ordinal);
        Assert.Contains("dotnet_gc_committed_bytes ", text, StringComparison.Ordinal);
        var context = new DefaultHttpContext();
        context.Request.Path = "/other";
        await registry.ServeAsync(context);
        Assert.Equal(404, context.Response.StatusCode);
    }
}
