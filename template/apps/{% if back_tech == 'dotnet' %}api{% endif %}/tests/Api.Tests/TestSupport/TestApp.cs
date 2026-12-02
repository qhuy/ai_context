using System.Collections.Concurrent;
using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Api.Platform.Configuration;
using Api.Platform.Logging;
using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.Logging;

namespace Api.Tests.TestSupport;

/// <summary>
/// The back started in this process (Program.Build), on a free port, with a
/// test database, the fake provider and its log events captured. The client
/// keeps no cookie and follows no redirection: tests see every answer.
/// </summary>
public sealed class TestApp : IAsyncDisposable
{
    private readonly WebApplication app;

    private TestApp(WebApplication app, AppConfig config, LogCapture logs)
    {
        this.app = app;
        Config = config;
        Logs = logs;
        Client = new HttpClient(new HttpClientHandler { AllowAutoRedirect = false, UseCookies = false }) { BaseAddress = new Uri("http://127.0.0.1:" + config.Port.ToString(CultureInfo.InvariantCulture)) };
    }

    /// <summary>Gets the configuration of the back.</summary>
    public AppConfig Config { get; }

    /// <summary>Gets the client of the back.</summary>
    public HttpClient Client { get; }

    /// <summary>Gets the log events written by the back.</summary>
    public LogCapture Logs { get; }

    /// <summary>Gets the services of the back.</summary>
    public IServiceProvider Services => app.Services;

    /// <summary>Starts the back.</summary>
    public static async Task<TestApp> StartAsync(TestDatabase database, FakeIdentityProvider provider, TimeProvider? clock = null, IDictionary<string, string>? settings = null)
    {
        ArgumentNullException.ThrowIfNull(database);
        ArgumentNullException.ThrowIfNull(provider);
        var port = Ports.Free();
        var env = new Dictionary<string, string>(StringComparer.Ordinal)
        {
            ["DATABASE_URL"] = database.Url,
            ["OIDC_ISSUER"] = provider.Issuer,
            ["OIDC_DISCOVERY_URL"] = provider.Url + "/.well-known/openid-configuration",
            ["OIDC_AUDIENCE"] = provider.Audience,
            ["OIDC_CLIENT_ID"] = provider.ClientId,
            ["PORT"] = port.ToString(CultureInfo.InvariantCulture),
            ["PUBLIC_BASE_URL"] = "http://127.0.0.1:" + port.ToString(CultureInfo.InvariantCulture),
            ["WEB_APP_URL"] = "http://localhost:3000",
            ["CORS_ALLOWED_ORIGINS"] = "http://localhost:3000",
            ["LOG_LEVEL"] = "debug",
        };
        foreach (var (key, value) in settings ?? new Dictionary<string, string>())
        {
            env[key] = value;
        }

        var config = AppConfig.Load(name => env.GetValueOrDefault(name));
        var logs = new LogCapture();
        var app = Program.Build(config, clock ?? TimeProvider.System, b => b.Logging.AddProvider(logs));
        await app.StartAsync();
        return new TestApp(app, config, logs);
    }

    /// <summary>Signs in through the web flow: the session cookie and the CSRF token.</summary>
    public async Task<(string Session, string Csrf)> SignInAsync(FakeIdentityProvider provider)
    {
        ArgumentNullException.ThrowIfNull(provider);
        var start = await Client.GetAsync(new Uri("/auth/login", UriKind.Relative));
        Assert.Equal(HttpStatusCode.Found, start.StatusCode);
        var login = CookieOf(start, "__Host-login");
        using var idp = new HttpClient(new HttpClientHandler { AllowAutoRedirect = false });
        var authorize = await idp.GetAsync(start.Headers.Location);
        Assert.Equal(HttpStatusCode.Redirect, authorize.StatusCode);
        using var callback = new HttpRequestMessage(HttpMethod.Get, authorize.Headers.Location);
        callback.Headers.Add("Cookie", "__Host-login=" + login);
        var finished = await Client.SendAsync(callback);
        Assert.Equal(HttpStatusCode.Found, finished.StatusCode);
        var session = CookieOf(finished, "__Host-session");
        var info = await SendAsync(HttpMethod.Get, "/auth/session", session: session);
        var body = await info.Content.ReadFromJsonAsync<JsonElement>();
        return (session, body.GetProperty("csrfToken").GetString()!);
    }

    /// <summary>Sends a request with a bearer token, a session cookie, a CSRF token or a JSON body.</summary>
    public Task<HttpResponseMessage> SendAsync(HttpMethod method, string path, string? bearer = null, string? session = null, string? csrf = null, object? json = null, string? requestId = null)
    {
        var request = new HttpRequestMessage(method, new Uri(path, UriKind.Relative));
        if (bearer is not null)
        {
            request.Headers.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", bearer);
        }

        if (session is not null)
        {
            request.Headers.Add("Cookie", "__Host-session=" + session);
        }

        if (csrf is not null)
        {
            request.Headers.Add("X-CSRF-Token", csrf);
        }

        if (requestId is not null)
        {
            request.Headers.Add("X-Request-Id", requestId);
        }

        if (json is not null)
        {
            request.Content = JsonContent.Create(json);
        }

        return Client.SendAsync(request);
    }

    /// <summary>The value of a cookie set by an answer, or "".</summary>
    public static string CookieOf(HttpResponseMessage response, string name)
    {
        ArgumentNullException.ThrowIfNull(response);
        return response.Headers.TryGetValues("Set-Cookie", out var values)
            ? values.Where(v => v.StartsWith(name + "=", StringComparison.Ordinal)).Select(v => v[(name.Length + 1)..].Split(';')[0]).LastOrDefault() ?? string.Empty
            : string.Empty;
    }

    /// <inheritdoc/>
    public async ValueTask DisposeAsync()
    {
        Client.Dispose();
        await app.StopAsync();
        await app.DisposeAsync();
    }
}

/// <summary>Captures the log events of the back, formatted exactly as on the standard output.</summary>
public sealed class LogCapture : ILoggerProvider, ISupportExternalScope
{
    private readonly ConcurrentQueue<string> lines = new();
    private IExternalScopeProvider? scopes;

    /// <summary>Gets the JSON lines written so far.</summary>
    public IReadOnlyList<string> Lines => [.. lines];

    /// <summary>The events whose field <paramref name="name"/> is <paramref name="value"/>.</summary>
    public IReadOnlyList<JsonElement> Where(string name, string value) =>
        [.. Lines.Select(l => JsonDocument.Parse(l).RootElement).Where(e => e.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.String && v.GetString() == value)];

    /// <inheritdoc/>
    public ILogger CreateLogger(string categoryName) => new Capture(this, categoryName);

    /// <inheritdoc/>
    public void SetScopeProvider(IExternalScopeProvider scopeProvider) => scopes = scopeProvider;

    /// <inheritdoc/>
    public void Dispose()
    {
    }

    private sealed class Capture(LogCapture owner, string category) : ILogger
    {
        public IDisposable? BeginScope<TState>(TState state)
            where TState : notnull => owner.scopes?.Push(state);

        public bool IsEnabled(LogLevel logLevel) => !category.StartsWith("Microsoft", StringComparison.Ordinal) || logLevel >= LogLevel.Warning;

        public void Log<TState>(LogLevel logLevel, EventId eventId, TState state, Exception? exception, Func<TState, Exception?, string> formatter)
        {
            if (!IsEnabled(logLevel))
            {
                return;
            }

            var message = state is LogEvent e ? e.Message : formatter(state, exception);
            owner.lines.Enqueue(JsonLogFormatter.Format(DateTimeOffset.UtcNow, logLevel, message, state as IEnumerable<KeyValuePair<string, object?>>, exception, owner.scopes));
        }
    }
}
