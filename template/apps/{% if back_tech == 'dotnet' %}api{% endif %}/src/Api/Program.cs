using Api.Auth;
// example:begin (usings)
using Api.Modules.Notes.Applications.Ports;
using Api.Modules.Notes.Applications.Presentation;
using Api.Modules.Notes.Infrastructures;
// example:end (usings)
using Api.Modules.Users.Applications.Ports;
using Api.Modules.Users.Applications.Presentation;
using Api.Modules.Users.Applications.Shared;
using Api.Modules.Users.Infrastructures;
using Api.Platform.Configuration;
using Api.Platform.Database;
using Api.Platform.Logging;
using Api.Platform.Web;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Authorization;

namespace Api;

/// <summary>
/// The single entry point of the back (ARC-3): it reads the configuration,
/// registers every dependency (the composition root of rule tech-dotnet.md),
/// then serves the API (`Api`, `Api serve`) or applies the migrations
/// (`Api migrate`). No business logic lives here.
/// </summary>
public static class Program
{
    /// <summary>Runs the back; the exit code is 0 on a clean stop.</summary>
    public static async Task<int> Main(string[] args)
    {
        ArgumentNullException.ThrowIfNull(args);
        var command = args.Length > 0 ? args[0] : "serve";
        try
        {
            switch (command)
            {
                case "serve":
                    await using (var app = Build(AppConfig.Load(Environment.GetEnvironmentVariable), TimeProvider.System))
                    {
                        await ServeAsync(app).ConfigureAwait(false);
                    }

                    return 0;
                case "migrate":
                    var config = AppConfig.LoadMigration(Environment.GetEnvironmentVariable);
                    await MigrateAsync(config, Log.Standalone(Console.Out, config.LogLevel), CancellationToken.None).ConfigureAwait(false);
                    return 0;
                default:
                    throw new ConfigurationException($"unknown command \"{command}\" (serve, migrate)");
            }
        }
        catch (ConfigurationException e)
        {
            // Still one JSON event per line, on the standard output like every log.
            Log.Event(Log.Standalone(Console.Out, "info"), LogLevel.Error, "api stopped", ("error", "configuration: " + e.Message));
            return 1;
        }
        catch (Exception e)
        {
            // The type and the code only: the message of a driver may name hosts and values.
            var code = e is Npgsql.PostgresException postgres ? " " + postgres.SqlState : string.Empty;
            Log.Event(Log.Standalone(Console.Out, "info"), LogLevel.Error, "api stopped", ("error", (e.InnerException is { } cause ? e.GetType().Name + ": " + cause.GetType().Name : e.GetType().Name) + code));
            return 1;
        }
    }

    /// <summary>Applies the migrations not applied yet (DAT-1), a step separate from the start of the API.</summary>
    public static async Task<IReadOnlyList<string>> MigrateAsync(AppConfig config, ILogger logger, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(config);
        await using var database = new Database(config.DatabaseUrl, 2);
        var versions = await new Migrator(database.DataSource).ApplyAsync(cancellationToken).ConfigureAwait(false);
        Log.Event(logger, LogLevel.Information, "migrations applied", ("count", versions.Count), ("versions", versions));
        return versions;
    }

    /// <summary>Serves the API until SIGTERM, then stops within SHUTDOWN_GRACE.</summary>
    public static async Task ServeAsync(WebApplication app)
    {
        ArgumentNullException.ThrowIfNull(app);
        var config = app.Services.GetRequiredService<AppConfig>();
        if (config.RoutesFile.Length > 0)
        {
            app.Services.GetRequiredService<RouteTable>().WriteInventory(config.RoutesFile);
        }

        // Category "Api": the framework categories (Microsoft.*) stay at warning.
        var logger = app.Services.GetRequiredService<ILoggerFactory>().CreateLogger("Api");
        await app.StartAsync().ConfigureAwait(false);
        Log.Event(logger, LogLevel.Information, "api listening", ("port", config.Port), ("metrics", config.MetricsEnabled));
        await app.WaitForShutdownAsync().ConfigureAwait(false);
        Log.Event(logger, LogLevel.Information, "api stopped");
    }

    /// <summary>
    /// Wires every dependency of the API by constructor: the only composition
    /// point of the back. A new port or adapter is registered here.
    /// </summary>
    /// <param name="config">The validated configuration.</param>
    /// <param name="clock">The clock (TimeProvider.System; a test clock in tests).</param>
    /// <param name="configure">Changes made by tests before the build (log capture); null in production.</param>
    /// <returns>The application, ready to start.</returns>
    public static WebApplication Build(AppConfig config, TimeProvider clock, Action<WebApplicationBuilder>? configure = null)
    {
        ArgumentNullException.ThrowIfNull(config);
        var builder = HttpServer.CreateBuilder(config);
        var services = builder.Services;
        services.AddSingleton(clock);
        services.AddSingleton(_ => new Database(config.DatabaseUrl));
        services.AddHttpClient(IdentityProvider.HttpClientName, c =>
            {
                c.Timeout = WebSessions.ProviderTimeout;
                c.MaxResponseContentBufferSize = 1 << 20;
            })
            // No redirection: a code or a refresh token only goes where discovery says.
            .ConfigurePrimaryHttpMessageHandler(() => new SocketsHttpHandler { AllowAutoRedirect = false, UseCookies = false, PooledConnectionLifetime = TimeSpan.FromMinutes(5) });

        // Identity provider, keys, tokens and web session (stack-auth.md).
        services.AddSingleton(sp => new IdentityProvider(config.OidcIssuer, config.OidcDiscoveryUrl, sp.GetRequiredService<IHttpClientFactory>(), clock));
        services.AddSingleton(sp =>
        {
            var provider = sp.GetRequiredService<IdentityProvider>();
            Func<CancellationToken, Task<string>> jwks = config.OidcJwksUrl.Length > 0 ? _ => Task.FromResult(config.OidcJwksUrl) : provider.JwksUrlAsync;
            return new KeySet(jwks, sp.GetRequiredService<IHttpClientFactory>(), clock, sp.GetRequiredService<ILogger<KeySet>>());
        });
        services.AddSingleton(sp => new TokenVerifier(config.OidcIssuer, sp.GetRequiredService<KeySet>(), clock));
        services.AddSingleton(new SessionSettings(config.OidcClientId, config.OidcAudience, config.PublicBaseUrl, config.WebAppUrl, config.SessionTtl, config.SessionIdleTtl));
        services.AddSingleton<ISessionStore, PostgresSessionStore>();
        services.AddSingleton<WebSessions>();

        // Rate limits per client and per minute: the sign-in endpoints (AUT-7)
        // and the other public routes; 150 sign-ins a minute leave room for a
        // whole conformance pass and stop an automated client.
        var limits = new AuthLimits(
            new RateLimiter(150, TimeSpan.FromMinutes(1), config.ClientIpHeader, clock),
            new RateLimiter(150, TimeSpan.FromMinutes(1), config.ClientIpHeader, clock),
            new RateLimiter(300, TimeSpan.FromMinutes(1), config.ClientIpHeader, clock));

        // Routes: every module declares its own, each with its access rule.
        var routes = new RouteTable();
        Health.Map(routes, limits.Public);
        AuthEndpoints.Map(routes, limits);
        UsersEndpoints.Map(routes);
        // example:begin (routes)
        NotesEndpoints.Map(routes);
        // example:end (routes)
        services.AddSingleton(routes);

        // Users module.
        services.AddScoped<IUserStore, PostgresUserStore>();
        services.AddScoped<IAccountDirectory, AccountDirectory>();
        services.AddScoped<IAccountProfiles, UserProfiles>();
        UsersEndpoints.AddUseCases(services);
        // example:begin (services)
        services.AddScoped<INoteStore, PostgresNoteStore>();
        NotesEndpoints.AddUseCases(services);
        // example:end (services)

        // Authentication: a bearer token (JwtBearer) wins over the session cookie.
        // No default scheme: the middleware that ASP.NET Core adds by itself
        // then authenticates nothing, and only the access rule of a protected
        // route authenticates, inside the chain (request id, logs).
        services.AddAuthentication()
            .AddPolicyScheme(BearerAuthentication.ApiScheme, null, BearerAuthentication.ConfigureSelector)
            .AddJwtBearer()
            .AddScheme<AuthenticationSchemeOptions, SessionAuthenticationHandler>(SessionAuthenticationHandler.SchemeName, null);
        services.AddOptions<JwtBearerOptions>(JwtBearerDefaults.AuthenticationScheme)
            .Configure<TokenVerifier>((options, verifier) => BearerAuthentication.Configure(options, verifier, config.OidcAudience));

        // Authorization: one policy per role of the routes; no fallback, every
        // route declares its rule (checked at start-up).
        services.AddAuthorization(options =>
        {
            foreach (var role in routes.Roles)
            {
                options.AddPolicy(Access.PolicyOf(role), p => p.AddAuthenticationSchemes(BearerAuthentication.ApiScheme).AddRequirements(new AccessRequirement(role)));
            }
        });
        services.AddSingleton<IAuthorizationHandler, AccessAuthorizationHandler>();
        services.AddSingleton<Microsoft.AspNetCore.Authorization.IAuthorizationMiddlewareResultHandler, AccessResultHandler>();

        configure?.Invoke(builder);
        var app = builder.Build();
        app.UseMetricsListener(config);
        app.UseApiChain();
        app.UseRouting();
        app.UseAuthorization();
        routes.MapAll(app);
        RouteTable.CheckEveryEndpointHasARule(((IEndpointRouteBuilder)app).DataSources.SelectMany(d => d.Endpoints));
        return app;
    }
}
