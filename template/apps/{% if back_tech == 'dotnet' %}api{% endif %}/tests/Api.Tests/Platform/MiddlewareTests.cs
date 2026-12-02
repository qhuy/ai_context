using System.Net.Sockets;
using System.Text;
using Api.Platform.Errors;
using Api.Platform.Web;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Logging.Abstractions;
using Npgsql;

namespace Api.Tests.Platform;

public sealed class MiddlewareTests
{
    private static async Task<(int Status, string Body)> RecoverAsync(Exception error)
    {
        var context = new DefaultHttpContext();
        context.Response.Body = new MemoryStream();
        var middleware = new RecoveryMiddleware(_ => throw error, NullLogger<RecoveryMiddleware>.Instance);
        await middleware.InvokeAsync(context);
        return (context.Response.StatusCode, Encoding.UTF8.GetString(((MemoryStream)context.Response.Body).ToArray()));
    }

    [Fact]
    public async Task RecoveryAnswersWithoutDetail()
    {
        var (status, body) = await RecoverAsync(new InvalidOperationException("secret detail at /src/Api/Program.cs:42"));
        Assert.Equal(500, status);
        Assert.Contains("\"code\":\"internal_error\"", body, StringComparison.Ordinal);
        Assert.DoesNotContain("secret", body, StringComparison.Ordinal);

        (status, body) = await RecoverAsync(new NpgsqlException("connection refused to db.internal:5432", new SocketException()));
        Assert.Equal(503, status);
        Assert.Contains("\"code\":\"unavailable\"", body, StringComparison.Ordinal);
        Assert.DoesNotContain("db.internal", body, StringComparison.Ordinal);

        (status, body) = await RecoverAsync(new BadHttpRequestException("Unexpected end of request content."));
        Assert.Equal(400, status);
        Assert.Contains("\"code\":\"bad_request\"", body, StringComparison.Ordinal);
        (status, _) = await RecoverAsync(new BadHttpRequestException("too large", 413));
        Assert.Equal(413, status);

        (status, _) = await RecoverAsync(new DependencyUnavailableException("identity provider unreachable"));
        Assert.Equal(503, status);
    }

    [Fact]
    public async Task ACancelledRequestIsNotAnError()
    {
        using var aborted = new CancellationTokenSource();
        await aborted.CancelAsync();
        var context = new DefaultHttpContext { RequestAborted = aborted.Token };
        var middleware = new RecoveryMiddleware(_ => throw new OperationCanceledException(aborted.Token), NullLogger<RecoveryMiddleware>.Instance);
        await middleware.InvokeAsync(context);
        Assert.Equal(200, context.Response.StatusCode);
    }

    [Fact]
    public async Task BodyLimitRefusesAnAnnouncedLargeBody()
    {
        var context = new DefaultHttpContext();
        context.Response.Body = new MemoryStream();
        context.Request.ContentLength = 70_000;
        var reached = false;
        await new BodyLimitMiddleware(_ =>
        {
            reached = true;
            return Task.CompletedTask;
        }).InvokeAsync(context);
        Assert.False(reached);
        Assert.Equal(413, context.Response.StatusCode);
    }
}
