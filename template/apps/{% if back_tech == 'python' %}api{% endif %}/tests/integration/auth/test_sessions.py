"""The web session on PostgreSQL with a fake provider (AUT-6, AUT-7, PRF-5, ASVS V3)."""

import asyncio
import time

import httpx

from tests.conftest import Clock, FakeProvider, LogCapture, Running, new_subject, query_of, running, settings_for

PATH = "/realms/app/protocol/openid-connect/token"


def cookie_of(answer: httpx.Response, name: str) -> tuple[str, str]:
    """The value and the attributes of the cookie ``name`` set by ``answer``."""
    for header in answer.headers.get_list("set-cookie"):
        if header.startswith(name + "="):
            value, _, attributes = header.partition(";")
            return value.split("=", 1)[1].strip('"'), attributes
    msg = f"no cookie {name}"
    raise AssertionError(msg)


async def sign_in(api: Running, provider: FakeProvider, subject: str, auth_age: int | None = None) -> tuple[str, str]:
    """A whole sign-in: the session cookie and its CSRF token."""
    login = await api.client.get("/auth/login")
    assert login.status_code == 302, login.text
    params = query_of(login.headers["location"])
    state, _ = cookie_of(login, "__Host-login")
    assert state == params["state"]
    code = provider.grant(params["nonce"], params["code_challenge"], params["redirect_uri"], subject=subject)
    if auth_age is not None:
        provider.codes[code].auth_time = int(time.time()) - auth_age
    back = await api.client.get(
        "/auth/callback", params={"code": code, "state": state}, headers={"Cookie": f"__Host-login={state}"}
    )
    assert back.status_code == 302, back.text
    assert back.headers["location"] == "http://web.test/"
    session, _ = cookie_of(back, "__Host-session")
    info = await api.client.get("/auth/session", headers={"Cookie": f"__Host-session={session}"})
    return session, info.json()["csrfToken"]


async def test_web_session_lifecycle(database_url: str, schema: str, provider: FakeProvider, logs: LogCapture) -> None:
    subject = new_subject()
    async with running(settings_for(database_url), provider=provider, schema=schema) as api:
        login = await api.client.get("/auth/login")
        params = query_of(login.headers["location"])
        assert login.headers["location"].startswith("https://idp.test/realms/app/protocol/openid-connect/auth?")
        assert (
            params["code_challenge_method"] == "S256" and params["scope"] == "openid" and params["client_id"] == "app"
        )
        assert params["redirect_uri"] == "http://api.test/auth/callback" and params["max_age"] == "1800"
        assert len(params["state"]) >= 43 and len(params["nonce"]) >= 22  # 256 and 128 bits (V3.2.2)
        _, attributes = cookie_of(login, "__Host-login")
        assert all(a in attributes for a in ("HttpOnly", "Secure", "Path=/", "SameSite=lax"))
        session, csrf = await sign_in(api, provider, subject)
        again, _ = await sign_in(api, provider, subject)
        assert session != again  # a new session token at each sign-in
        assert len(session) >= 43 and len(again) >= 43  # 256 bits each (V3.2.2)
        cookie = {"Cookie": f"__Host-session={session}"}
        info = (await api.client.get("/auth/session", headers=cookie)).json()
        assert info["authenticated"] is True and info["user"]["subject"] == subject and len(csrf) >= 43
        refused = await api.client.delete("/v1/me", headers=cookie)
        assert refused.status_code == 403 and refused.json()["code"] == "csrf_failed"
        deleted = await api.client.delete("/v1/me", headers={**cookie, "X-CSRF-Token": csrf})
        assert deleted.status_code == 204
        assert (await api.client.post("/auth/logout", headers=cookie)).status_code == 403
        out = await api.client.post("/auth/logout", headers={**cookie, "X-CSRF-Token": csrf})
        assert out.status_code == 204 and cookie_of(out, "__Host-session")[0] == ""
        assert len(provider.revoked) == 1
        assert (await api.client.get("/auth/session", headers=cookie)).json() == {"authenticated": False}
        assert (await api.client.get("/v1/me", headers=cookie)).status_code == 401
        stored = await api.state["pool"].fetchval("SELECT count(*) FROM web_sessions")
    assert stored == 1  # the second session only
    events = [e.get("event") for e in logs.events() if e.get("event")]
    assert events.count("auth.login.succeeded") == 2 and "auth.session.revoked" in events
    for secret in (session, csrf, provider.revoked[0]):
        assert secret not in logs.text()


async def test_callback_refusals(database_url: str, schema: str, provider: FakeProvider, logs: LogCapture) -> None:
    async with running(settings_for(database_url), provider=provider, schema=schema) as api:
        login = await api.client.get("/auth/login")
        params = query_of(login.headers["location"])
        state = params["state"]
        bound = {"Cookie": f"__Host-login={state}"}

        async def callback(query: dict[str, str], headers: dict[str, str] | None = None) -> httpx.Response:
            return await api.client.get("/auth/callback", params=query, headers=bound if headers is None else headers)

        code = provider.grant(params["nonce"], params["code_challenge"], params["redirect_uri"])
        answers = [
            await callback({"code": code, "state": state, "extra": "x"}),
            await callback({"code": "x" * 2049, "state": state}),
            await callback({"code": code, "state": state, "iss": "https://evil.test"}),
            await callback({"code": code, "state": state}, headers={}),
            await callback({"code": code, "state": "unknown-state"}, headers={"Cookie": "__Host-login=unknown-state"}),
        ]
        assert [a.status_code for a in answers] == [400] * 5
        # A code the provider refuses, an ID token of another sign-in, a provider that fails.
        second = await api.client.get("/auth/login")
        p2 = query_of(second.headers["location"])
        refused = await callback(
            {"code": "not-a-code", "state": p2["state"]}, headers={"Cookie": f"__Host-login={p2['state']}"}
        )
        third = await api.client.get("/auth/login")
        p3 = query_of(third.headers["location"])
        wrong_nonce = provider.grant("another-nonce", p3["code_challenge"], p3["redirect_uri"])
        nonce = await callback(
            {"code": wrong_nonce, "state": p3["state"]}, headers={"Cookie": f"__Host-login={p3['state']}"}
        )
        fourth = await api.client.get("/auth/login")
        p4 = query_of(fourth.headers["location"])
        provider.token_status = 500
        down = await callback({"code": "c", "state": p4["state"]}, headers={"Cookie": f"__Host-login={p4['state']}"})
        sessions = await api.state["pool"].fetchval("SELECT count(*) FROM web_sessions")
    assert refused.status_code == 400 and nonce.status_code == 400
    assert down.status_code == 503 and down.json()["code"] == "unavailable"
    assert sessions == 0
    failed = [e for e in logs.events() if e.get("event") == "auth.login.failed"]
    # The unknown parameter is refused by the route itself (declared query), before the sign-in code.
    assert len(failed) >= 6 and all(e["request_id"] for e in failed)


async def test_session_ends_when_idle_or_too_old(database_url: str, schema: str, provider: FakeProvider) -> None:
    clock = Clock()
    async with running(settings_for(database_url), provider=provider, schema=schema, clock=clock) as api:
        session, _ = await sign_in(api, provider, new_subject())
        cookie = {"Cookie": f"__Host-session={session}"}
        clock.advance(minutes=29)
        assert (await api.client.get("/auth/session", headers=cookie)).json()["authenticated"] is True
        clock.advance(minutes=31)
        assert (await api.client.get("/auth/session", headers=cookie)).json() == {"authenticated": False}
        assert await api.state["pool"].fetchval("SELECT count(*) FROM web_sessions") == 0


async def test_sign_in_asks_for_a_recent_authentication(database_url: str, schema: str, provider: FakeProvider) -> None:
    async with running(settings_for(database_url, SESSION_IDLE_TTL="1m"), provider=provider, schema=schema) as api:
        login = await api.client.get("/auth/login")
        params = query_of(login.headers["location"])
        assert params["max_age"] == "60"
        code = provider.grant(params["nonce"], params["code_challenge"], params["redirect_uri"])
        provider.codes[code].auth_time = int(time.time()) - 120  # older than max_age
        old = await api.client.get(
            "/auth/callback",
            params={"code": code, "state": params["state"]},
            headers={"Cookie": f"__Host-login={params['state']}"},
        )
        assert old.status_code == 400
        await sign_in(api, provider, new_subject(), auth_age=10)  # recent enough


async def expire_access(api: Running) -> None:
    """The access token of every session expired (tokens are checked against the real clock: it is not moved)."""
    await api.state["pool"].execute("UPDATE web_sessions SET access_expires_at = now() - interval '1 second'")


async def test_concurrent_requests_refresh_once(
    database_url: str, schema: str, provider: FakeProvider, logs: LogCapture
) -> None:
    async with running(settings_for(database_url), provider=provider, schema=schema) as api:
        session, _ = await sign_in(api, provider, new_subject())
        before = provider.calls.count(f"POST {PATH}")
        await expire_access(api)
        cookie = {"Cookie": f"__Host-session={session}"}
        answers = await asyncio.gather(*(api.client.get("/v1/me", headers=cookie) for _ in range(8)))
    assert {a.status_code for a in answers} == {200}
    assert provider.calls.count(f"POST {PATH}") == before + 1
    refreshed = [e for e in logs.events() if e.get("event") == "auth.token.refreshed"]
    assert len(refreshed) == 1 and refreshed[0]["request_id"]


async def test_sign_out_during_a_refresh_revokes_the_new_refresh_token(
    database_url: str, schema: str, provider: FakeProvider
) -> None:
    """V11.1.6: a sign-out that arrives during a refresh waits for it, then revokes the token it brought."""
    async with running(settings_for(database_url), provider=provider, schema=schema) as api:
        session, csrf = await sign_in(api, provider, new_subject())
        await expire_access(api)
        old = await api.state["pool"].fetchval("SELECT refresh_token FROM web_sessions")
        provider.hold = asyncio.Event()
        reached = asyncio.Event()
        provider.on_token = reached.set
        cookie = {"Cookie": f"__Host-session={session}"}
        refreshing = asyncio.create_task(api.client.get("/v1/me", headers=cookie))
        await asyncio.wait_for(reached.wait(), 5)
        provider.on_token = None
        leaving = asyncio.create_task(api.client.post("/auth/logout", headers={**cookie, "X-CSRF-Token": csrf}))
        await asyncio.sleep(0.3)
        waited = not leaving.done()  # the sign-out waits for the lock of the session row
        provider.hold.set()
        read, out = await asyncio.wait_for(asyncio.gather(refreshing, leaving), 10)
        provider.hold = None
        left = await api.state["pool"].fetchval("SELECT count(*) FROM web_sessions")
        after = await api.client.get("/v1/me", headers=cookie)
    assert waited and read.status_code == 200 and out.status_code == 204
    assert left == 0 and after.status_code == 401
    assert len(provider.revoked) == 1 and provider.revoked[0] != old and provider.revoked[0] in provider.refresh_tokens


async def test_session_survives_a_restart(database_url: str, schema: str, provider: FakeProvider) -> None:
    """PRF-5: nothing indispensable in memory; a new instance serves the same session."""
    async with running(settings_for(database_url), provider=provider, schema=schema) as first:
        session, csrf = await sign_in(first, provider, new_subject())
    async with running(settings_for(database_url), provider=provider, schema=schema) as second:
        cookie = {"Cookie": f"__Host-session={session}", "X-CSRF-Token": csrf}
        assert (await second.client.get("/v1/me", headers=cookie)).status_code == 200
        assert (await second.client.delete("/v1/me", headers=cookie)).status_code == 204


async def test_a_client_that_leaves_never_breaks_the_rotation(
    database_url: str, schema: str, provider: FakeProvider
) -> None:
    async with running(settings_for(database_url), provider=provider, schema=schema) as api:
        session, _ = await sign_in(api, provider, new_subject())
        await expire_access(api)
        provider.hold = asyncio.Event()
        reached = asyncio.Event()
        provider.on_token = reached.set
        cookie = {"Cookie": f"__Host-session={session}"}
        leaving = asyncio.create_task(api.client.get("/v1/me", headers=cookie))
        await asyncio.wait_for(reached.wait(), 5)
        leaving.cancel()  # the browser goes away while the provider replaces the refresh token
        provider.hold.set()
        await api.state["sessions"].drain(5)
        provider.hold, provider.on_token = None, None
        stored = await api.state["pool"].fetchval("SELECT refresh_token FROM web_sessions")
        assert stored in provider.refresh_tokens  # the new one was kept
        assert (await api.client.get("/v1/me", headers=cookie)).status_code == 200


async def test_concurrent_session_reads_never_starve_the_pool(
    database_url: str, schema: str, provider: FakeProvider
) -> None:
    """A request never holds a connection while it waits for another of the same pool (pool of two, six callers)."""
    async with running(
        settings_for(database_url), provider=provider, schema=schema, wiring_extra={"db_max_size": 2}
    ) as api:
        session, _ = await sign_in(api, provider, new_subject())
        calls = [
            api.client.get("/auth/session", headers={"Cookie": "__Host-session=unknown-" + str(i)}) for i in range(4)
        ]
        calls += [api.client.get("/auth/session", headers={"Cookie": f"__Host-session={session}"}) for _ in range(2)]
        answers = await asyncio.wait_for(asyncio.gather(*calls), timeout=20)
        alone = await asyncio.wait_for(api.client.get("/readyz"), timeout=5)
    assert [a.status_code for a in answers] == [200] * 6
    assert [a.json()["authenticated"] for a in answers] == [False] * 4 + [True] * 2
    assert alone.status_code == 200
