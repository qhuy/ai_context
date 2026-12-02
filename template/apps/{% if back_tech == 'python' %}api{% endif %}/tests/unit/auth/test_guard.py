"""The guard of protected routes: deny by default, roles from the token, security events (AUT-2, AUT-3, AUT-7)."""

import time

from tests.conftest import FakeProvider, LogCapture, bearer, running, settings_for


async def test_guard_refusals(provider: FakeProvider, logs: LogCapture) -> None:
    """Anonymous, bad scheme, invalid token: 401 with the Bearer challenge; missing role: 403; events without token."""
    async with running(settings_for(), provider=provider) as api:
        anonymous = await api.client.get("/v1/me")
        basic = await api.client.get("/v1/me", headers={"Authorization": "Basic dXNlcjpwdw=="})
        empty = await api.client.get("/v1/me", headers={"Authorization": "Bearer "})
        expired_token = provider.token(expires_in=-300)
        expired = await api.client.get("/v1/me", headers=bearer(expired_token))
        typed = provider.token(exp=str(int(time.time()) + 600))  # a signed token, its expiry mistyped
        mistyped = await api.client.get("/v1/me", headers=bearer(typed))
        no_role = await api.client.delete("/v1/me", headers=bearer(provider.token(roles=["guest"])))
    for answer in (anonymous, basic, empty, expired, mistyped):
        assert answer.status_code == 401
        assert answer.headers["www-authenticate"] == 'Bearer realm="api"'
        assert answer.json()["code"] == "unauthenticated"
    assert no_role.status_code == 403 and no_role.json()["code"] == "forbidden"
    denied = [e for e in logs.events() if e.get("event") == "auth.access.denied"]
    assert [(e["status"], e["code"]) for e in denied] == [(401, "unauthenticated")] * 5 + [(403, "forbidden")]
    assert all(e["request_id"] for e in denied)
    assert expired_token not in logs.text() and expired_token.split(".")[2] not in logs.text()


async def test_a_public_route_never_reads_the_session(logs: LogCapture) -> None:
    """A public route answers without reading the session: no database read, no refresh, outside any request."""
    async with running(settings_for()) as api:
        answer = await api.client.get("/healthz", headers={"Cookie": "__Host-session=a-cookie"})
    assert answer.status_code == 200
    assert not any(e.get("event") for e in logs.events())
