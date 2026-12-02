using System.Net;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using Api.Modules.Notes.Applications.Ports;
using Api.Modules.Notes.Applications.UseCases;
using Api.Modules.Notes.Domains;
using Api.Modules.Notes.Infrastructures;
using Api.Modules.Users.Applications.Shared;
using Api.Modules.Users.Applications.UseCases;
using Api.Modules.Users.Infrastructures;
using Api.Platform.Paging;
using Api.SharedKernel;
using Api.Tests.TestSupport;
using Microsoft.Extensions.Logging;

namespace Api.Tests.Modules.Notes;

public sealed class NotesTests
{
    [Fact]
    public void DomainValidation()
    {
        Assert.True(Note.Draft("title", null).IsSuccess);
        Assert.Equal(string.Empty, Note.Draft("title", null).Value.Body);
        Assert.Equal(["title"], Note.Draft(null, "body").Error.Fields.Select(f => f.Field));
        Assert.Equal(["title"], Note.Draft(string.Empty, null).Error.Fields.Select(f => f.Field));
        Assert.Equal(["title", "body"], Note.Draft(new string('t', 201), new string('b', 10_001)).Error.Fields.Select(f => f.Field));
        Assert.True(Note.Draft(new string('t', 200), new string('b', 10_000)).IsSuccess);
        Assert.Equal([string.Empty], Note.Change(null, null).Error.Fields.Select(f => f.Field));
        Assert.True(Note.Change(null, string.Empty).IsSuccess);
        Assert.Equal(["title"], Note.Change(string.Empty, null).Error.Fields.Select(f => f.Field));
        Assert.Null(Note.ParseId("not-a-uuid"));
        Assert.Null(Note.ParseId("{00000000-0000-0000-0000-000000000000}"));
        Assert.NotNull(Note.ParseId(Guid.NewGuid().ToString("D")));
    }

    private sealed record Handlers(CreateNoteUseCaseHandler Create, GetNoteUseCaseHandler Get, ListNotesUseCaseHandler List, UpdateNoteUseCaseHandler Update, DeleteNoteUseCaseHandler Delete);

    private static Handlers Of(Api.Platform.Database.Database database)
    {
        var store = new PostgresNoteStore(database);
        IAccountDirectory accounts = new AccountDirectory(new RegisterUserUseCaseHandler(new PostgresUserStore(database)));
        return new(new(store, accounts), new(store, accounts), new(store, accounts), new(store, accounts), new(store, accounts));
    }

    [Fact]
    public async Task UseCasesCrossEveryLayerScopedToTheOwner()
    {
        await using var db = await TestDatabase.CreateAsync();
        var h = Of(db.Database);
        var note = (await h.Create.HandleAsync(new("idp", "alice", "first", "body"), CancellationToken.None)).Value.Note;
        var id = note.Id.ToString("D");
        Assert.Equal("first", (await h.Get.HandleAsync(new("idp", "alice", id), CancellationToken.None)).Value.Note.Title);
        Assert.Equal(ErrorKind.NotFound, (await h.Get.HandleAsync(new("idp", "bob", id), CancellationToken.None)).Error.Kind);
        Assert.Equal(ErrorKind.NotFound, (await h.Update.HandleAsync(new("idp", "bob", id, "stolen", null), CancellationToken.None)).Error.Kind);
        Assert.Equal(ErrorKind.NotFound, (await h.Delete.HandleAsync(new("idp", "bob", id), CancellationToken.None)).Error.Kind);
        Assert.Equal(ErrorKind.NotFound, (await h.Get.HandleAsync(new("idp", "alice", "nope"), CancellationToken.None)).Error.Kind);
        Assert.Equal(ErrorKind.NotFound, (await h.Update.HandleAsync(new("idp", "alice", "nope", "x", null), CancellationToken.None)).Error.Kind);
        Assert.Equal(ErrorKind.NotFound, (await h.Delete.HandleAsync(new("idp", "alice", "nope"), CancellationToken.None)).Error.Kind);
        Assert.Equal(ErrorKind.Invalid, (await h.Update.HandleAsync(new("idp", "alice", id, null, null), CancellationToken.None)).Error.Kind);
        Assert.Equal(ErrorKind.Invalid, (await h.Create.HandleAsync(new("idp", "alice", null, null), CancellationToken.None)).Error.Kind);
        Assert.Equal(ErrorKind.Invalid, (await h.Create.HandleAsync(new(string.Empty, "alice", "t", null), CancellationToken.None)).Error.Kind);
        Assert.Equal(ErrorKind.Invalid, (await h.Get.HandleAsync(new(string.Empty, "alice", id), CancellationToken.None)).Error.Kind);
        Assert.Equal(ErrorKind.Invalid, (await h.List.HandleAsync(new(string.Empty, "alice", new PageRequest(5, null)), CancellationToken.None)).Error.Kind);
        Assert.Equal(ErrorKind.Invalid, (await h.Update.HandleAsync(new(string.Empty, "alice", id, "t", null), CancellationToken.None)).Error.Kind);
        Assert.Equal(ErrorKind.Invalid, (await h.Delete.HandleAsync(new(string.Empty, "alice", id), CancellationToken.None)).Error.Kind);
        var changed = (await h.Update.HandleAsync(new("idp", "alice", id, null, "new body"), CancellationToken.None)).Value.Note;
        Assert.Equal(("first", "new body"), (changed.Title, changed.Body));
        Assert.True(changed.UpdatedAt >= changed.CreatedAt);
        Assert.True((await h.Delete.HandleAsync(new("idp", "alice", id), CancellationToken.None)).IsSuccess);
        Assert.Equal(ErrorKind.NotFound, (await h.Get.HandleAsync(new("idp", "alice", id), CancellationToken.None)).Error.Kind);
    }

    [Fact]
    public async Task ListIsPaginatedByCursorInOneQuery()
    {
        await using var db = await TestDatabase.CreateAsync();
        var h = Of(db.Database);
        for (var i = 0; i < 25; i++)
        {
            await h.Create.HandleAsync(new("idp", "alice", "note " + i, null), CancellationToken.None);
        }

        await h.Create.HandleAsync(new("idp", "bob", "other owner", null), CancellationToken.None);
        var seen = new List<NoteView>();
        PageRequest? next = new(10, null);
        while (next is not null)
        {
            var page = (await h.List.HandleAsync(new("idp", "alice", next), CancellationToken.None)).Value.Page;
            seen.AddRange((IEnumerable<NoteView>)page.Items);
            next = page.Next is null ? null : CursorPage.Parse(new Microsoft.AspNetCore.Http.QueryCollection(new Dictionary<string, Microsoft.Extensions.Primitives.StringValues> { ["cursor"] = page.Next, ["limit"] = "10" })).Value;
        }

        Assert.Equal(25, seen.Count);
        Assert.Equal(25, seen.Select(n => n.Id).Distinct().Count());
        Assert.Equal(seen.OrderByDescending(n => n.CreatedAt).ThenByDescending(n => n.Id).Select(n => n.Id), seen.Select(n => n.Id));
        Assert.DoesNotContain(seen, n => n.Title == "other owner");
    }

    /// <summary>PRF-2: the index of the only list order exists, on the owner, the creation time and the id.</summary>
    [Fact]
    public async Task ListHasItsIndex()
    {
        await using var db = await TestDatabase.CreateAsync();
        // Only the indexes of this schema's table: pg_indexes would read the definition of
        // every table named notes, even of the schemas other tests drop meanwhile.
        Assert.Equal(1, await db.ScalarAsync("SELECT count(*) FROM (SELECT pg_get_indexdef(indexrelid) AS d FROM pg_index WHERE indrelid = 'notes'::regclass OFFSET 0) x "
            + "WHERE d LIKE '%(owner_id, created_at DESC, id DESC)'"));
    }

    /// <summary>PRF-2: a list call runs a fixed number of queries, whatever the size of the page.</summary>
    [Fact]
    public async Task ListRunsNoQueryInALoop()
    {
        await using var db = await TestDatabase.CreateAsync();
        var counter = new QueryCounter();
        using var factory = LoggerFactory.Create(b => b.AddProvider(counter).SetMinimumLevel(LogLevel.Debug));
        await using var counted = new Api.Platform.Database.Database(db.Url, 10, factory);
        var h = Of(counted);
        for (var i = 0; i < 30; i++)
        {
            await h.Create.HandleAsync(new("idp", "alice", "note " + i, null), CancellationToken.None);
        }

        foreach (var limit in new[] { 1, 30 })
        {
            counter.Reset();
            var page = (await h.List.HandleAsync(new("idp", "alice", new PageRequest(limit, null)), CancellationToken.None)).Value.Page;
            Assert.Equal(limit, page.Items.Count);
            Assert.Equal(2, counter.Queries); // the account of the caller, then the page
        }
    }

    [Fact]
    public async Task InputValidation()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);
        var token = idp.Access("alice", "user");

        async Task<(HttpStatusCode Status, JsonElement Body)> Post(string body, string media = "application/json")
        {
            using var request = new HttpRequestMessage(HttpMethod.Post, "/v1/notes") { Content = new StringContent(body, Encoding.UTF8, media) };
            request.Headers.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", token);
            var r = await app.Client.SendAsync(request);
            return (r.StatusCode, r.Content.Headers.ContentLength > 0 ? await r.Content.ReadFromJsonAsync<JsonElement>() : default);
        }

        Assert.Equal(HttpStatusCode.UnsupportedMediaType, (await Post("{\"title\":\"x\"}", "text/plain")).Status);
        Assert.Equal(HttpStatusCode.BadRequest, (await Post("{\"title\":")).Status);
        var unknown = await Post("{\"title\":\"x\",\"owner\":\"someone-else\"}");
        Assert.Equal(HttpStatusCode.UnprocessableEntity, unknown.Status);
        Assert.Equal("owner", unknown.Body.GetProperty("errors")[0].GetProperty("field").GetString());
        Assert.Equal(HttpStatusCode.UnprocessableEntity, (await Post("{\"title\":42}")).Status);
        Assert.Equal(HttpStatusCode.UnprocessableEntity, (await Post("{\"title\":\"\"}")).Status);
        Assert.Equal(HttpStatusCode.UnprocessableEntity, (await Post("[]")).Status);
        Assert.Equal(0, await db.ScalarAsync("SELECT count(*) FROM notes"));
        var created = await Post("{\"title\":\"kept\"}");
        Assert.Equal(HttpStatusCode.Created, created.Status);
        var id = created.Body.GetProperty("id").GetString();
        using var patch = new HttpRequestMessage(HttpMethod.Patch, "/v1/notes/" + id) { Content = new StringContent("{\"title\":null}", Encoding.UTF8, "application/json") };
        patch.Headers.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", token);
        Assert.Equal(HttpStatusCode.UnprocessableEntity, (await app.Client.SendAsync(patch)).StatusCode);
    }

    [Fact]
    public async Task AnotherOwnersNoteIsNotFound()
    {
        await using var db = await TestDatabase.CreateAsync();
        await using var idp = await FakeIdentityProvider.StartAsync();
        await using var app = await TestApp.StartAsync(db, idp);
        var alice = idp.Access("alice", "user");
        var bob = idp.Access("bob", "user");
        var created = await app.SendAsync(HttpMethod.Post, "/v1/notes", bearer: alice, json: new { title = "secret", body = "of alice" });
        Assert.Equal(HttpStatusCode.Created, created.StatusCode);
        var note = await created.Content.ReadFromJsonAsync<JsonElement>();
        var id = note.GetProperty("id").GetString();
        Assert.Equal("/v1/notes/" + id, created.Headers.Location!.ToString());
        Assert.Equal(["id", "title", "body", "createdAt", "updatedAt"], note.EnumerateObject().Select(p => p.Name));

        Assert.Equal(HttpStatusCode.NotFound, (await app.SendAsync(HttpMethod.Get, "/v1/notes/" + id, bearer: bob)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await app.SendAsync(HttpMethod.Patch, "/v1/notes/" + id, bearer: bob, json: new { title = "x" })).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await app.SendAsync(HttpMethod.Delete, "/v1/notes/" + id, bearer: bob)).StatusCode);
        var bobs = await (await app.SendAsync(HttpMethod.Get, "/v1/notes", bearer: bob)).Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(0, bobs.GetProperty("items").GetArrayLength());
        Assert.Equal(JsonValueKind.Null, bobs.GetProperty("nextCursor").ValueKind);

        Assert.Equal(HttpStatusCode.OK, (await app.SendAsync(HttpMethod.Patch, "/v1/notes/" + id, bearer: alice, json: new { body = "changed" })).StatusCode);
        Assert.Equal("changed", (await (await app.SendAsync(HttpMethod.Get, "/v1/notes/" + id, bearer: alice)).Content.ReadFromJsonAsync<JsonElement>()).GetProperty("body").GetString());
        Assert.Equal(HttpStatusCode.BadRequest, (await app.SendAsync(HttpMethod.Get, "/v1/notes?cursor=broken", bearer: alice)).StatusCode);
        Assert.Equal(HttpStatusCode.UnprocessableEntity, (await app.SendAsync(HttpMethod.Get, "/v1/notes?limit=0", bearer: alice)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await app.SendAsync(HttpMethod.Get, "/v1/notes/not-a-uuid", bearer: alice)).StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, (await app.SendAsync(HttpMethod.Delete, "/v1/notes/" + id, bearer: alice)).StatusCode);

        // PRV-1: deleting the account deletes its notes.
        await app.SendAsync(HttpMethod.Post, "/v1/notes", bearer: alice, json: new { title = "goes with the account" });
        Assert.Equal(HttpStatusCode.NoContent, (await app.SendAsync(HttpMethod.Delete, "/v1/me", bearer: alice)).StatusCode);
        Assert.Equal(0, await db.ScalarAsync("SELECT count(*) FROM notes"));
    }

    /// <summary>Counts the queries Npgsql executes (one event per command).</summary>
    private sealed class QueryCounter : ILoggerProvider
    {
        private int queries;

        public int Queries => Volatile.Read(ref queries);

        public void Reset() => Volatile.Write(ref queries, 0);

        public ILogger CreateLogger(string categoryName) => new Counter(this, categoryName);

        public void Dispose()
        {
        }

        private sealed class Counter(QueryCounter owner, string category) : ILogger
        {
            public IDisposable? BeginScope<TState>(TState state)
                where TState : notnull => null;

            public bool IsEnabled(LogLevel logLevel) => category == "Npgsql.Command";

            public void Log<TState>(LogLevel logLevel, EventId eventId, TState state, Exception? exception, Func<TState, Exception?, string> formatter)
            {
                if (formatter(state, exception).StartsWith("Command execution completed", StringComparison.Ordinal))
                {
                    Interlocked.Increment(ref owner.queries);
                }
            }
        }
    }
}
