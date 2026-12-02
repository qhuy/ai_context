using System.Text;
using Api.Platform.Errors;
using Api.Platform.Validation;
using Api.SharedKernel;
using Microsoft.AspNetCore.Http;

namespace Api.Tests.Platform;

public sealed class JsonInputTests
{
    private static Task<Result<JsonInput>> ReadAsync(byte[] body, string? contentType = "application/json")
    {
        var context = new DefaultHttpContext();
        context.Request.ContentType = contentType;
        context.Request.Body = new MemoryStream(body);
        return JsonInput.ReadAsync(context.Request, CancellationToken.None);
    }

    private static Task<Result<JsonInput>> ReadAsync(string body, string? contentType = "application/json") => ReadAsync(Encoding.UTF8.GetBytes(body), contentType);

    [Theory]
    [InlineData(null)]
    [InlineData("text/plain")]
    [InlineData("application/xml")]
    [InlineData("application/json-patch+json")]
    public async Task DecodeChecksTheMediaType(string? contentType)
    {
        var r = await ReadAsync("{}", contentType);
        Assert.Equal(Problems.UnsupportedMediaType, r.Error.Code);
    }

    [Fact]
    public async Task DecodeChecksTheRequest()
    {
        Assert.True((await ReadAsync("{\"title\":\"x\"}", "Application/JSON; charset=utf-8")).IsSuccess);
        Assert.Equal(Problems.PayloadTooLarge, (await ReadAsync("{\"t\":\"" + new string('a', JsonInput.MaxBody) + "\"}")).Error.Code);
        Assert.Equal(Problems.BadRequest, (await ReadAsync("{\"title\":")).Error.Code);
        Assert.Equal(Problems.BadRequest, (await ReadAsync("{} {}")).Error.Code);
        Assert.Equal(Problems.BadRequest, (await ReadAsync("{\"a\":1,}")).Error.Code);
        Assert.Equal(Problems.BadRequest, (await ReadAsync("{/*c*/}")).Error.Code);
        Assert.Equal(ErrorKind.Invalid, (await ReadAsync("null")).Error.Kind);
        Assert.Equal(ErrorKind.Invalid, (await ReadAsync("[1]")).Error.Kind);
        Assert.Equal(ErrorKind.Invalid, (await ReadAsync("42")).Error.Kind);
    }

    [Fact]
    public async Task DecodeRefusesInvalidUTF8()
    {
        var r = await ReadAsync([(byte)'{', (byte)'"', 0xff, (byte)'"', (byte)':', (byte)'1', (byte)'}']);
        Assert.Equal(Problems.BadRequest, r.Error.Code);
    }

    [Fact]
    public async Task ReadsStringsStrictlyAndRefusesUnknownFields()
    {
        var input = (await ReadAsync("{\"title\":\"a\",\"title\":\"b\",\"body\":null,\"owner\":\"x\",\"extra\":1}")).Value;
        Assert.Equal("b", input.Text("title"));
        Assert.Null(input.Text("body"));
        Assert.Null(input.Text("absent"));
        Assert.Equal(2, input.Present);
        var close = input.Close();
        Assert.Equal(["body", "extra", "owner"], close.Error.Fields.Select(f => f.Field));
        Assert.Equal(["must be a string", "unknown field", "unknown field"], close.Error.Fields.Select(f => f.Message));
    }

    [Fact]
    public async Task RefusesWhatTheDatabaseOrTheDecoderCannotHold()
    {
        Assert.Equal(Problems.BadRequest, (await ReadAsync("{\"\\ud800\":1}")).Error.Code); // a lone surrogate in a name
        var input = (await ReadAsync("{\"title\":\"a\\u0000b\",\"body\":\"\\udfff\"}")).Value;
        Assert.Null(input.Text("title"));
        Assert.Null(input.Text("body"));
        Assert.Equal(["title", "body"], input.Close().Error.Fields.Select(f => f.Field));
    }

    [Fact]
    public async Task AcceptsAValidObject()
    {
        var input = (await ReadAsync("{\"title\":\"élan 🚀\"}")).Value;
        Assert.Equal("élan 🚀", input.Text("title"));
        Assert.True(input.Close().IsSuccess);
    }

    [Fact]
    public void LengthCountsCharactersNotBytes()
    {
        Assert.Empty(TextRules.Length("title", "🚀🚀", 1, 2));
        Assert.Empty(TextRules.Length("title", null, 1, 2));
        Assert.Equal("1 to 2 characters", Assert.Single(TextRules.Length("title", "abc", 1, 2)).Message);
        Assert.Equal("at most 2 characters", Assert.Single(TextRules.Length("body", "abc", 0, 2)).Message);
    }
}
