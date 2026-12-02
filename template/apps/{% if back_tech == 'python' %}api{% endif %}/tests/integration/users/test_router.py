"""The account of the signed-in user on PostgreSQL (AUT-4, PRV-1)."""

import asyncio

from tests.conftest import FakeProvider, bearer, new_subject, running, settings_for


async def test_me_is_registered_read_and_deleted(database_url: str, schema: str, provider: FakeProvider) -> None:
    subject = new_subject()
    token = provider.token(subject=subject, roles=["user", "admin"])
    async with running(settings_for(database_url), provider=provider, schema=schema) as api:
        first = await api.client.get("/v1/me", headers=bearer(token))
        again = await api.client.get("/v1/me", headers=bearer(token))
        other_issuer = await api.client.get(
            "/v1/me", headers=bearer(provider.token(subject=subject, issuer="https://x.test"))
        )
        deleted = await api.client.delete("/v1/me", headers=bearer(token))
        reborn = await api.client.get("/v1/me", headers=bearer(token))
        count = await api.state["pool"].fetchval("SELECT count(*) FROM users WHERE subject = $1", subject)
    assert first.status_code == 200
    body = first.json()
    assert set(body) == {"id", "issuer", "subject", "roles", "createdAt"}
    assert (
        body["subject"] == subject
        and body["roles"] == ["user", "admin"]
        and body["issuer"] == "https://idp.test/realms/app"
    )
    assert again.json()["id"] == body["id"]
    assert other_issuer.status_code == 401  # a token of another issuer is never a user of this one
    assert deleted.status_code == 204 and deleted.content == b""
    assert reborn.json()["id"] != body["id"]  # deletion was effective: a new account
    assert count == 1


async def test_concurrent_first_requests_share_one_account(
    database_url: str, schema: str, provider: FakeProvider
) -> None:
    token = provider.token(subject=new_subject())
    async with running(settings_for(database_url), provider=provider, schema=schema) as api:
        answers = await asyncio.gather(*(api.client.get("/v1/me", headers=bearer(token)) for _ in range(12)))
    assert {a.status_code for a in answers} == {200}
    assert len({a.json()["id"] for a in answers}) == 1
