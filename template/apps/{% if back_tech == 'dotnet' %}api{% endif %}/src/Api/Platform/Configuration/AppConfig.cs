using System.Globalization;
using System.Net;

namespace Api.Platform.Configuration;

/// <summary>A configuration that cannot start the back; every problem is listed at once.</summary>
public sealed class ConfigurationException : Exception
{
    /// <summary>Initializes a new instance of the <see cref="ConfigurationException"/> class.</summary>
    public ConfigurationException(IReadOnlyList<string> problems)
        : base(string.Join("; ", problems))
    {
        Problems = problems;
    }

    /// <summary>Initializes a new instance of the <see cref="ConfigurationException"/> class.</summary>
    public ConfigurationException()
        : this([])
    {
    }

    /// <summary>Initializes a new instance of the <see cref="ConfigurationException"/> class.</summary>
    public ConfigurationException(string message)
        : this([message])
    {
    }

    /// <summary>Initializes a new instance of the <see cref="ConfigurationException"/> class.</summary>
    public ConfigurationException(string message, Exception innerException)
        : base(message, innerException)
    {
        Problems = [message];
    }

    /// <summary>Gets the problems found.</summary>
    public IReadOnlyList<string> Problems { get; } = [];
}

/// <summary>
/// The validated configuration of the back, read once at start-up from
/// environment variables (.env.example documents them). Nothing reads the
/// environment afterwards.
/// </summary>
public sealed record AppConfig
{
    /// <summary>Gets the TCP port of the API.</summary>
    public int Port { get; init; } = 8000;

    /// <summary>Gets the IP address the API listens on (127.0.0.1 by default; 0.0.0.0 in the image).</summary>
    public string ListenHost { get; init; } = "127.0.0.1";

    /// <summary>Gets the database URL (postgres://).</summary>
    public string DatabaseUrl { get; init; } = string.Empty;

    /// <summary>Gets the issuer of the tokens, kept exactly: iss must equal it.</summary>
    public string OidcIssuer { get; init; } = string.Empty;

    /// <summary>Gets the audience of the access tokens.</summary>
    public string OidcAudience { get; init; } = string.Empty;

    /// <summary>Gets the public client of the web sign-in (audience of the ID tokens).</summary>
    public string OidcClientId { get; init; } = string.Empty;

    /// <summary>Gets the address of the published keys; empty: read from the discovery document.</summary>
    public string OidcJwksUrl { get; init; } = string.Empty;

    /// <summary>
    /// Gets the address of the discovery document; empty: OIDC_ISSUER/.well-known/openid-configuration.
    /// It differs only when the back reaches the provider by another address than the browser.
    /// </summary>
    public string OidcDiscoveryUrl { get; init; } = string.Empty;

    /// <summary>Gets the public address of the back (callback of the web sign-in).</summary>
    public string PublicBaseUrl { get; init; } = "http://localhost:8000";

    /// <summary>Gets the address of the web front, where a signed-in browser returns.</summary>
    public string WebAppUrl { get; init; } = "http://localhost:3000";

    /// <summary>Gets the origins granted by CORS (never *).</summary>
    public IReadOnlyList<string> AllowedOrigins { get; init; } = [];

    /// <summary>Gets a value indicating whether metrics are served on <see cref="MetricsAddr"/>.</summary>
    public bool MetricsEnabled { get; init; }

    /// <summary>Gets the host:port of the metrics listener.</summary>
    public string MetricsAddr { get; init; } = "127.0.0.1:9090";

    /// <summary>Gets the file where the served routes are written at start-up (conformance suite).</summary>
    public string RoutesFile { get; init; } = string.Empty;

    /// <summary>Gets the log level: debug, info, warn or error.</summary>
    public string LogLevel { get; init; } = "info";

    /// <summary>Gets the header of a trusted proxy that carries the client address; empty: the peer address.</summary>
    public string ClientIpHeader { get; init; } = string.Empty;

    /// <summary>Gets the longest lifetime of a web session.</summary>
    public TimeSpan SessionTtl { get; init; } = TimeSpan.FromHours(10);

    /// <summary>Gets the idle time after which a web session ends.</summary>
    public TimeSpan SessionIdleTtl { get; init; } = TimeSpan.FromMinutes(30);

    /// <summary>Gets the time the requests in flight get to finish at stop.</summary>
    public TimeSpan ShutdownGrace { get; init; } = TimeSpan.FromSeconds(8);

    /// <summary>Reads and validates the configuration of the API.</summary>
    /// <param name="getenv">Environment.GetEnvironmentVariable in production, a dictionary in tests.</param>
    /// <returns>The configuration.</returns>
    /// <exception cref="ConfigurationException">Every problem found, at once.</exception>
    public static AppConfig Load(Func<string, string?> getenv)
    {
        ArgumentNullException.ThrowIfNull(getenv);
        var errors = new List<string>();
        string Get(string name, string fallback)
        {
            var v = getenv(name)?.Trim();
            return string.IsNullOrEmpty(v) ? fallback : v;
        }

        string Required(string name)
        {
            var v = Get(name, string.Empty);
            if (v.Length == 0)
            {
                errors.Add($"{name} is required");
            }

            return v;
        }

        var config = new AppConfig
        {
            DatabaseUrl = Required("DATABASE_URL"),
            OidcIssuer = Required("OIDC_ISSUER"),
            OidcAudience = Required("OIDC_AUDIENCE"),
            OidcClientId = Required("OIDC_CLIENT_ID"),
            OidcJwksUrl = Get("OIDC_JWKS_URL", string.Empty),
            OidcDiscoveryUrl = Get("OIDC_DISCOVERY_URL", string.Empty),
            PublicBaseUrl = Get("PUBLIC_BASE_URL", "http://localhost:8000").TrimEnd('/'),
            WebAppUrl = Get("WEB_APP_URL", "http://localhost:3000").TrimEnd('/'),
            ListenHost = Get("LISTEN_HOST", "127.0.0.1"),
            MetricsAddr = Get("METRICS_ADDR", "127.0.0.1:9090"),
            RoutesFile = Get("ROUTES_FILE", string.Empty),
            LogLevel = Get("LOG_LEVEL", "info").ToLowerInvariant(),
            ClientIpHeader = Get("CLIENT_IP_HEADER", string.Empty),
        };

        if (!int.TryParse(Get("PORT", "8000"), NumberStyles.None, CultureInfo.InvariantCulture, out var port) || port is < 1 or > 65535)
        {
            errors.Add("PORT must be a TCP port number");
        }

        if (!IPAddress.TryParse(config.ListenHost, out _))
        {
            errors.Add("LISTEN_HOST must be an IP address (127.0.0.1, 0.0.0.0)");
        }

        var metrics = ParseBool(Get("METRICS_ENABLED", "false"));
        if (metrics is null)
        {
            errors.Add("METRICS_ENABLED must be true or false");
        }

        var ttl = Durations.Parse(Get("SESSION_TTL", "10h"));
        if (ttl is null || ttl < TimeSpan.FromMinutes(1))
        {
            errors.Add("SESSION_TTL must be a duration of at least 1m");
        }

        var idle = Durations.Parse(Get("SESSION_IDLE_TTL", "30m"));
        if (idle is null || idle < TimeSpan.FromMinutes(1) || (ttl is not null && idle > ttl))
        {
            errors.Add("SESSION_IDLE_TTL must be a duration of at least 1m, at most SESSION_TTL");
        }

        var grace = Durations.Parse(Get("SHUTDOWN_GRACE", "8s"));
        if (grace is null || grace <= TimeSpan.Zero)
        {
            errors.Add("SHUTDOWN_GRACE must be a positive duration");
        }

        foreach (var (name, value) in new[]
        {
            ("OIDC_ISSUER", config.OidcIssuer), ("OIDC_JWKS_URL", config.OidcJwksUrl), ("OIDC_DISCOVERY_URL", config.OidcDiscoveryUrl),
            ("PUBLIC_BASE_URL", config.PublicBaseUrl), ("WEB_APP_URL", config.WebAppUrl),
        })
        {
            if (value.Length > 0 && !IsHttpUrl(value))
            {
                errors.Add($"{name} must be an absolute http or https URL");
            }
        }

        if (config.DatabaseUrl.Length > 0 && DatabaseProblem(config.DatabaseUrl) is { } databaseProblem)
        {
            errors.Add(databaseProblem);
        }

        var origins = new List<string>();
        foreach (var raw in Get("CORS_ALLOWED_ORIGINS", string.Empty).Split(','))
        {
            var origin = raw.Trim();
            if (origin.Length == 0)
            {
                continue;
            }

            if (!IsOrigin(origin))
            {
                errors.Add($"CORS_ALLOWED_ORIGINS: \"{origin}\" is not an origin (scheme://host[:port], never *)");
                continue;
            }

            origins.Add(origin);
        }

        if (metrics == true)
        {
            var metricsPort = MetricsPort(config.MetricsAddr);
            if (metricsPort is null)
            {
                errors.Add("METRICS_ADDR must be host:port");
            }
            else if (metricsPort == port)
            {
                errors.Add("METRICS_ADDR must use another port than PORT");
            }
        }

        if (config.LogLevel is not ("debug" or "info" or "warn" or "error"))
        {
            errors.Add("LOG_LEVEL must be debug, info, warn or error");
        }

        if (errors.Count > 0)
        {
            throw new ConfigurationException(errors);
        }

        return config with
        {
            Port = port,
            MetricsEnabled = metrics == true,
            SessionTtl = ttl!.Value,
            SessionIdleTtl = idle!.Value,
            ShutdownGrace = grace!.Value,
            AllowedOrigins = origins,
        };
    }

    /// <summary>
    /// Reads the configuration of the migrate command: the database and the log
    /// level only, so that a deployment migrates before the API has the rest of
    /// its settings (README, deployment).
    /// </summary>
    /// <param name="getenv">Environment.GetEnvironmentVariable in production, a dictionary in tests.</param>
    /// <returns>The configuration.</returns>
    /// <exception cref="ConfigurationException">Every problem found, at once.</exception>
    public static AppConfig LoadMigration(Func<string, string?> getenv)
    {
        ArgumentNullException.ThrowIfNull(getenv);
        var errors = new List<string>();
        var url = getenv("DATABASE_URL")?.Trim() ?? string.Empty;
        var level = (getenv("LOG_LEVEL")?.Trim() ?? string.Empty).ToLowerInvariant();
        if (url.Length == 0)
        {
            errors.Add("DATABASE_URL is required");
        }
        else if (DatabaseProblem(url) is { } databaseProblem)
        {
            errors.Add(databaseProblem);
        }

        if (level.Length == 0)
        {
            level = "info";
        }
        else if (level is not ("debug" or "info" or "warn" or "error"))
        {
            errors.Add("LOG_LEVEL must be debug, info, warn or error");
        }

        return errors.Count > 0 ? throw new ConfigurationException(errors) : new AppConfig { DatabaseUrl = url, LogLevel = level };
    }

    /// <summary>Port of a host:port address, or null.</summary>
    public static int? MetricsPort(string address)
    {
        ArgumentNullException.ThrowIfNull(address);
        var colon = address.LastIndexOf(':');
        if (colon <= 0 || !int.TryParse(address[(colon + 1)..], NumberStyles.None, CultureInfo.InvariantCulture, out var p) || p is < 1 or > 65535)
        {
            return null;
        }

        return IPAddress.TryParse(address[..colon].Trim('[', ']'), out _) || address[..colon] == "localhost" ? p : null;
    }

    private static bool? ParseBool(string v) => v switch
    {
        "1" or "t" or "T" or "true" or "TRUE" or "True" => true,
        "0" or "f" or "F" or "false" or "FALSE" or "False" => false,
        _ => null,
    };

    private static bool IsHttpUrl(string v) =>
        Uri.TryCreate(v, UriKind.Absolute, out var u) && (u.Scheme == Uri.UriSchemeHttp || u.Scheme == Uri.UriSchemeHttps)
        && u.Host.Length > 0 && u.UserInfo.Length == 0;

    /// <summary>What prevents the use of a database URL, without any part of it (it holds the password); null when nothing does.</summary>
    private static string? DatabaseProblem(string url)
    {
        try
        {
            Database.DatabaseUrl.ToConnectionString(url, 1);
            return null;
        }
        catch (Exception)
        {
            return "DATABASE_URL must be a postgres:// URL, with the parameters sslmode, connect_timeout, search_path, application_name and pool_max_conns only, each valid";
        }
    }

    private static bool IsOrigin(string v) =>
        !v.Contains('*', StringComparison.Ordinal) && Uri.TryCreate(v, UriKind.Absolute, out var u)
        && (u.Scheme == Uri.UriSchemeHttp || u.Scheme == Uri.UriSchemeHttps) && u.Host.Length > 0 && u.UserInfo.Length == 0
        && v.TrimEnd('/') == v && u.AbsolutePath == "/" && u.Query.Length == 0 && u.Fragment.Length == 0;
}

/// <summary>Durations written like 10h, 30m, 8s, 1h30m or 500ms.</summary>
public static class Durations
{
    /// <summary>Parses a duration; null when it cannot be read.</summary>
    public static TimeSpan? Parse(string text)
    {
        ArgumentNullException.ThrowIfNull(text);
        if (text.Length == 0)
        {
            return null;
        }

        var total = TimeSpan.Zero;
        var i = 0;
        while (i < text.Length)
        {
            var start = i;
            while (i < text.Length && (char.IsAsciiDigit(text[i]) || text[i] == '.'))
            {
                i++;
            }

            if (i == start || !double.TryParse(text[start..i], NumberStyles.AllowDecimalPoint, CultureInfo.InvariantCulture, out var n))
            {
                return null;
            }

            var unitStart = i;
            while (i < text.Length && char.IsAsciiLetter(text[i]))
            {
                i++;
            }

            var unit = text[unitStart..i];
            TimeSpan? part = unit switch
            {
                "h" => TimeSpan.FromHours(n),
                "m" => TimeSpan.FromMinutes(n),
                "s" => TimeSpan.FromSeconds(n),
                "ms" => TimeSpan.FromMilliseconds(n),
                _ => null,
            };
            if (part is null)
            {
                return null;
            }

            total += part.Value;
        }

        return total;
    }
}
