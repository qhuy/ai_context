using Api.Platform.Errors;

namespace Api.Platform.Web;

/// <summary>Health of the back (OBS-1): liveness never depends on the database; readiness does.</summary>
public static class Health
{
    /// <summary>Declares GET /healthz and GET /readyz, public and rate limited.</summary>
    public static void Map(RouteTable routes, RateLimiter limiter)
    {
        ArgumentNullException.ThrowIfNull(routes);
        routes.Add("GET", "/healthz", Access.Public, () => JsonResults.Ok(new Status("ok")), limiter);
        routes.Add("GET", "/readyz", Access.Public, ReadyAsync, limiter);
    }

    private static async Task<IResult> ReadyAsync(Database.Database database, CancellationToken cancellationToken) =>
        await database.PingAsync(cancellationToken).ConfigureAwait(false) ? JsonResults.Ok(new Status("ok")) : Problems.Of(Problems.Unavailable);

    private sealed record Status(string Value)
    {
        [System.Text.Json.Serialization.JsonPropertyName("status")]
        public string Value { get; } = Value;
    }
}
