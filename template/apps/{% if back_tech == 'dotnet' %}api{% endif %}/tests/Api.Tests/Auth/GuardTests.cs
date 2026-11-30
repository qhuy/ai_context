using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Api.Tests.TestSupport;

namespace Api.Tests.Auth;

public sealed class GuardTests
{
    private static async Task<string> CodeOf(HttpResponseMessage r) => (await r.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("code").GetString()!;

    [Fact]
    public async Task GuardRefusals()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);

        var anonymous = await app.SendAsync(HttpMethod.Get, "/v1/me", requestId: "anon-1");
        Assert.Equal(HttpStatusCode.Unauthorized, anonymous.StatusCode);
        Assert.Equal("Bearer realm=\"api\"", anonymous.Headers.WwwAuthenticate.ToString());
        Assert.Equal("unauthenticated", await CodeOf(anonymous));

        using var basic = new HttpRequestMessage(HttpMethod.Get, "/v1/me");
        basic.Headers.Add("Authorization", "Basic YWxpY2U6c2VjcmV0");
        Assert.Equal(HttpStatusCode.Unauthorized, (await app.Client.SendAsync(basic)).StatusCode);

        var invalid = await app.SendAsync(HttpMethod.Get, "/v1/me", bearer: TokenVerifierTests.Tamper(idp.Access("alice", "user")), requestId: "bad-token-1");
        Assert.Equal(HttpStatusCode.Unauthorized, invalid.StatusCode);

        var roleless = await app.SendAsync(HttpMethod.Get, "/v1/me", bearer: idp.Access("carol"), requestId: "roleless-1");
        Assert.Equal(HttpStatusCode.Forbidden, roleless.StatusCode);
        Assert.Equal("forbidden", await CodeOf(roleless));
        Assert.Equal(HttpStatusCode.Forbidden, (await app.SendAsync(HttpMethod.Get, "/v1/me", bearer: idp.Access("reader", "reader"))).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await app.SendAsync(HttpMethod.Get, "/v1/me", bearer: idp.Access("alice", "user"))).StatusCode);

        // A security event per refusal, written by that very request, without the token.
        foreach (var (id, reason) in new[] { ("anon-1", "no credentials"), ("bad-token-1", "invalid token"), ("roleless-1", "role missing") })
        {
            var e = Assert.Single(app.Logs.Where("request_id", id), l => l.TryGetProperty("event", out _));
            Assert.Equal("auth.access.denied", e.GetProperty("event").GetString());
            Assert.Equal(reason, e.GetProperty("reason").GetString());
        }

        Assert.DoesNotContain(app.Logs.Lines, l => l.Contains("eyJ", StringComparison.Ordinal));
    }

    [Fact]
    public async Task ABearerTokenWinsOverTheCookieAndCsrfGuardsChanges()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);
        var (session, csrf) = await app.SignInAsync(idp);

        Assert.Equal(HttpStatusCode.OK, (await app.SendAsync(HttpMethod.Get, "/v1/me", session: session)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await app.SendAsync(HttpMethod.Get, "/v1/me", bearer: "x.y.z", session: session)).StatusCode);

        var withoutCsrf = await app.SendAsync(HttpMethod.Delete, "/v1/me", session: session);
        Assert.Equal(HttpStatusCode.Forbidden, withoutCsrf.StatusCode);
        Assert.Equal("csrf_failed", await CodeOf(withoutCsrf));
        Assert.Equal(HttpStatusCode.Forbidden, (await app.SendAsync(HttpMethod.Delete, "/v1/me", session: session, csrf: csrf + "x")).StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, (await app.SendAsync(HttpMethod.Delete, "/v1/me", session: session, csrf: csrf)).StatusCode);
    }

    [Fact]
    public async Task APublicRouteNeverReadsTheSession()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);
        var (session, _) = await app.SignInAsync(idp);
        var before = await db.ScalarAsync("SELECT extract(epoch FROM last_seen_at)::bigint * 1000000 + extract(microseconds FROM last_seen_at)::bigint FROM web_sessions");
        await Task.Delay(20);
        Assert.Equal(HttpStatusCode.OK, (await app.SendAsync(HttpMethod.Get, "/healthz", session: session)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await app.SendAsync(HttpMethod.Get, "/nowhere", session: session)).StatusCode);
        Assert.Equal(before, await db.ScalarAsync("SELECT extract(epoch FROM last_seen_at)::bigint * 1000000 + extract(microseconds FROM last_seen_at)::bigint FROM web_sessions"));
    }
}
