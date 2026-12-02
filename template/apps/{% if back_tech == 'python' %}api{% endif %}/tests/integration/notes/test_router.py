"""The example module through every layer, on PostgreSQL (ARC-4, AUT-3, SEC-1, PRF-2, PRV-1)."""

import uuid

import asyncpg

from tests.conftest import FakeProvider, bearer, new_subject, running, settings_for


async def test_notes_cross_every_layer(database_url: str, schema: str, provider: FakeProvider) -> None:
    caller = bearer(provider.token(subject=new_subject()))
    async with running(settings_for(database_url), provider=provider, schema=schema) as api:
        created = await api.client.post("/v1/notes", json={"title": "première", "body": "texte"}, headers=caller)
        assert created.status_code == 201
        note = created.json()
        assert created.headers["location"] == f"/v1/notes/{note['id']}"
        assert set(note) == {"id", "title", "body", "createdAt", "updatedAt"}
        for i in range(4):
            await api.client.post("/v1/notes", json={"title": f"n{i}"}, headers=caller)
        page = (await api.client.get("/v1/notes", params={"limit": 2}, headers=caller)).json()
        assert [n["title"] for n in page["items"]] == ["n3", "n2"] and page["nextCursor"]
        rest = (
            await api.client.get("/v1/notes", params={"limit": 10, "cursor": page["nextCursor"]}, headers=caller)
        ).json()
        assert [n["title"] for n in rest["items"]] == ["n1", "n0", "première"] and rest["nextCursor"] is None
        read = await api.client.get(f"/v1/notes/{note['id']}", headers=caller)
        assert read.json() == note
        changed = await api.client.patch(f"/v1/notes/{note['id']}", json={"body": ""}, headers=caller)
        assert changed.status_code == 200 and changed.json()["body"] == "" and changed.json()["title"] == "première"
        assert (await api.client.delete(f"/v1/notes/{note['id']}", headers=caller)).status_code == 204
        assert (await api.client.get(f"/v1/notes/{note['id']}", headers=caller)).status_code == 404
        assert (await api.client.delete(f"/v1/notes/{note['id']}", headers=caller)).status_code == 404


async def test_input_validation(database_url: str, schema: str, provider: FakeProvider) -> None:
    caller = bearer(provider.token(subject=new_subject()))
    async with running(settings_for(database_url), provider=provider, schema=schema) as api:
        post = api.client.post
        cases = {
            "unknown field": (await post("/v1/notes", json={"title": "t", "owner": "x"}, headers=caller), 422),
            "wrong type": (await post("/v1/notes", json={"title": 3}, headers=caller), 422),
            "too long": (await post("/v1/notes", json={"title": "x" * 201}, headers=caller), 422),
            "empty title": (await post("/v1/notes", json={"title": ""}, headers=caller), 422),
            "nul": (await post("/v1/notes", json={"title": "a\u0000b"}, headers=caller), 422),
            "no media type": (await post("/v1/notes", content=b'{"title":"t"}', headers=caller), 415),
            "malformed": (
                await post("/v1/notes", content=b"{", headers={**caller, "Content-Type": "application/json"}),
                400,
            ),
            "nested too deep": (
                await post(
                    "/v1/notes",
                    content=b'{"title":' + b"[" * 970 + b"]" * 970 + b"}",
                    headers={**caller, "Content-Type": "application/json"},
                ),
                400,
            ),
            "empty change": (
                await api.client.patch("/v1/notes/00000000-0000-0000-0000-000000000000", json={}, headers=caller),
                422,
            ),
            "null change": (
                await api.client.patch(
                    "/v1/notes/00000000-0000-0000-0000-000000000000", json={"title": None}, headers=caller
                ),
                422,
            ),
            "bad limit": (await api.client.get("/v1/notes", params={"limit": 0}, headers=caller), 422),
            "bad cursor": (await api.client.get("/v1/notes", params={"cursor": "zz"}, headers=caller), 400),
            "not an id": (await api.client.get("/v1/notes/42", headers=caller), 404),
        }
        stored = await api.state["pool"].fetchval("SELECT count(*) FROM notes")
    for case, (answer, status) in cases.items():
        assert answer.status_code == status, case
        assert answer.headers["content-type"] == "application/problem+json", case
    assert cases["unknown field"][0].json()["errors"] == [{"field": "owner", "message": "unknown field"}]
    assert cases["bad cursor"][0].json()["code"] == "invalid_cursor"
    assert stored == 0  # a refused input writes nothing


async def test_another_owners_note_is_not_found(database_url: str, schema: str, provider: FakeProvider) -> None:
    alice, bob = bearer(provider.token(subject=new_subject())), bearer(provider.token(subject=new_subject()))
    async with running(settings_for(database_url), provider=provider, schema=schema) as api:
        note = (await api.client.post("/v1/notes", json={"title": "à alice"}, headers=alice)).json()
        for answer in (
            await api.client.get(f"/v1/notes/{note['id']}", headers=bob),
            await api.client.patch(f"/v1/notes/{note['id']}", json={"title": "pris"}, headers=bob),
            await api.client.delete(f"/v1/notes/{note['id']}", headers=bob),
        ):
            assert answer.status_code == 404 and "à alice" not in answer.text
        assert (await api.client.get("/v1/notes", headers=bob)).json()["items"] == []
        # PRV-1: deleting the account deletes its notes.
        assert (await api.client.delete("/v1/me", headers=alice)).status_code == 204
        assert await api.state["pool"].fetchval("SELECT count(*) FROM notes WHERE id = $1", uuid.UUID(note["id"])) == 0


async def test_list_runs_no_query_in_a_loop(database_url: str, schema: str, provider: FakeProvider) -> None:
    """PRF-2: a list costs the same number of queries for 1 or 50 notes."""
    statements: list[str] = []

    async def count(connection: asyncpg.Connection[asyncpg.Record]) -> None:
        connection.add_query_logger(lambda record: statements.append(record.query))

    caller = bearer(provider.token(subject=new_subject()))
    settings = settings_for(database_url)
    async with running(settings, provider=provider, schema=schema, wiring_extra={"db_init": count}) as api:
        await api.client.post("/v1/notes", json={"title": "one"}, headers=caller)
        statements.clear()
        await api.client.get("/v1/notes", params={"limit": 50}, headers=caller)
        with_one = len(statements)
        for i in range(49):
            await api.client.post("/v1/notes", json={"title": f"n{i}"}, headers=caller)
        statements.clear()
        listed = (await api.client.get("/v1/notes", params={"limit": 50}, headers=caller)).json()
        with_fifty = len(statements)
    assert len(listed["items"]) == 50
    assert with_one == with_fifty
    assert sum("FROM notes" in s for s in statements) == 1
