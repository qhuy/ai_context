using System.Net;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using Api.Tests.TestSupport;

namespace Api.Tests.Platform;

public sealed class HttpChainTests
{
    [Fact]
    public async Task ChainHeadersCorsAndErrors()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);

        var health = await app.SendAsync(HttpMethod.Get, "/healthz", requestId: "my-request.1");
        Assert.Equal(HttpStatusCode.OK, health.StatusCode);
        Assert.Equal("application/json", health.Content.Headers.ContentType!.ToString());
        Assert.Equal("{\"status\":\"ok\"}", await health.Content.ReadAsStringAsync());
        Assert.Equal("my-request.1", health.Headers.GetValues("X-Request-Id").Single());
        Assert.Equal("nosniff", health.Headers.GetValues("X-Content-Type-Options").Single());
        Assert.Equal("DENY", health.Headers.GetValues("X-Frame-Options").Single());
        Assert.Equal("no-store", health.Headers.CacheControl!.ToString());
        Assert.Equal("attachment; filename=\"api.json\"", health.Content.Headers.ContentDisposition!.ToString());
        Assert.False(health.Headers.Contains("Server"));
        Assert.False(health.Headers.Contains("X-Powered-By"));
        await Eventually.True(() => app.Logs.Where("request_id", "my-request.1").Any(e => e.GetProperty("msg").GetString() == "request"));

        var generated = await app.SendAsync(HttpMethod.Get, "/healthz", requestId: "bad id!");
        Assert.Matches("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$", generated.Headers.GetValues("X-Request-Id").Single());

        Assert.Equal(HttpStatusCode.OK, (await app.SendAsync(HttpMethod.Get, "/readyz")).StatusCode);

        // CORS: the allowed origin only, with credentials; preflight answered.
        using var allowed = new HttpRequestMessage(HttpMethod.Options, "/v1/me");
        allowed.Headers.Add("Origin", "http://localhost:3000");
        allowed.Headers.Add("Access-Control-Request-Method", "POST");
        var preflight = await app.Client.SendAsync(allowed);
        Assert.Equal(HttpStatusCode.NoContent, preflight.StatusCode);
        Assert.Equal("http://localhost:3000", preflight.Headers.GetValues("Access-Control-Allow-Origin").Single());
        Assert.Equal("true", preflight.Headers.GetValues("Access-Control-Allow-Credentials").Single());
        Assert.Equal("GET, POST, PATCH, DELETE", preflight.Headers.GetValues("Access-Control-Allow-Methods").Single());
        using var denied = new HttpRequestMessage(HttpMethod.Get, "/healthz");
        denied.Headers.Add("Origin", "https://evil.example");
        Assert.False((await app.Client.SendAsync(denied)).Headers.Contains("Access-Control-Allow-Origin"));

        // 404 and 405 before any authentication, in the single error format.
        var missing = await app.SendAsync(HttpMethod.Get, "/v1/me/");
        Assert.Equal(HttpStatusCode.NotFound, missing.StatusCode);
        Assert.Equal("application/problem+json", missing.Content.Headers.ContentType!.ToString());
        var head = await app.SendAsync(HttpMethod.Head, "/v1/me");
        Assert.Equal(HttpStatusCode.MethodNotAllowed, head.StatusCode);
        Assert.Equal("DELETE, GET", string.Join(", ", head.Content.Headers.Allow));
        Assert.Equal(HttpStatusCode.NotFound, (await app.SendAsync(HttpMethod.Get, "/V1/ME")).StatusCode);

        // Body bounded: announced or actually sent.
        using var large = new HttpRequestMessage(HttpMethod.Post, "/v1/me") { Content = new StringContent(new string('a', 70_000), Encoding.UTF8, "application/json") };
        var tooLarge = await app.Client.SendAsync(large);
        Assert.Equal(HttpStatusCode.RequestEntityTooLarge, tooLarge.StatusCode);
        Assert.Equal("payload_too_large", (await tooLarge.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("code").GetString());

        // Undeclared query parameters are refused after the access rule.
        var token = idp.Access("query", "user");
        Assert.Equal(HttpStatusCode.BadRequest, (await app.SendAsync(HttpMethod.Get, "/v1/me?debug=1", bearer: token)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await app.SendAsync(HttpMethod.Get, "/v1/me?debug=1")).StatusCode);
    }

    /// <summary>ASVS V14.4.1: every answer that has a body names its type, JSON, success or error alike.</summary>
    [Fact]
    public async Task EveryAnswerWithABodyNamesItsType()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);
        var token = idp.Access("typed", "user");
        var (session, csrf) = await app.SignInAsync(idp);
        using var large = new StringContent(new string('a', 70_000), System.Text.Encoding.UTF8, "application/json");
        var answers = new List<(string What, HttpResponseMessage Answer)>
        {
            ("GET /healthz", await app.SendAsync(HttpMethod.Get, "/healthz")),
            ("GET /readyz", await app.SendAsync(HttpMethod.Get, "/readyz")),
            ("GET /v1/me", await app.SendAsync(HttpMethod.Get, "/v1/me", bearer: token)),
            ("GET /v1/me anonymous", await app.SendAsync(HttpMethod.Get, "/v1/me")),
            ("GET /v1/me without role", await app.SendAsync(HttpMethod.Get, "/v1/me", bearer: idp.Access("nobody"))),
            ("GET /nowhere", await app.SendAsync(HttpMethod.Get, "/nowhere")),
            ("PUT /v1/me", await app.SendAsync(HttpMethod.Put, "/v1/me", bearer: token)),
            ("POST /v1/me too large", await app.Client.PostAsync(new Uri("/v1/me", UriKind.Relative), large)),
            ("GET /auth/session", await app.SendAsync(HttpMethod.Get, "/auth/session", session: session)),
            ("GET /auth/session anonymous", await app.SendAsync(HttpMethod.Get, "/auth/session")),
            ("POST /auth/logout without CSRF", await app.SendAsync(HttpMethod.Post, "/auth/logout", session: session)),
            ("GET /auth/callback refused", await app.SendAsync(HttpMethod.Get, "/auth/callback?code=x&state=y")),
            ("POST /auth/logout", await app.SendAsync(HttpMethod.Post, "/auth/logout", session: session, csrf: csrf)),
        };
        foreach (var (what, answer) in answers)
        {
            var body = await answer.Content.ReadAsByteArrayAsync();
            var type = answer.Content.Headers.ContentType?.MediaType;
            Assert.True(body.Length == 0 || type is "application/json" or "application/problem+json", $"{what}: {(int)answer.StatusCode} with a body of type {type ?? "none"}");
        }

        Assert.Contains(answers, a => a.Answer.StatusCode == HttpStatusCode.OK && a.Answer.Content.Headers.ContentType is not null);
    }

    [Fact]
    public async Task MetricsAreServedOnTheirOwnAddressAndCanBeSwitchedOff()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        var port = Ports.Free();
        await using (var on = await TestApp.StartAsync(db, idp, settings: new Dictionary<string, string> { ["METRICS_ENABLED"] = "true", ["METRICS_ADDR"] = "127.0.0.1:" + port }))
        {
            await on.SendAsync(HttpMethod.Get, "/healthz");
            using var client = new HttpClient();
            await Eventually.True(async () => (await client.GetStringAsync(new Uri($"http://127.0.0.1:{port}/metrics")))
                .Contains("http_requests_total{method=\"GET\",route=\"/healthz\",status=\"200\"} 1", StringComparison.Ordinal));
            Assert.Equal(HttpStatusCode.NotFound, (await on.SendAsync(HttpMethod.Get, "/metrics")).StatusCode);
        }

        await using var off = await TestApp.StartAsync(db, idp, settings: new Dictionary<string, string> { ["METRICS_ENABLED"] = "false", ["METRICS_ADDR"] = "127.0.0.1:" + port });
        using var refused = new HttpClient();
        await Assert.ThrowsAsync<HttpRequestException>(() => refused.GetStringAsync(new Uri($"http://127.0.0.1:{port}/metrics")));
    }

    [Fact]
    public async Task ReadinessReportsTheDatabase()
    {
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var db = await TestDatabase.CreateAsync();
        await using var app = await TestApp.StartAsync(db, idp, settings: new Dictionary<string, string> { ["DATABASE_URL"] = "postgres://app:x@127.0.0.1:1/app?connect_timeout=1" });
        Assert.Equal(HttpStatusCode.OK, (await app.SendAsync(HttpMethod.Get, "/healthz")).StatusCode);
        var ready = await app.SendAsync(HttpMethod.Get, "/readyz");
        Assert.Equal(HttpStatusCode.ServiceUnavailable, ready.StatusCode);
        var me = await app.SendAsync(HttpMethod.Get, "/v1/me", bearer: idp.Access("dbdown", "user"));
        Assert.Equal(HttpStatusCode.ServiceUnavailable, me.StatusCode);
        var body = await me.Content.ReadAsStringAsync();
        Assert.DoesNotContain("127.0.0.1", body, StringComparison.Ordinal);
        Assert.Contains(app.Logs.Lines, l => l.Contains("dependency unavailable", StringComparison.Ordinal));
    }
}
