using Api.Platform.Errors;
using Api.Platform.Paging;
using Api.SharedKernel;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Primitives;

namespace Api.Tests.Platform;

public sealed class CursorPageTests
{
    private static Result<PageRequest> Parse(params (string Key, string[] Values)[] query) =>
        CursorPage.Parse(new QueryCollection(query.ToDictionary(q => q.Key, q => new StringValues(q.Values))));

    [Fact]
    public void ParseReadsLimitAndCursor()
    {
        Assert.Equal(new PageRequest(20, null), Parse().Value);
        Assert.Equal(100, Parse(("limit", ["100"])).Value.Limit);
        var cursor = new Cursor(new DateTime(2026, 11, 30, 8, 0, 0, 123, DateTimeKind.Utc).AddTicks(4560), Guid.NewGuid());
        var parsed = Parse(("cursor", [CursorPage.Encode(cursor)]), ("limit", ["5"])).Value;
        Assert.Equal(cursor, parsed.After);
        Assert.Equal(5, parsed.Limit);
    }

    [Theory]
    [InlineData("0")]
    [InlineData("101")]
    [InlineData("-1")]
    [InlineData("ten")]
    [InlineData("")]
    public void ParseRefusesALimitOutOfBounds(string limit)
    {
        var e = Parse(("limit", [limit])).Error;
        Assert.Equal(ErrorKind.Invalid, e.Kind);
        Assert.Equal("limit", Assert.Single(e.Fields).Field);
    }

    [Fact]
    public void ParseRefusesOtherParameters()
    {
        Assert.Equal(Problems.BadRequest, Parse(("sort", ["title"])).Error.Code);
        Assert.Equal(Problems.BadRequest, Parse(("limit", ["1", "2"])).Error.Code);
    }

    [Theory]
    [InlineData("")]
    [InlineData("not base64!")]
    [InlineData("e30")]
    [InlineData("eyJ0IjoiMjAyNi0xMS0zMFQwODowMDowMFoiLCJpZCI6Im5vdC1hLXV1aWQifQ")]
    [InlineData("eyJ0IjoieWVzdGVyZGF5IiwiaWQiOiIwMDAwMDAwMC0wMDAwLTAwMDAtMDAwMC0wMDAwMDAwMDAwMDAifQ")]
    [InlineData("WzFd")]
    public void ParseRefusesAnUnreadableCursor(string cursor) => Assert.Equal(Problems.InvalidCursor, Parse(("cursor", [cursor])).Error.Code);

    [Fact]
    public void ParseRefusesAnOversizedCursor() => Assert.Equal(Problems.InvalidCursor, Parse(("cursor", [new string('a', 513)])).Error.Code);

    [Fact]
    public void NextCutsTheExtraRow()
    {
        var at = DateTime.UtcNow;
        var rows = Enumerable.Range(0, 3).Select(i => (Id: Guid.NewGuid(), At: at.AddSeconds(-i))).ToList();
        var page = CursorPage.Next(rows, 2, r => new Cursor(r.At, r.Id));
        Assert.Equal(2, page.Items.Count);
        Assert.Contains(rows[1].Id.ToString("D"), CursorPage.Inspect(page.Next!), StringComparison.Ordinal);
        Assert.Null(CursorPage.Next(rows, 3, r => new Cursor(r.At, r.Id)).Next);
    }
}
