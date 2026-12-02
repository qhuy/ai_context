using System.Net;
using System.Text.Json;
using Api.Tests.TestSupport;
using Npgsql;

namespace Api.Tests.Application;

/// <summary>The real process of the back: start, inventory, logs, stop on SIGTERM (PRF-1, OBS-1, CTR-4).</summary>
public sealed class ApplicationTests
{
    internal static Dictionary<string, string> Env(string databaseUrl, string issuer = "http://127.0.0.1:1/issuer") => new(StringComparer.Ordinal)
    {
        ["DATABASE_URL"] = databaseUrl,
        ["OIDC_ISSUER"] = issuer,
        ["OIDC_AUDIENCE"] = "app-api",
        ["OIDC_CLIENT_ID"] = "app",
        ["WEB_APP_URL"] = "http://localhost:3000",
        ["METRICS_ENABLED"] = "false",
    };

    [Fact]
    public async Task StartStopAndRestart()
    {
        await using var db = await TestDatabase.CreateAsync();
        var routes = Path.GetTempFileName();
        try
        {
            var env = Env(db.Url);
            env["ROUTES_FILE"] = routes;
            await using var back = await BackProcess.StartAsync(BackProcess.Binary(), env);
            Assert.True(back.Ready < TimeSpan.FromSeconds(3), $"ready after {back.Ready} (PRF-1: less than three seconds)");
            using var client = new HttpClient();
            var health = await client.GetAsync(new Uri($"http://127.0.0.1:{back.Port}/healthz"));
            Assert.False(health.Headers.Contains("Server"));
            Assert.Contains("{\"method\":\"GET\",\"path\":\"/v1/me\"}", await File.ReadAllTextAsync(routes), StringComparison.Ordinal);
            var (code, took) = await back.StopAsync();
            Assert.Equal(0, code);
            Assert.True(took < TimeSpan.FromSeconds(10), $"stop took {took}");
            foreach (var line in back.Output.Split('\n', StringSplitOptions.RemoveEmptyEntries))
            {
                Assert.Equal(JsonValueKind.Object, JsonDocument.Parse(line).RootElement.ValueKind);
            }

            Assert.Contains("\"msg\":\"api stopped\"", back.Output, StringComparison.Ordinal);
            await using var again = await BackProcess.StartAsync(BackProcess.Binary(), env);
            Assert.Equal(0, (await again.StopAsync()).ExitCode);
        }
        finally
        {
            File.Delete(routes);
        }
    }

    [Fact]
    public async Task StopIsBoundedWhileARequestWaitsForALock()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        var env = Env(db.Url, idp.Issuer);
        env["OIDC_JWKS_URL"] = idp.Url + "/jwks";
        env["SHUTDOWN_GRACE"] = "1s";
        await using var back = await BackProcess.StartAsync(BackProcess.Binary(), env);
        using var client = new HttpClient { Timeout = TimeSpan.FromSeconds(30) };
        var token = idp.Access("locked", "user");
        using (var first = new HttpRequestMessage(HttpMethod.Get, new Uri($"http://127.0.0.1:{back.Port}/v1/me")))
        {
            first.Headers.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", token);
            Assert.Equal(HttpStatusCode.OK, (await client.SendAsync(first)).StatusCode);
        }

        await using var holder = await db.Database.DataSource.OpenConnectionAsync();
        await using var transaction = await holder.BeginTransactionAsync();
        await using (var lockRow = new NpgsqlCommand("SELECT id FROM users WHERE subject = 'locked' FOR UPDATE", holder, transaction))
        {
            await lockRow.ExecuteScalarAsync();
        }

        using var delete = new HttpRequestMessage(HttpMethod.Delete, new Uri($"http://127.0.0.1:{back.Port}/v1/me"));
        delete.Headers.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", token);
        var blocked = client.SendAsync(delete);
        await Eventually.True(async () => await db.ScalarAsync("SELECT count(*) FROM pg_stat_activity WHERE wait_event_type = 'Lock' AND query ILIKE '%DELETE FROM users%'") > 0);
        var (code, took) = await back.StopAsync();
        Assert.True(took < TimeSpan.FromSeconds(5), $"stop took {took} with a request blocked on a lock (SHUTDOWN_GRACE=1s)");
        Assert.NotEqual(-1, code);
        await Assert.ThrowsAnyAsync<Exception>(async () => (await blocked).EnsureSuccessStatusCode());
        await transaction.RollbackAsync();
    }

    /// <summary>A start that fails says it in JSON on the standard output, and nothing else anywhere.</summary>
    [Theory]
    [InlineData("migrate")]
    [InlineData("serve")]
    [InlineData("unknown")]
    public async Task AFailedStartIsOneJsonEvent(string command)
    {
        using var taken = new System.Net.Sockets.TcpListener(IPAddress.Loopback, 0);
        taken.Start();
        var info = new System.Diagnostics.ProcessStartInfo(BackProcess.Binary(), [command]) { RedirectStandardOutput = true, RedirectStandardError = true, UseShellExecute = false };
        foreach (var (key, value) in Env("postgres://app:s3cret@127.0.0.1:1/app?connect_timeout=1"))
        {
            info.Environment[key] = value;
        }

        info.Environment["PORT"] = ((IPEndPoint)taken.LocalEndpoint).Port.ToString(System.Globalization.CultureInfo.InvariantCulture);
        using var process = System.Diagnostics.Process.Start(info)!;
        var error = process.StandardError.ReadToEndAsync();
        var output = await process.StandardOutput.ReadToEndAsync();
        await process.WaitForExitAsync();
        Assert.Equal(1, process.ExitCode);
        Assert.Equal(string.Empty, await error);
        Assert.All(output.Split('\n', StringSplitOptions.RemoveEmptyEntries), l => Assert.Equal(JsonValueKind.Object, JsonDocument.Parse(l).RootElement.ValueKind));
        Assert.Contains("\"msg\":\"api stopped\"", output, StringComparison.Ordinal);
        Assert.DoesNotContain("s3cret", output, StringComparison.Ordinal);
    }

    [Fact]
    public async Task AConfigurationErrorStopsTheStartWithAJsonEvent()
    {
        var env = Env("mysql://nope");
        env.Remove("OIDC_AUDIENCE");
        var info = new System.Diagnostics.ProcessStartInfo(BackProcess.Binary()) { RedirectStandardOutput = true, UseShellExecute = false };
        foreach (var (key, value) in env)
        {
            info.Environment[key] = value;
        }

        using var process = System.Diagnostics.Process.Start(info)!;
        var output = await process.StandardOutput.ReadToEndAsync();
        await process.WaitForExitAsync();
        Assert.Equal(1, process.ExitCode);
        var e = JsonDocument.Parse(output.Trim()).RootElement;
        Assert.Contains("OIDC_AUDIENCE is required", e.GetProperty("error").GetString(), StringComparison.Ordinal);
        Assert.DoesNotContain("mysql://nope", output, StringComparison.Ordinal);
    }
}
