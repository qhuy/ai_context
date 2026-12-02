using Api.Platform.Web;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Primitives;

namespace Api.Tests.Platform;

public sealed class RouteTableTests
{
    private static RouteTable Table()
    {
        var t = new RouteTable();
        t.Add("GET", "/v1/notes", Access.ForRole("user"), () => 1, null, "limit", "cursor");
        t.Add("POST", "/v1/notes", Access.ForRole("user"), () => 1);
        t.Add("GET", "/v1/notes/{id}", Access.ForRole("user"), () => 1);
        t.Add("DELETE", "/v1/notes/{id}", Access.ForRole("user"), () => 1);
        t.Add("GET", "/healthz", Access.Public, () => 1);
        return t;
    }

    [Theory]
    [InlineData("/v1/notes", "/v1/notes", true)]
    [InlineData("/v1/notes/{id}", "/v1/notes/abc", true)]
    [InlineData("/v1/notes", "/v1/notes/", false)]
    [InlineData("/v1/notes", "/v1//notes", false)]
    [InlineData("/v1/notes", "/V1/Notes", false)]
    [InlineData("/v1/notes/{id}", "/v1/notes/", false)]
    [InlineData("/v1/notes/{id}", "/v1/notes/a/b", false)]
    public void MatchesSegmentBySegment(string pattern, string path, bool matches) => Assert.Equal(matches, RouteTable.Matches(pattern, path));

    [Fact]
    public void Routing()
    {
        var t = Table();
        Assert.Equal("/v1/notes/{id}", t.Match("DELETE", "/v1/notes/1").Route!.Pattern);
        var notAllowed = t.Match("PATCH", "/v1/notes/1");
        Assert.Null(notAllowed.Route);
        Assert.Equal("DELETE, GET", notAllowed.Allow);
        Assert.Equal("GET", t.Match("HEAD", "/healthz").Allow);
        var missing = t.Match("GET", "/v1/users");
        Assert.Null(missing.Route);
        Assert.Null(missing.Allow);
    }

    [Fact]
    public void RegistrationRefusesMistakes()
    {
        Assert.Throws<InvalidOperationException>(() => Table().Add("GET", "/v1/notes", Access.Public, () => 1));
        Assert.Throws<ArgumentNullException>(() => new RouteTable().Add("GET", "/x", null!, () => 1));
        Assert.Throws<ArgumentException>(() => Access.ForRole(" "));
        Assert.Equal(["user"], Table().Roles);
        Assert.Equal("role:user", Access.PolicyOf("user"));
    }

    [Fact]
    public void RouterRefusesUndeclaredQueryParameters()
    {
        static HttpRequest Request(params (string Key, string[] Values)[] query) =>
            new DefaultHttpContext { Request = { Query = new QueryCollection(query.ToDictionary(q => q.Key, q => new StringValues(q.Values))) } }.Request;
        Assert.True(RouteTable.DeclaredQuery(Request(("limit", ["1"])), ["limit", "cursor"]));
        Assert.False(RouteTable.DeclaredQuery(Request(("limit", ["1", "2"])), ["limit"]));
        Assert.False(RouteTable.DeclaredQuery(Request(("debug", ["1"])), ["limit"]));
        Assert.True(RouteTable.DeclaredQuery(Request(), []));
    }

    [Fact]
    public void WritesTheInventory()
    {
        var file = Path.GetTempFileName();
        try
        {
            Table().WriteInventory(file);
            Assert.Equal(
                ["{\"method\":\"GET\",\"path\":\"/healthz\"}", "{\"method\":\"GET\",\"path\":\"/v1/notes\"}", "{\"method\":\"POST\",\"path\":\"/v1/notes\"}",
                 "{\"method\":\"DELETE\",\"path\":\"/v1/notes/{id}\"}", "{\"method\":\"GET\",\"path\":\"/v1/notes/{id}\"}"],
                File.ReadAllLines(file));
        }
        finally
        {
            File.Delete(file);
        }
    }

    [Fact]
    public void RefusesAnEndpointWithoutRule()
    {
        var endpoint = new Endpoint(_ => Task.CompletedTask, new EndpointMetadataCollection(), "orphan");
        Assert.Throws<InvalidOperationException>(() => RouteTable.CheckEveryEndpointHasARule([endpoint]));
    }
}
