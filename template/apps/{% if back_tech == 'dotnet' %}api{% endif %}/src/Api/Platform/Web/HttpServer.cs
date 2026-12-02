using System.Net;
using Api.Platform.Configuration;
using Api.Platform.Logging;
using Api.Platform.Metrics;
using Microsoft.AspNetCore.Server.Kestrel.Core;
using Microsoft.Extensions.Logging.Console;

namespace Api.Platform.Web;

/// <summary>
/// The HTTP server of the back: Kestrel with the timeouts every listener needs
/// (slow clients cannot exhaust connections), no Server header, the structured
/// logs, the metrics listener when enabled, and a graceful stop bounded by
/// SHUTDOWN_GRACE.
/// </summary>
public static class HttpServer
{
    /// <summary>A web application builder configured for <paramref name="config"/>.</summary>
    public static WebApplicationBuilder CreateBuilder(AppConfig config)
    {
        ArgumentNullException.ThrowIfNull(config);
        var builder = WebApplication.CreateSlimBuilder(new WebApplicationOptions { ApplicationName = "Api", ContentRootPath = AppContext.BaseDirectory });
        builder.Logging.ClearProviders();
        builder.Logging.AddConsole(o => o.FormatterName = JsonLogFormatter.FormatterName)
            .AddConsoleFormatter<JsonLogFormatter, ConsoleFormatterOptions>(o => o.IncludeScopes = true);
        builder.Logging.SetMinimumLevel(Log.Level(config.LogLevel));
        // Framework events stay at warning: they could carry a query string
        // (an authorization code) or the reason of a refused token.
        builder.Logging.AddFilter("Microsoft", LogLevel.Warning).AddFilter("System", LogLevel.Warning);
        builder.WebHost.ConfigureKestrel(kestrel =>
        {
            kestrel.AddServerHeader = false;
            kestrel.Limits.RequestHeadersTimeout = TimeSpan.FromSeconds(5);
            kestrel.Limits.KeepAliveTimeout = TimeSpan.FromSeconds(60);
            kestrel.Limits.MaxRequestHeadersTotalSize = 32 * 1024;
            kestrel.Limits.MaxRequestLineSize = 8 * 1024;
            kestrel.Limits.MinRequestBodyDataRate = new MinDataRate(240, TimeSpan.FromSeconds(5));
            kestrel.Listen(IPAddress.Parse(config.ListenHost), config.Port);
            if (config.MetricsEnabled)
            {
                kestrel.Listen(MetricsEndpoint(config.MetricsAddr));
            }
        });
        builder.Services.Configure<HostOptions>(o => o.ShutdownTimeout = config.ShutdownGrace);
        builder.Services.AddSingleton(config);
        if (config.MetricsEnabled)
        {
            builder.Services.AddSingleton<MetricsRegistry>();
        }

        return builder;
    }

    /// <summary>Serves the metrics on their own listener, before the chain of the API.</summary>
    public static void UseMetricsListener(this WebApplication app, AppConfig config)
    {
        ArgumentNullException.ThrowIfNull(app);
        ArgumentNullException.ThrowIfNull(config);
        if (!config.MetricsEnabled)
        {
            return;
        }

        var port = AppConfig.MetricsPort(config.MetricsAddr);
        var registry = app.Services.GetRequiredService<MetricsRegistry>();
        app.MapWhen(c => c.Connection.LocalPort == port, b => b.Run(registry.ServeAsync));
    }

    private static IPEndPoint MetricsEndpoint(string address)
    {
        var colon = address.LastIndexOf(':');
        var host = address[..colon].Trim('[', ']');
        var ip = host == "localhost" ? IPAddress.Loopback : IPAddress.Parse(host);
        return new IPEndPoint(ip, AppConfig.MetricsPort(address)!.Value);
    }
}
