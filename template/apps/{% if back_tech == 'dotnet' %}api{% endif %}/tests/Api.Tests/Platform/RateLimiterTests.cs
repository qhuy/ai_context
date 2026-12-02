using System.Net;
using Api.Platform.Web;
using Api.Tests.TestSupport;
using Microsoft.AspNetCore.Http;

namespace Api.Tests.Platform;

public sealed class RateLimiterTests
{
    [Fact]
    public void AllowsTheBurstThenRefuses()
    {
        var clock = new TestClock(frozen: true);
        var limiter = new RateLimiter(3, TimeSpan.FromMinutes(1), string.Empty, clock);
        for (var i = 0; i < 3; i++)
        {
            Assert.True(limiter.Allow("a", out _));
        }

        Assert.False(limiter.Allow("a", out var wait));
        Assert.True(wait >= 1);
        Assert.True(limiter.Allow("b", out _));
        clock.Advance(TimeSpan.FromMinutes(10));
        Assert.True(limiter.Allow("a", out _));
    }

    [Fact]
    public void LimiterBlocksProgressively()
    {
        var clock = new TestClock(frozen: true);
        var limiter = new RateLimiter(1, TimeSpan.FromSeconds(1), string.Empty, clock);
        Assert.True(limiter.Allow("a", out _));
        var waits = new List<int>();
        for (var i = 0; i < 4; i++)
        {
            Assert.False(limiter.Allow("a", out var wait));
            waits.Add(wait);
        }

        Assert.True(waits.Zip(waits.Skip(1)).All(p => p.Second > p.First), "refusals must block longer and longer: " + string.Join(' ', waits));
        for (var i = 0; i < 20; i++)
        {
            limiter.Allow("a", out _);
        }

        limiter.Allow("a", out var capped);
        Assert.Equal(300, capped);
    }

    [Fact]
    public void ReadsTheClientAddress()
    {
        var context = new DefaultHttpContext();
        context.Connection.RemoteIpAddress = IPAddress.Parse("10.0.0.1");
        context.Request.Headers["X-Forwarded-For"] = "1.2.3.4, 203.0.113.9";
        Assert.Equal("10.0.0.1", new RateLimiter(1, TimeSpan.FromSeconds(1), string.Empty).ClientIp(context));
        Assert.Equal("203.0.113.9", new RateLimiter(1, TimeSpan.FromSeconds(1), "X-Forwarded-For").ClientIp(context));
        context.Request.Headers["X-Forwarded-For"] = "garbage";
        Assert.Equal("10.0.0.1", new RateLimiter(1, TimeSpan.FromSeconds(1), "X-Forwarded-For").ClientIp(context));
    }

    [Fact]
    public async Task RefusesWithRetryAfter()
    {
        var context = new DefaultHttpContext();
        context.Response.Body = new MemoryStream();
        await new RateLimiter(1, TimeSpan.FromSeconds(1), string.Empty).Refuse(context, 7).ExecuteAsync(context);
        Assert.Equal(429, context.Response.StatusCode);
        Assert.Equal("7", context.Response.Headers.RetryAfter.ToString());
    }

    [Fact]
    public void ForgetsQuietClientsUnderAFlood()
    {
        var clock = new TestClock(frozen: true);
        var limiter = new RateLimiter(2, TimeSpan.FromSeconds(1), string.Empty, clock);
        for (var i = 0; i < 10_001; i++)
        {
            limiter.Allow("client-" + i, out _);
        }

        clock.Advance(TimeSpan.FromSeconds(5));
        Assert.True(limiter.Allow("late", out _));
    }
}
