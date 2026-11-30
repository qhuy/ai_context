using System.Globalization;
using System.Net;
using Api.Platform.Errors;

namespace Api.Platform.Web;

/// <summary>
/// Bounds the calls of each client to a sensitive endpoint: a token bucket of
/// burst calls refilled over a window. A client that keeps calling once
/// refused is blocked progressively longer (the refill time plus 2, 4, 8…
/// seconds, at most five minutes): the slowdown asked by stack-auth.md. The
/// state is per instance and only protective: losing it on a restart never
/// breaks a request.
/// </summary>
public sealed class RateLimiter
{
    private const int MaxClients = 10_000;
    private readonly double burst;
    private readonly double perSecond;
    private readonly TimeSpan maxBlock = TimeSpan.FromMinutes(5);
    private readonly string header;
    private readonly TimeProvider clock;
    private readonly Lock gate = new();
    private Dictionary<string, Bucket> clients = new(StringComparer.Ordinal);

    /// <summary>Initializes a new instance of the <see cref="RateLimiter"/> class.</summary>
    /// <param name="burst">Calls allowed per window and per client.</param>
    /// <param name="window">Refill window.</param>
    /// <param name="clientIpHeader">Header of a trusted proxy that carries the client address (CLIENT_IP_HEADER); empty: the peer address.</param>
    /// <param name="clock">Clock (tests).</param>
    public RateLimiter(int burst, TimeSpan window, string clientIpHeader, TimeProvider? clock = null)
    {
        this.burst = burst;
        perSecond = burst / window.TotalSeconds;
        header = clientIpHeader;
        this.clock = clock ?? TimeProvider.System;
    }

    /// <summary>Takes one call of <paramref name="client"/>; when refused, gives the seconds to wait.</summary>
    public bool Allow(string client, out int waitSeconds)
    {
        lock (gate)
        {
            var now = clock.GetUtcNow();
            if (!clients.TryGetValue(client, out var b))
            {
                if (clients.Count >= MaxClients)
                {
                    Prune(now);
                }

                b = new Bucket { Tokens = burst, Last = now };
                clients[client] = b;
            }

            b.Tokens = Math.Min(burst, b.Tokens + ((now - b.Last).TotalSeconds * perSecond));
            b.Last = now;
            if (now < b.Blocked || b.Tokens < 1)
            {
                b.Strikes++;
                var refill = TimeSpan.FromSeconds(Math.Max(0, 1 - b.Tokens) / perSecond);
                var block = refill + TimeSpan.FromSeconds(1 << Math.Min(b.Strikes, 16));
                if (block > maxBlock)
                {
                    block = maxBlock;
                }

                b.Blocked = now + block;
                waitSeconds = Math.Max(1, (int)Math.Ceiling(block.TotalSeconds));
                return false;
            }

            b.Strikes = 0;
            b.Tokens--;
            waitSeconds = 0;
            return true;
        }
    }

    /// <summary>Takes one call of the client of <paramref name="context"/>.</summary>
    public bool Allow(HttpContext context, out int waitSeconds) => Allow(ClientIp(context), out waitSeconds);

    /// <summary>The answer of a refused call: 429 rate_limited with Retry-After.</summary>
    public IResult Refuse(HttpContext context, int waitSeconds)
    {
        ArgumentNullException.ThrowIfNull(context);
        context.Response.Headers.RetryAfter = waitSeconds.ToString(CultureInfo.InvariantCulture);
        return Problems.Of(Problems.RateLimited);
    }

    /// <summary>
    /// The address of the client: the trusted proxy header when configured and
    /// well formed (for a list such as X-Forwarded-For, its last value, the one
    /// the trusted proxy appended), otherwise the peer address.
    /// </summary>
    public string ClientIp(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        if (header.Length > 0)
        {
            var values = context.Request.Headers[header].ToString().Split(',');
            if (IPAddress.TryParse(values[^1].Trim(), out var ip))
            {
                return ip.ToString();
            }
        }

        return context.Connection.RemoteIpAddress?.ToString() ?? "unknown";
    }

    private void Prune(DateTimeOffset now)
    {
        foreach (var (key, b) in clients.ToList())
        {
            if (now > b.Blocked && b.Tokens + ((now - b.Last).TotalSeconds * perSecond) >= burst)
            {
                clients.Remove(key);
            }
        }

        if (clients.Count >= MaxClients)
        {
            clients = new Dictionary<string, Bucket>(StringComparer.Ordinal);
        }
    }

    private sealed class Bucket
    {
        public double Tokens { get; set; }

        public DateTimeOffset Last { get; set; }

        public DateTimeOffset Blocked { get; set; }

        public int Strikes { get; set; }
    }
}
