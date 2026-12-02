using System.Text.Json;
using Api.Platform.Errors;
using Api.SharedKernel;
using Microsoft.AspNetCore.Http;

namespace Api.Tests.Platform;

public sealed class ProblemsTests
{
    private static async Task<(HttpContext Context, JsonElement Body)> WriteAsync(Func<HttpContext, Task> write, string method = "GET")
    {
        var context = new DefaultHttpContext();
        context.Request.Method = method;
        context.Response.Body = new MemoryStream();
        await write(context);
        context.Response.Body.Position = 0;
        var body = context.Response.Body.Length > 0 ? JsonDocument.Parse(context.Response.Body).RootElement : default;
        return (context, body);
    }

    [Theory]
    [InlineData(Problems.BadRequest, 400)]
    [InlineData(Problems.InvalidCursor, 400)]
    [InlineData(Problems.Unauthenticated, 401)]
    [InlineData(Problems.Forbidden, 403)]
    [InlineData(Problems.CsrfFailed, 403)]
    [InlineData(Problems.NotFound, 404)]
    [InlineData(Problems.MethodNotAllowed, 405)]
    [InlineData(Problems.PayloadTooLarge, 413)]
    [InlineData(Problems.UnsupportedMediaType, 415)]
    [InlineData(Problems.ValidationFailed, 422)]
    [InlineData(Problems.RateLimited, 429)]
    [InlineData(Problems.InternalError, 500)]
    [InlineData(Problems.Unavailable, 503)]
    public async Task WritesTheSingleErrorFormat(string code, int status)
    {
        var (context, body) = await WriteAsync(c => Problems.WriteAsync(c, code));
        Assert.Equal(status, context.Response.StatusCode);
        Assert.Equal("application/problem+json", context.Response.ContentType);
        Assert.Equal("no-store", context.Response.Headers.CacheControl.ToString());
        Assert.Equal(["type", "title", "status", "code"], body.EnumerateObject().Select(p => p.Name));
        Assert.Equal(code, body.GetProperty("code").GetString());
        Assert.Equal(status, body.GetProperty("status").GetInt32());
        Assert.Equal(status == 401 ? "Bearer realm=\"api\"" : string.Empty, context.Response.Headers.WWWAuthenticate.ToString());
    }

    [Fact]
    public async Task AnUnknownCodeNeverReachesAClient()
    {
        var (context, body) = await WriteAsync(c => Problems.WriteAsync(c, "secret_detail"));
        Assert.Equal(500, context.Response.StatusCode);
        Assert.Equal("internal_error", body.GetProperty("code").GetString());
    }

    [Fact]
    public async Task ListsTheInvalidFields()
    {
        var (context, body) = await WriteAsync(c => Problems.From(Error.Invalid([new FieldError("title", "required")])).ExecuteAsync(c));
        Assert.Equal(422, context.Response.StatusCode);
        Assert.Equal("title", body.GetProperty("errors")[0].GetProperty("field").GetString());
        Assert.Equal("required", body.GetProperty("errors")[0].GetProperty("message").GetString());
    }

    [Fact]
    public async Task MapsEveryKindOfError()
    {
        var (notFound, _) = await WriteAsync(c => Problems.From(Error.NotFound).ExecuteAsync(c));
        Assert.Equal(404, notFound.Response.StatusCode);
        var (malformed, body) = await WriteAsync(c => Problems.From(Error.Malformed(Problems.InvalidCursor)).ExecuteAsync(c));
        Assert.Equal(400, malformed.Response.StatusCode);
        Assert.Equal("invalid_cursor", body.GetProperty("code").GetString());
    }

    [Fact]
    public async Task AHeadAnswerHasNoBody()
    {
        var (context, _) = await WriteAsync(c => Problems.WriteAsync(c, Problems.MethodNotAllowed), "HEAD");
        Assert.Equal(0, context.Response.Body.Length);
        Assert.Equal(405, context.Response.StatusCode);
    }

    [Fact]
    public void ResultCarriesAValueOrAnError()
    {
        Result<int> ok = 3;
        Result<int> failed = Error.NotFound;
        Assert.True(ok.IsSuccess);
        Assert.Equal(3, ok.Value);
        Assert.Throws<InvalidOperationException>(() => ok.Error);
        Assert.False(failed.IsSuccess);
        Assert.Throws<InvalidOperationException>(() => failed.Value);
        Assert.Throws<ArgumentNullException>(() => (Result<int>)(Error)null!);
    }
}
