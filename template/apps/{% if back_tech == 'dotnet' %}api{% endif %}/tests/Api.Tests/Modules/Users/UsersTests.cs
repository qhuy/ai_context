using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Api.Modules.Users.Applications.Shared;
using Api.Modules.Users.Applications.UseCases;
using Api.Modules.Users.Domains;
using Api.Modules.Users.Infrastructures;
using Api.SharedKernel;
using Api.Tests.TestSupport;

namespace Api.Tests.Modules.Users;

public sealed class UsersTests
{
    [Theory]
    [InlineData("", "alice")]
    [InlineData("https://idp", "")]
    [InlineData(null, "alice")]
    public async Task UseCasesNeedAnIdentity(string? issuer, string? subject)
    {
        Assert.False(AccountKey.Create(issuer, subject).IsSuccess);
        var store = new PostgresUserStore(null!);
        var register = await new RegisterUserUseCaseHandler(store).HandleAsync(new RegisterUserUseCaseCommand(issuer!, subject!), CancellationToken.None);
        Assert.Equal(ErrorKind.Invalid, register.Error.Kind);
        var delete = await new DeleteUserUseCaseHandler(store).HandleAsync(new DeleteUserUseCaseCommand(issuer!, subject!), CancellationToken.None);
        Assert.Equal(ErrorKind.Invalid, delete.Error.Kind);
        var owner = await new AccountDirectory(new RegisterUserUseCaseHandler(store)).OwnerIdAsync(issuer!, subject!, CancellationToken.None);
        Assert.False(owner.IsSuccess);
    }

    [Fact]
    public async Task RegisterAndDeleteOnPostgres()
    {
        await using var db = await TestDatabase.CreateAsync();
        var register = new RegisterUserUseCaseHandler(new PostgresUserStore(db.Database));
        var delete = new DeleteUserUseCaseHandler(new PostgresUserStore(db.Database));
        var a = (await register.HandleAsync(new("https://idp-a", "alice"), CancellationToken.None)).Value.User;
        var again = (await register.HandleAsync(new("https://idp-a", "alice"), CancellationToken.None)).Value.User;
        Assert.Equal(a.Id, again.Id);
        Assert.Equal(a.CreatedAt, again.CreatedAt);
        var b = (await register.HandleAsync(new("https://idp-b", "alice"), CancellationToken.None)).Value.User;
        Assert.NotEqual(a.Id, b.Id); // the key is issuer + subject
        Assert.Equal(a.Id, (await new AccountDirectory(register).OwnerIdAsync("https://idp-a", "alice", CancellationToken.None)).Value);
        Assert.True((await delete.HandleAsync(new("https://idp-a", "alice"), CancellationToken.None)).IsSuccess);
        Assert.NotEqual(a.Id, (await register.HandleAsync(new("https://idp-a", "alice"), CancellationToken.None)).Value.User.Id);
        Assert.True((await delete.HandleAsync(new("https://idp-a", "nobody"), CancellationToken.None)).IsSuccess);
    }

    [Fact]
    public async Task ConcurrentFirstRequestsShareOneAccount()
    {
        await using var db = await TestDatabase.CreateAsync();
        var register = new RegisterUserUseCaseHandler(new PostgresUserStore(db.Database));
        var ids = await Task.WhenAll(Enumerable.Range(0, 10).Select(async _ => (await register.HandleAsync(new("https://idp", "racer"), CancellationToken.None)).Value.User.Id));
        Assert.Single(ids.Distinct());
    }

    [Fact]
    public async Task MeIsRegisteredReadAndDeleted()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);
        var token = idp.Access("alice", "user");
        var me = await (await app.SendAsync(HttpMethod.Get, "/v1/me", bearer: token)).Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(["id", "issuer", "subject", "roles", "createdAt"], me.EnumerateObject().Select(p => p.Name));
        Assert.Equal("alice", me.GetProperty("subject").GetString());
        Assert.Equal(idp.Issuer, me.GetProperty("issuer").GetString());
        Assert.Equal("user", me.GetProperty("roles")[0].GetString());
        Assert.EndsWith("Z", me.GetProperty("createdAt").GetString(), StringComparison.Ordinal);
        Assert.Equal(HttpStatusCode.NoContent, (await app.SendAsync(HttpMethod.Delete, "/v1/me", bearer: token)).StatusCode);
        Assert.Equal(0, await db.ScalarAsync("SELECT count(*) FROM users"));
        var fresh = await (await app.SendAsync(HttpMethod.Get, "/v1/me", bearer: token)).Content.ReadFromJsonAsync<JsonElement>();
        Assert.NotEqual(me.GetProperty("id").GetString(), fresh.GetProperty("id").GetString());
    }

    [Fact]
    public async Task UnavailableDatabase()
    {
        await using var down = new Api.Platform.Database.Database("postgres://app:x@127.0.0.1:1/app?connect_timeout=1");
        var e = await Assert.ThrowsAnyAsync<Exception>(() => new RegisterUserUseCaseHandler(new PostgresUserStore(down)).HandleAsync(new("https://idp", "alice"), CancellationToken.None));
        Assert.True(Api.Platform.Database.Database.IsUnavailable(e));
    }
}
