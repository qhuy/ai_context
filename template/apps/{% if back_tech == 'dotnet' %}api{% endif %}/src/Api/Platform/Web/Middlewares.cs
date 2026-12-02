using System.Diagnostics;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using Api.Platform.Configuration;
using Api.Platform.Errors;
using Api.Platform.Logging;
using Api.Platform.Metrics;
using Api.Platform.Validation;
using Microsoft.AspNetCore.Http.Features;

namespace Api.Platform.Web;

/// <summary>
/// The middleware chain of the back, in order: request id, access log and
/// metrics, recovery, security headers, CORS, body size, route gate. Every
/// answer, those written by the chain itself included (failure, 413,
/// preflight, 404, 405), is logged and counted once. It is the single place
/// where headers, CORS and body limits are configured (SEC-4).
/// </summary>
public static partial class HttpPipeline
{
    /// <summary>Key of the route pattern in HttpContext.Items ("unmatched" until the gate matches one).</summary>
    public const string RouteItem = "api.route";

    /// <summary>Adds the chain to <paramref name="app"/>, before routing.</summary>
    public static void UseApiChain(this IApplicationBuilder app)
    {
        ArgumentNullException.ThrowIfNull(app);
        app.UseMiddleware<RequestIdMiddleware>();
        app.UseMiddleware<AccessLogMiddleware>();
        app.UseMiddleware<RecoveryMiddleware>();
        app.UseMiddleware<SecurityHeadersMiddleware>();
        app.UseMiddleware<CorsMiddleware>();
        app.UseMiddleware<BodyLimitMiddleware>();
        app.UseMiddleware<RouteGateMiddleware>();
    }

    [GeneratedRegex("^[A-Za-z0-9._-]{1,128}$")]
    internal static partial Regex SafeRequestId();
}

/// <summary>Keeps the caller's X-Request-Id when it is a safe token, or generates one; sent back and attached to every log event.</summary>
public sealed class RequestIdMiddleware(RequestDelegate next, ILogger<RequestIdMiddleware> logger)
{
    /// <summary>Runs the middleware.</summary>
    public async Task InvokeAsync(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        var id = context.Request.Headers["X-Request-Id"].ToString();
        if (!HttpPipeline.SafeRequestId().IsMatch(id))
        {
            id = NewId();
        }

        context.Response.Headers["X-Request-Id"] = id;
        context.Items[HttpPipeline.RouteItem] = "unmatched";
        using (logger.BeginScope(new RequestScope(id)))
        {
            await next(context).ConfigureAwait(false);
        }
    }

    private static string NewId()
    {
        Span<byte> b = stackalloc byte[16];
        RandomNumberGenerator.Fill(b);
        b[6] = (byte)((b[6] & 0x0f) | 0x40);
        b[8] = (byte)((b[8] & 0x3f) | 0x80);
        var hex = Convert.ToHexStringLower(b);
        return $"{hex[..8]}-{hex[8..12]}-{hex[12..16]}-{hex[16..20]}-{hex[20..]}";
    }
}

/// <summary>Writes one structured event per request (no query string, no header: neither tokens nor personal data) and feeds the metrics.</summary>
public sealed class AccessLogMiddleware(RequestDelegate next, ILogger<AccessLogMiddleware> logger, MetricsRegistry? metrics = null)
{
    /// <summary>Runs the middleware.</summary>
    public async Task InvokeAsync(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        var began = Stopwatch.GetTimestamp();
        try
        {
            await next(context).ConfigureAwait(false);
        }
        finally
        {
            var route = context.Items[HttpPipeline.RouteItem] as string ?? "unmatched";
            var status = context.Response.StatusCode;
            metrics?.Observe(context.Request.Method, route, status);
            Log.Event(logger, LogLevel.Information, "request", ("method", context.Request.Method), ("route", route), ("status", status),
                ("duration_ms", (long)Stopwatch.GetElapsedTime(began).TotalMilliseconds));
        }
    }
}

/// <summary>
/// Turns a failure into an answer without internal detail: a dependency that
/// cannot be reached is 503 unavailable, anything else 500 internal_error,
/// logged once here with the request id.
/// </summary>
public sealed class RecoveryMiddleware(RequestDelegate next, ILogger<RecoveryMiddleware> logger)
{
    /// <summary>Runs the middleware.</summary>
    public async Task InvokeAsync(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        try
        {
            await next(context).ConfigureAwait(false);
        }
        catch (OperationCanceledException) when (context.RequestAborted.IsCancellationRequested)
        {
            // The client went away: nothing to answer.
        }
        catch (Exception e) when (!context.Response.HasStarted)
        {
            if (e is BadHttpRequestException bad)
            {
                // The body cannot be read (cut short, badly chunked, too large): the fault of the caller.
                await Problems.WriteAsync(context, bad.StatusCode == StatusCodes.Status413PayloadTooLarge ? Problems.PayloadTooLarge : Problems.BadRequest).ConfigureAwait(false);
                return;
            }

            if (e is DependencyUnavailableException || Database.Database.IsUnavailable(e))
            {
                Log.Event(logger, LogLevel.Warning, "dependency unavailable", ("error", e.GetType().Name));
                await Problems.WriteAsync(context, Problems.Unavailable).ConfigureAwait(false);
                return;
            }

            Log.Failure(logger, LogLevel.Error, "unexpected error", e);
            context.Response.Headers.Remove("Location");
            await Problems.WriteAsync(context, Problems.InternalError).ConfigureAwait(false);
        }
    }
}

/// <summary>Sets the security headers of every answer.</summary>
public sealed class SecurityHeadersMiddleware(RequestDelegate next)
{
    /// <summary>Runs the middleware.</summary>
    public Task InvokeAsync(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        var h = context.Response.Headers;
        h.XContentTypeOptions = "nosniff";
        h["Referrer-Policy"] = "no-referrer";
        h.XFrameOptions = "DENY";
        h.ContentSecurityPolicy = "default-src 'none'; frame-ancestors 'none'";
        h.StrictTransportSecurity = "max-age=63072000; includeSubDomains";
        h["Cross-Origin-Opener-Policy"] = "same-origin";
        h["Cross-Origin-Resource-Policy"] = "same-origin";
        h.CacheControl = "no-store";
        h.ContentDisposition = "attachment; filename=\"api.json\""; // ASVS V14.4.2: an answer opened by a browser is a download
        return next(context);
    }
}

/// <summary>Grants the configured origins only, with credentials, and answers their preflight requests; any other origin gets no grant.</summary>
public sealed class CorsMiddleware(RequestDelegate next, AppConfig config)
{
    /// <summary>Runs the middleware.</summary>
    public Task InvokeAsync(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        var origin = context.Request.Headers.Origin.ToString();
        var allowed = origin.Length > 0 && config.AllowedOrigins.Contains(origin, StringComparer.Ordinal);
        var h = context.Response.Headers;
        h.Append("Vary", "Origin");
        if (allowed)
        {
            h.AccessControlAllowOrigin = origin;
            h.AccessControlAllowCredentials = "true";
            h.AccessControlExposeHeaders = "X-Request-Id, Location, Retry-After";
        }

        if (HttpMethods.IsOptions(context.Request.Method) && context.Request.Headers.AccessControlRequestMethod.Count > 0)
        {
            if (allowed)
            {
                h.AccessControlAllowMethods = "GET, POST, PATCH, DELETE";
                h.AccessControlAllowHeaders = "Authorization, Content-Type, X-CSRF-Token, X-Request-Id";
                h.AccessControlMaxAge = "600";
            }

            context.Response.StatusCode = StatusCodes.Status204NoContent;
            return Task.CompletedTask;
        }

        return next(context);
    }
}

/// <summary>Refuses a body announced larger than the contract allows and bounds the one actually read.</summary>
public sealed class BodyLimitMiddleware(RequestDelegate next)
{
    /// <summary>Runs the middleware.</summary>
    public Task InvokeAsync(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        if (context.Request.ContentLength > JsonInput.MaxBody)
        {
            return Problems.WriteAsync(context, Problems.PayloadTooLarge);
        }

        if (context.Features.Get<IHttpMaxRequestBodySizeFeature>() is { IsReadOnly: false } limit)
        {
            limit.MaxRequestBodySize = JsonInput.MaxBody;
        }

        return next(context);
    }
}

/// <summary>
/// Matches the path, then the method, before any authentication: an unknown
/// path is 404, a known path with another method is 405 with Allow, both in
/// the single error format. HEAD is not served (405).
/// </summary>
public sealed class RouteGateMiddleware(RequestDelegate next, RouteTable routes)
{
    /// <summary>Runs the middleware.</summary>
    public Task InvokeAsync(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        var match = routes.Match(context.Request.Method, context.Request.Path.Value ?? "/");
        if (match.Route is { } route)
        {
            context.Items[HttpPipeline.RouteItem] = route.Pattern;
            return next(context);
        }

        if (match.Allow is { } allow)
        {
            context.Response.Headers.Allow = allow;
            return Problems.WriteAsync(context, Problems.MethodNotAllowed);
        }

        return Problems.WriteAsync(context, Problems.NotFound);
    }
}
