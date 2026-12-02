using Api.Platform.Configuration;

namespace Api.Tests.Platform;

public sealed class ConfigurationTests
{
    private static readonly Dictionary<string, string> Valid = new(StringComparer.Ordinal)
    {
        ["DATABASE_URL"] = "postgres://app:x@localhost:5432/app",
        ["OIDC_ISSUER"] = "http://localhost:8080/realms/app/",
        ["OIDC_AUDIENCE"] = "app-api",
        ["OIDC_CLIENT_ID"] = "app",
    };

    private static AppConfig Load(Dictionary<string, string> env) => AppConfig.Load(n => env.GetValueOrDefault(n));

    private static Dictionary<string, string> With(params (string Key, string Value)[] changes)
    {
        var env = new Dictionary<string, string>(Valid, StringComparer.Ordinal);
        foreach (var (key, value) in changes)
        {
            env[key] = value;
        }

        return env;
    }

    [Fact]
    public void LoadsTheDefaultsAndKeepsTheIssuerExactly()
    {
        var c = Load(Valid);
        Assert.Equal("http://localhost:8080/realms/app/", c.OidcIssuer);
        Assert.Equal(8000, c.Port);
        Assert.Equal("127.0.0.1", c.ListenHost);
        Assert.False(c.MetricsEnabled);
        Assert.Equal(TimeSpan.FromHours(10), c.SessionTtl);
        Assert.Equal(TimeSpan.FromMinutes(30), c.SessionIdleTtl);
        Assert.Equal(TimeSpan.FromSeconds(8), c.ShutdownGrace);
        Assert.Equal("info", c.LogLevel);
        Assert.Empty(c.AllowedOrigins);
    }

    [Fact]
    public void ReadsEverySetting()
    {
        var c = Load(With(("PORT", "9000"), ("LISTEN_HOST", "0.0.0.0"), ("METRICS_ENABLED", "true"), ("METRICS_ADDR", "127.0.0.1:9191"),
            ("CORS_ALLOWED_ORIGINS", "http://localhost:3000, https://app.example.com"), ("SESSION_TTL", "1h30m"), ("SESSION_IDLE_TTL", "15m"),
            ("SHUTDOWN_GRACE", "500ms"), ("LOG_LEVEL", "WARN"), ("PUBLIC_BASE_URL", "https://api.example.com/"), ("CLIENT_IP_HEADER", "X-Forwarded-For"),
            ("OIDC_JWKS_URL", "http://idp/jwks"), ("ROUTES_FILE", "/tmp/routes")));
        Assert.Equal(9000, c.Port);
        Assert.True(c.MetricsEnabled);
        Assert.Equal(["http://localhost:3000", "https://app.example.com"], c.AllowedOrigins);
        Assert.Equal(TimeSpan.FromMinutes(90), c.SessionTtl);
        Assert.Equal(TimeSpan.FromMilliseconds(500), c.ShutdownGrace);
        Assert.Equal("warn", c.LogLevel);
        Assert.Equal("https://api.example.com", c.PublicBaseUrl);
        Assert.Equal("X-Forwarded-For", c.ClientIpHeader);
        Assert.Equal("/tmp/routes", c.RoutesFile);
    }

    [Fact]
    public void ReportsEveryProblemAtOnce()
    {
        var e = Assert.Throws<ConfigurationException>(() => Load(new Dictionary<string, string>
        {
            ["PORT"] = "70000",
            ["LISTEN_HOST"] = "localhost",
            ["METRICS_ENABLED"] = "maybe",
            ["SESSION_TTL"] = "30s",
            ["SESSION_IDLE_TTL"] = "x",
            ["SHUTDOWN_GRACE"] = "0s",
            ["CORS_ALLOWED_ORIGINS"] = "*",
            ["LOG_LEVEL"] = "trace",
            ["DATABASE_URL"] = "mysql://x",
            ["OIDC_ISSUER"] = "ftp://idp",
            ["OIDC_AUDIENCE"] = "a",
            ["OIDC_CLIENT_ID"] = "c",
            ["WEB_APP_URL"] = "http://user:pw@host",
        }));
        foreach (var expected in new[] { "PORT", "LISTEN_HOST", "METRICS_ENABLED", "SESSION_TTL", "SESSION_IDLE_TTL", "SHUTDOWN_GRACE", "CORS_ALLOWED_ORIGINS", "LOG_LEVEL", "DATABASE_URL", "OIDC_ISSUER", "WEB_APP_URL" })
        {
            Assert.Contains(e.Problems, p => p.StartsWith(expected, StringComparison.Ordinal));
        }
    }

    [Theory]
    [InlineData("DATABASE_URL")]
    [InlineData("OIDC_ISSUER")]
    [InlineData("OIDC_AUDIENCE")]
    [InlineData("OIDC_CLIENT_ID")]
    public void RequiresTheIdentityAndTheDatabase(string name)
    {
        var env = new Dictionary<string, string>(Valid, StringComparer.Ordinal);
        env.Remove(name);
        var e = Assert.Throws<ConfigurationException>(() => Load(env));
        Assert.Contains(name + " is required", e.Problems);
    }

    [Theory]
    [InlineData("postgres://app:s3cret@localhost/app?sslmode=maybe")]
    [InlineData("postgres://app:s3cret@localhost/app?unknown=1")]
    [InlineData("postgres://app:s3cret@localhost/app?connect_timeout=soon")]
    public void ADatabaseUrlThatCannotBeUsedIsReportedWithoutItsPassword(string url)
    {
        var e = Assert.Throws<ConfigurationException>(() => Load(With(("DATABASE_URL", url))));
        Assert.Contains(e.Problems, p => p.StartsWith("DATABASE_URL", StringComparison.Ordinal));
        Assert.DoesNotContain("s3cret", e.Message, StringComparison.Ordinal);
        Assert.Throws<ConfigurationException>(() => AppConfig.LoadMigration(n => n == "DATABASE_URL" ? url : null));
    }

    [Theory]
    [InlineData("http://localhost:3000/")]
    [InlineData("http://localhost:3000/app")]
    [InlineData("http://*.example.com")]
    [InlineData("localhost:3000")]
    public void RefusesWhatIsNotAnOrigin(string origin) =>
        Assert.Throws<ConfigurationException>(() => Load(With(("CORS_ALLOWED_ORIGINS", origin))));

    [Fact]
    public void MetricsNeedTheirOwnPort()
    {
        Assert.Throws<ConfigurationException>(() => Load(With(("METRICS_ENABLED", "1"), ("METRICS_ADDR", "127.0.0.1:8000"))));
        Assert.Throws<ConfigurationException>(() => Load(With(("METRICS_ENABLED", "1"), ("METRICS_ADDR", "nowhere"))));
        Assert.Equal(9090, AppConfig.MetricsPort("[::1]:9090"));
        Assert.Null(AppConfig.MetricsPort("host:9090"));
    }

    [Fact]
    public void MigrationReadsTheDatabaseOnly()
    {
        var c = AppConfig.LoadMigration(n => n == "DATABASE_URL" ? "postgres://app:x@db/app" : null);
        Assert.Equal("info", c.LogLevel);
        Assert.Throws<ConfigurationException>(() => AppConfig.LoadMigration(_ => null));
        Assert.Throws<ConfigurationException>(() => AppConfig.LoadMigration(n => n == "DATABASE_URL" ? "postgres://db/app" : "loud"));
        Assert.Throws<ConfigurationException>(() => AppConfig.LoadMigration(n => n == "DATABASE_URL" ? "http://db/app" : null));
    }

    [Theory]
    [InlineData("10h", 36000)]
    [InlineData("1h30m", 5400)]
    [InlineData("1.5s", 1.5)]
    [InlineData("250ms", 0.25)]
    public void ReadsDurations(string text, double seconds) => Assert.Equal(TimeSpan.FromSeconds(seconds), Durations.Parse(text));

    [Theory]
    [InlineData("")]
    [InlineData("10")]
    [InlineData("h")]
    [InlineData("3d")]
    public void RefusesUnreadableDurations(string text) => Assert.Null(Durations.Parse(text));

    [Fact]
    public void ConfigurationExceptionKeepsItsProblems()
    {
        Assert.Empty(new ConfigurationException().Problems);
        Assert.Equal(["x"], new ConfigurationException("x").Problems);
        Assert.Equal(["y"], new ConfigurationException("y", new InvalidOperationException()).Problems);
    }
}
