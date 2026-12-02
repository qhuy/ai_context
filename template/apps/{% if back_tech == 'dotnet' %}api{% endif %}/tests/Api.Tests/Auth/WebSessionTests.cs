using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Api.Auth;
using Api.Tests.TestSupport;
using Microsoft.Extensions.DependencyInjection;

namespace Api.Tests.Auth;

public sealed class WebSessionTests
{
    private static async Task<JsonElement> SessionInfo(TestApp app, string session) =>
        await (await app.SendAsync(HttpMethod.Get, "/auth/session", session: session)).Content.ReadFromJsonAsync<JsonElement>();

    [Fact]
    public async Task WebSessionLifecycle()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);

        var login = await app.SendAsync(HttpMethod.Get, "/auth/login");
        Assert.Equal(HttpStatusCode.Found, login.StatusCode);
        var location = login.Headers.Location!.ToString();
        Assert.StartsWith(idp.Url + "/authorize?", location, StringComparison.Ordinal);
        foreach (var part in new[] { "response_type=code", "client_id=app", "scope=openid", "code_challenge_method=S256", "max_age=1800", "redirect_uri=" + Uri.EscapeDataString(app.Config.PublicBaseUrl + "/auth/callback") })
        {
            Assert.Contains(part, location, StringComparison.Ordinal);
        }

        var setCookie = login.Headers.GetValues("Set-Cookie").Single();
        Assert.StartsWith("__Host-login=", setCookie, StringComparison.Ordinal);
        foreach (var attribute in new[] { "path=/", "secure", "httponly", "samesite=lax" })
        {
            Assert.Contains(attribute, setCookie.ToLowerInvariant(), StringComparison.Ordinal);
        }

        Assert.Equal(HttpStatusCode.BadRequest, (await app.SendAsync(HttpMethod.Get, "/auth/login?prompt=none")).StatusCode);

        var (session, csrf) = await app.SignInAsync(idp);
        Assert.Contains(app.Logs.Lines, l => l.Contains("auth.login.succeeded", StringComparison.Ordinal));
        var info = await SessionInfo(app, session);
        Assert.True(info.GetProperty("authenticated").GetBoolean());
        Assert.NotEqual(session, csrf);
        Assert.Equal(idp.Issuer, info.GetProperty("user").GetProperty("issuer").GetString());
        Assert.Equal(1, await db.ScalarAsync("SELECT count(*) FROM web_sessions"));
        Assert.Equal(0, await db.ScalarAsync($"SELECT count(*) FROM web_sessions WHERE csrf_token = '{session}'"));

        // A new session at each sign-in.
        var (second, _) = await app.SignInAsync(idp);
        Assert.NotEqual(session, second);

        // Sign-out needs the CSRF token, closes the session on the server and revokes the refresh token at the provider.
        Assert.Equal(HttpStatusCode.Forbidden, (await app.SendAsync(HttpMethod.Post, "/auth/logout", session: session)).StatusCode);
        var logout = await app.SendAsync(HttpMethod.Post, "/auth/logout", session: session, csrf: csrf, requestId: "logout-1");
        Assert.Equal(HttpStatusCode.NoContent, logout.StatusCode);
        Assert.Contains("__Host-session=;", logout.Headers.GetValues("Set-Cookie").Single(), StringComparison.Ordinal);
        Assert.Single(idp.Revoked);
        Assert.Contains(app.Logs.Where("request_id", "logout-1"), e => e.TryGetProperty("event", out var v) && v.GetString() == "auth.session.revoked");
        Assert.False((await SessionInfo(app, session)).GetProperty("authenticated").GetBoolean());
        Assert.Equal(HttpStatusCode.Unauthorized, (await app.SendAsync(HttpMethod.Get, "/v1/me", session: session)).StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, (await app.SendAsync(HttpMethod.Post, "/auth/logout", session: session)).StatusCode);
        Assert.False((await SessionInfo(app, "unknown")).GetProperty("authenticated").GetBoolean());
        Assert.Equal(HttpStatusCode.NoContent, (await app.SendAsync(HttpMethod.Post, "/auth/logout")).StatusCode);
    }

    [Fact]
    public async Task CallbackRefusals()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);
        var login = await app.SendAsync(HttpMethod.Get, "/auth/login");
        var cookie = TestApp.CookieOf(login, "__Host-login");
        var state = System.Web.HttpUtility.ParseQueryString(login.Headers.Location!.Query)["state"]!;

        async Task<HttpStatusCode> Callback(string query, string? bound = null)
        {
            using var request = new HttpRequestMessage(HttpMethod.Get, "/auth/callback?" + query);
            request.Headers.Add("Cookie", "__Host-login=" + (bound ?? cookie));
            return (await app.Client.SendAsync(request)).StatusCode;
        }

        Assert.Equal(HttpStatusCode.BadRequest, await Callback("code=c&state=" + state + "&debug=1"));
        Assert.Equal(HttpStatusCode.BadRequest, await Callback("code=" + new string('c', 2049) + "&state=" + state));
        Assert.Equal(HttpStatusCode.BadRequest, await Callback("code=c&code=d&state=" + state));
        Assert.Equal(HttpStatusCode.BadRequest, await Callback("code=c&state=" + state + "&iss=" + Uri.EscapeDataString("http://evil")));
        Assert.Equal(HttpStatusCode.BadRequest, await Callback("code=c&state=" + state, bound: "other-browser"));
        Assert.Equal(HttpStatusCode.BadRequest, await Callback("state=" + state));
        Assert.Equal(HttpStatusCode.BadRequest, await Callback("code=c&state=unknown", bound: "unknown"));
        Assert.Equal(HttpStatusCode.BadRequest, await Callback("code=refused&state=" + state)); // the provider refuses the code
        Assert.Equal(HttpStatusCode.BadRequest, await Callback("code=again&state=" + state)); // the state was spent
        Assert.Equal(0, await db.ScalarAsync("SELECT count(*) FROM web_sessions"));
        Assert.Equal(7, app.Logs.Where("event", "auth.login.failed").Count); // the unknown and the repeated parameter are refused by the route table, before the handler
    }

    [Fact]
    public async Task IdTokenChecks()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);

        foreach (var (claim, value) in new (string, object)[] { ("nonce", "other"), ("sub", "somebody-else"), ("aud", "other-client"), ("iss", "http://evil"), ("exp", 1) })
        {
            idp.ChangeIdToken = claims => claims[claim] = value;
            Assert.Equal(HttpStatusCode.BadRequest, (await StartAndReturn(app, idp)).StatusCode);
            Assert.Equal("id token refused", app.Logs.Where("event", "auth.login.failed")[^1].GetProperty("reason").GetString());
        }

        Assert.Equal(0, await db.ScalarAsync("SELECT count(*) FROM web_sessions"));
        idp.ChangeIdToken = null;
        idp.OmitAuthTime = true; // a provider that states no auth_time: the freshness rests on it
        Assert.Equal(HttpStatusCode.Found, (await StartAndReturn(app, idp)).StatusCode);
    }

    [Fact]
    public async Task SignInFailsCleanlyWhenTheProviderFails()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);
        idp.Broken = true;
        Assert.Equal(HttpStatusCode.ServiceUnavailable, (await StartAndReturn(app, idp)).StatusCode);
        idp.Broken = false;
        idp.Issuer = idp.Url + "/wrong";
        Assert.Equal(HttpStatusCode.BadRequest, (await StartAndReturn(app, idp)).StatusCode); // tokens of another issuer
    }

    [Fact]
    public async Task SignInIsUnavailableWithoutDiscovery()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        idp.DiscoveryDown = true;
        await using var app = await TestApp.StartAsync(db, idp);
        var login = await app.SendAsync(HttpMethod.Get, "/auth/login");
        Assert.Equal(HttpStatusCode.ServiceUnavailable, login.StatusCode);
    }

    [Fact]
    public async Task RefreshRotatesAndEndsWithTheRefreshToken()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        var clock = new TestClock();
        await using var app = await TestApp.StartAsync(db, idp, clock);
        idp.AccessTtl = TimeSpan.FromMinutes(2);
        var (session, _) = await app.SignInAsync(idp);
        var liveBefore = idp.LiveRefreshTokens;

        clock.Advance(TimeSpan.FromMinutes(3)); // the access token expired: the next request refreshes it
        idp.Clock = clock;
        var me = await app.SendAsync(HttpMethod.Get, "/v1/me", session: session, requestId: "refresh-1");
        Assert.Equal(HttpStatusCode.OK, me.StatusCode);
        Assert.Contains(app.Logs.Where("request_id", "refresh-1"), e => e.TryGetProperty("event", out var v) && v.GetString() == "auth.token.refreshed");
        Assert.Equal(liveBefore, idp.LiveRefreshTokens); // one spent, one issued

        clock.Advance(TimeSpan.FromMinutes(3));
        idp.RefuseRefresh = true; // the provider refuses: the session ends
        Assert.Equal(HttpStatusCode.Unauthorized, (await app.SendAsync(HttpMethod.Get, "/v1/me", session: session)).StatusCode);
        Assert.Equal(0, await db.ScalarAsync("SELECT count(*) FROM web_sessions"));
    }

    /// <summary>The refresh token is replaced at each use (rotation): a provider that keeps it ends the session.</summary>
    [Theory]
    [InlineData("same")]
    [InlineData("empty")]
    [InlineData("absent")]
    public async Task ARefreshWithoutRotationEndsTheSession(string answer)
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        var clock = new TestClock();
        await using var app = await TestApp.StartAsync(db, idp, clock);
        idp.AccessTtl = TimeSpan.FromMinutes(2);
        var (session, _) = await app.SignInAsync(idp);
        clock.Advance(TimeSpan.FromMinutes(3));
        idp.Clock = clock;
        idp.RefreshAnswer = answer;
        Assert.Equal(HttpStatusCode.Unauthorized, (await app.SendAsync(HttpMethod.Get, "/v1/me", session: session)).StatusCode);
        Assert.Equal(0, await db.ScalarAsync("SELECT count(*) FROM web_sessions"));
        Assert.Empty(app.Logs.Where("event", "auth.token.refreshed"));
        Assert.Contains(app.Logs.Lines, l => l.Contains("session ended: refresh token not rotated", StringComparison.Ordinal));
    }

    /// <summary>A provider that limits the client for a while (429) makes the refresh unavailable, never ends the session.</summary>
    [Fact]
    public async Task AThrottledProviderKeepsTheSession()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        var clock = new TestClock();
        await using var app = await TestApp.StartAsync(db, idp, clock);
        idp.AccessTtl = TimeSpan.FromMinutes(2);
        var (session, _) = await app.SignInAsync(idp);
        clock.Advance(TimeSpan.FromMinutes(3));
        idp.Clock = clock;
        idp.Throttled = 1;
        Assert.Equal(HttpStatusCode.ServiceUnavailable, (await app.SendAsync(HttpMethod.Get, "/v1/me", session: session)).StatusCode);
        Assert.Equal(1, await db.ScalarAsync("SELECT count(*) FROM web_sessions"));
        Assert.Equal(HttpStatusCode.OK, (await app.SendAsync(HttpMethod.Get, "/v1/me", session: session)).StatusCode);
        Assert.Single(app.Logs.Where("event", "auth.token.refreshed"));

        idp.Throttled = 1; // at the sign-in too: unavailable, not refused
        var start = await app.SendAsync(HttpMethod.Get, "/auth/login");
        using var browser = new HttpClient(new HttpClientHandler { AllowAutoRedirect = false });
        var authorize = await browser.GetAsync(start.Headers.Location);
        using var callback = new HttpRequestMessage(HttpMethod.Get, authorize.Headers.Location);
        callback.Headers.Add("Cookie", "__Host-login=" + TestApp.CookieOf(start, "__Host-login"));
        Assert.Equal(HttpStatusCode.ServiceUnavailable, (await app.Client.SendAsync(callback)).StatusCode);
    }

    [Fact]
    public async Task ConcurrentRequestsRefreshOnce()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        var clock = new TestClock();
        await using var app = await TestApp.StartAsync(db, idp, clock);
        idp.AccessTtl = TimeSpan.FromMinutes(2);
        var (session, _) = await app.SignInAsync(idp);
        clock.Advance(TimeSpan.FromMinutes(3));
        idp.Clock = clock;
        var answers = await Task.WhenAll(Enumerable.Range(0, 8).Select(_ => app.SendAsync(HttpMethod.Get, "/v1/me", session: session)));
        Assert.All(answers, a => Assert.Equal(HttpStatusCode.OK, a.StatusCode));
        Assert.Single(app.Logs.Where("event", "auth.token.refreshed"));
    }

    [Fact]
    public async Task SessionEndsWhenIdleOrTooOld()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        var clock = new TestClock();
        await using var app = await TestApp.StartAsync(db, idp, clock, new Dictionary<string, string> { ["SESSION_IDLE_TTL"] = "10m", ["SESSION_TTL"] = "30m" });
        idp.AccessTtl = TimeSpan.FromHours(2);
        idp.Clock = clock;

        var (idle, _) = await app.SignInAsync(idp);
        clock.Advance(TimeSpan.FromMinutes(9));
        Assert.True((await SessionInfo(app, idle)).GetProperty("authenticated").GetBoolean()); // activity
        clock.Advance(TimeSpan.FromMinutes(9));
        Assert.True((await SessionInfo(app, idle)).GetProperty("authenticated").GetBoolean()); // still within 10 min of the last request
        clock.Advance(TimeSpan.FromMinutes(11));
        Assert.False((await SessionInfo(app, idle)).GetProperty("authenticated").GetBoolean());

        var (old, _) = await app.SignInAsync(idp);
        for (var i = 0; i < 4; i++)
        {
            clock.Advance(TimeSpan.FromMinutes(8));
            await SessionInfo(app, old);
        }

        Assert.False((await SessionInfo(app, old)).GetProperty("authenticated").GetBoolean()); // beyond SESSION_TTL
        Assert.Equal(0, await db.ScalarAsync("SELECT count(*) FROM web_sessions"));
    }

    [Fact]
    public async Task SessionSurvivesARestart()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        string session;
        await using (var first = await TestApp.StartAsync(db, idp))
        {
            (session, _) = await first.SignInAsync(idp);
        }

        await using var second = await TestApp.StartAsync(db, idp);
        Assert.True((await SessionInfo(second, session)).GetProperty("authenticated").GetBoolean());
        Assert.Equal(HttpStatusCode.OK, (await second.SendAsync(HttpMethod.Get, "/v1/me", session: session)).StatusCode);
    }

    [Fact]
    public async Task AccessExpiryNeverExceedsTheSignedExpiry()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);
        var sessions = app.Services.GetRequiredService<WebSessions>();
        var now = DateTimeOffset.UtcNow;
        var signed = now.AddMinutes(5);
        Assert.InRange(sessions.AccessExpiry(new ProviderTokens("a", "i", "r", 3600), signed), now.AddMinutes(4), signed);
        Assert.InRange(sessions.AccessExpiry(new ProviderTokens("a", "i", "r", 0), signed), now.AddMinutes(4), signed);
        Assert.InRange(sessions.AccessExpiry(new ProviderTokens("a", "i", "r", 60), signed), now.AddSeconds(50), now.AddSeconds(60));
    }

    [Fact]
    public async Task SignInAsksForARecentAuthentication()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        var clock = new TestClock();
        await using var app = await TestApp.StartAsync(db, idp, clock, new Dictionary<string, string> { ["SESSION_IDLE_TTL"] = "1m" });
        idp.AccessTtl = TimeSpan.FromHours(1);
        idp.SignInAs("alice", "user");
        clock.Advance(TimeSpan.FromMinutes(10)); // the provider still says the authentication happened 10 minutes ago
        var answer = await StartAndReturn(app, idp);
        Assert.Equal(HttpStatusCode.BadRequest, answer.StatusCode);
        Assert.Contains(app.Logs.Where("event", "auth.login.failed"), e => e.GetProperty("reason").GetString() == "authentication older than max_age");
    }

    /// <summary>The answer of the token endpoint is bounded in time: a provider that never ends its answer holds nothing.</summary>
    [Fact]
    public async Task AnAnswerThatNeverEndsIsBounded()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);
        idp.NeverEnds = true;
        var answer = await StartAndReturn(app, idp).WaitAsync(TimeSpan.FromSeconds(20));
        Assert.Equal(HttpStatusCode.ServiceUnavailable, answer.StatusCode);
    }

    /// <summary>A browser that goes away during a refresh or a sign-out must not lose the new refresh token nor keep the session.</summary>
    [Fact]
    public async Task AClientThatLeavesNeverBreaksTheRotationNorTheSignOut()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        var clock = new TestClock();
        await using var app = await TestApp.StartAsync(db, idp, clock);
        idp.AccessTtl = TimeSpan.FromMinutes(2);
        var (session, csrf) = await app.SignInAsync(idp);
        clock.Advance(TimeSpan.FromMinutes(3));
        idp.Clock = clock;
        idp.ResponseDelay = TimeSpan.FromSeconds(2);
        await LeaveDuring(app, idp, HttpMethod.Get, "/v1/me", session, null);
        Assert.Equal(HttpStatusCode.OK, (await app.SendAsync(HttpMethod.Get, "/v1/me", session: session)).StatusCode);

        await LeaveDuring(app, idp, HttpMethod.Post, "/auth/logout", session, csrf);
        await Eventually.True(async () => !(await SessionInfo(app, session)).GetProperty("authenticated").GetBoolean());
        Assert.Single(idp.Revoked);
    }

    /// <summary>Sends a request and leaves as soon as the provider received the call it causes.</summary>
    private static async Task LeaveDuring(TestApp app, FakeIdentityProvider idp, HttpMethod method, string path, string session, string? csrf)
    {
        using var leaving = new CancellationTokenSource();
        using var request = new HttpRequestMessage(method, path);
        request.Headers.Add("Cookie", "__Host-session=" + session);
        if (csrf is not null)
        {
            request.Headers.Add("X-CSRF-Token", csrf);
        }

        var before = idp.Calls;
        var answer = app.Client.SendAsync(request, leaving.Token);
        await Eventually.True(() => idp.Calls > before);
        await leaving.CancelAsync();
        await Assert.ThrowsAnyAsync<OperationCanceledException>(() => answer);
    }

    /// <summary>Runs the whole web sign-in and returns the answer of the callback.</summary>
    private static async Task<HttpResponseMessage> StartAndReturn(TestApp app, FakeIdentityProvider idp)
    {
        var start = await app.SendAsync(HttpMethod.Get, "/auth/login");
        if (start.StatusCode != HttpStatusCode.Found)
        {
            return start;
        }

        using var browser = new HttpClient(new HttpClientHandler { AllowAutoRedirect = false });
        var authorize = await browser.GetAsync(start.Headers.Location);
        using var callback = new HttpRequestMessage(HttpMethod.Get, authorize.Headers.Location);
        callback.Headers.Add("Cookie", "__Host-login=" + TestApp.CookieOf(start, "__Host-login"));
        return await app.Client.SendAsync(callback);
    }
}
