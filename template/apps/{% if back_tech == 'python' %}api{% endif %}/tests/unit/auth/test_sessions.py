"""The web session, on a store in memory (AUT-6, PRF-5, stack-auth.md: rotation required)."""

import logging
from dataclasses import replace
from datetime import datetime, timedelta

import pytest
from starlette.requests import Request

from app.auth.identity import Identity
from app.auth.keys import KeySet
from app.auth.provider import Provider, ProviderTokens
from app.auth.sessions import SESSION_COOKIE, SessionSettings, WebSessions, digest
from app.auth.store import LoginRequest, Session, SessionChange
from app.auth.verifier import Verifier
from app.platform.errors import UnavailableError
from tests.conftest import AUDIENCE, CLIENT_ID, ISSUER, Clock, FakeProvider, Grant, LogCapture

COOKIE = "cookie-value"


class MemoryStore:
    """``SessionStore`` in memory."""

    def __init__(self) -> None:
        self.sessions: dict[bytes, Session] = {}
        self.logins: dict[bytes, LoginRequest] = {}

    async def save_login(self, state_hash: bytes, login: LoginRequest, expires: datetime) -> None:
        self.logins[state_hash] = login

    async def take_login(self, state_hash: bytes) -> LoginRequest | None:
        return self.logins.pop(state_hash, None)

    async def create_session(self, session: Session) -> None:
        self.sessions[session.id_hash] = session

    async def session(self, id_hash: bytes) -> Session | None:
        return self.sessions.get(id_hash)

    async def change_session(self, id_hash: bytes, change: SessionChange) -> Session | None:
        current = self.sessions.get(id_hash)
        if current is None:
            return None
        changed = await change(current)
        if changed is None:
            del self.sessions[id_hash]
        else:
            self.sessions[id_hash] = changed
        return changed

    async def touch_session(self, id_hash: bytes, at: datetime) -> None:
        self.sessions[id_hash] = replace(self.sessions[id_hash], last_seen=at)

    async def delete_session(self, id_hash: bytes) -> None:
        self.sessions.pop(id_hash, None)


def _sessions(fake: FakeProvider, clock: Clock, store: MemoryStore) -> WebSessions:
    client = fake.client()
    log = logging.getLogger("api")
    provider = Provider(ISSUER, None, client, log, clock.monotonic)
    verifier = Verifier(ISSUER, KeySet(provider.jwks_url, client, clock.monotonic))
    settings = SessionSettings(
        CLIENT_ID, AUDIENCE, "http://api.test", "http://web.test", timedelta(hours=10), timedelta(minutes=30)
    )
    return WebSessions(settings, provider, verifier, store, log=log, clock=clock)


def _open(fake: FakeProvider, clock: Clock, store: MemoryStore, *, expired: bool = True) -> Session:
    refresh = "refresh-0"
    fake.refresh_tokens[refresh] = Grant("user-1", ["user"], "nonce", "challenge", "http://api.test/auth/callback")
    session = Session(
        id_hash=digest(COOKIE),
        csrf_token="csrf",
        identity=Identity(ISSUER, "user-1", ("user",), via_session=True),
        refresh_token=refresh,
        access_expires=clock.now - timedelta(seconds=1) if expired else clock.now + timedelta(minutes=5),
        expires=clock.now + timedelta(hours=10),
        last_seen=clock.now,
    )
    store.sessions[session.id_hash] = session
    return session


def _request() -> Request:
    cookie = f"{SESSION_COOKIE}={COOKIE}".encode()
    return Request(
        {"type": "http", "method": "GET", "path": "/", "headers": [(b"cookie", cookie)], "query_string": b""}
    )


async def test_refresh_rotates_and_ends_with_the_refresh_token(provider: FakeProvider, logs: LogCapture) -> None:
    clock, store = Clock(), MemoryStore()
    sessions = _sessions(provider, clock, store)
    _open(provider, clock, store)
    refreshed = await sessions.from_request(_request())
    assert refreshed is not None and refreshed.refresh_token != "refresh-0"
    assert refreshed.access_expires > clock.now
    assert any(e.get("event") == "auth.token.refreshed" for e in logs.events())
    assert refreshed.refresh_token not in logs.text()
    # The provider refuses (400) the next refresh: the session ends with its refresh token.
    provider.refresh_tokens.clear()
    clock.advance(minutes=6)
    assert await sessions.from_request(_request()) is None
    assert store.sessions == {}


@pytest.mark.parametrize("given", ["same", "", "absent"])
async def test_a_refresh_without_rotation_ends_the_session(
    provider: FakeProvider, logs: LogCapture, given: str
) -> None:
    clock, store = Clock(), MemoryStore()
    sessions = _sessions(provider, clock, store)
    _open(provider, clock, store)
    if given == "same":
        provider.rotate_refresh = False
    else:
        provider.refresh_value = ""
    assert await sessions.from_request(_request()) is None
    assert store.sessions == {}
    assert any("not rotated" in e["msg"] for e in logs.events())
    assert not any(e.get("event") == "auth.token.refreshed" for e in logs.events())


@pytest.mark.parametrize("status", [429, 500, 502, 503])
async def test_a_throttled_provider_keeps_the_session(provider: FakeProvider, status: int) -> None:
    clock, store = Clock(), MemoryStore()
    sessions = _sessions(provider, clock, store)
    opened = _open(provider, clock, store)
    provider.token_status = status
    with pytest.raises(UnavailableError):
        await sessions.from_request(_request())
    assert store.sessions[opened.id_hash].refresh_token == "refresh-0"


@pytest.mark.parametrize("status", [400, 401])
async def test_a_refusal_ends_the_session(provider: FakeProvider, status: int) -> None:
    clock, store = Clock(), MemoryStore()
    sessions = _sessions(provider, clock, store)
    _open(provider, clock, store)
    provider.token_status = status
    assert await sessions.from_request(_request()) is None
    assert store.sessions == {}


async def test_session_ends_when_idle_or_too_old(provider: FakeProvider) -> None:
    clock, store = Clock(), MemoryStore()
    sessions = _sessions(provider, clock, store)
    _open(provider, clock, store, expired=False)
    clock.advance(minutes=29)
    assert await sessions.from_request(_request()) is not None  # activity keeps it
    clock.advance(minutes=31)
    assert await sessions.from_request(_request()) is None  # idle longer than SESSION_IDLE_TTL
    assert store.sessions == {}
    opened = _open(provider, clock, store, expired=False)
    store.sessions[opened.id_hash] = replace(opened, expires=clock.now - timedelta(seconds=1))
    assert await sessions.from_request(_request()) is None  # beyond SESSION_TTL


def test_access_expiry_never_exceeds_the_signed_expiry(provider: FakeProvider) -> None:
    clock = Clock()
    sessions = _sessions(provider, clock, MemoryStore())
    signed = clock.now + timedelta(seconds=100)
    longer = sessions.access_expiry(ProviderTokens("a", "", "r", 3600), signed)
    assert longer <= signed
    absent = sessions.access_expiry(ProviderTokens("a", "", "r", 0), signed)
    assert absent <= signed and absent >= clock.now + timedelta(seconds=90)
    shorter = sessions.access_expiry(ProviderTokens("a", "", "r", 30), signed)
    assert clock.now + timedelta(seconds=26) <= shorter < clock.now + timedelta(seconds=30)


async def test_sign_out_revokes_under_the_lock(provider: FakeProvider) -> None:
    clock, store = Clock(), MemoryStore()
    sessions = _sessions(provider, clock, store)
    opened = _open(provider, clock, store, expired=False)
    assert await sessions.end(opened.id_hash, "wrong") is False
    assert opened.id_hash in store.sessions
    assert await sessions.end(opened.id_hash, "csrf") is True
    assert store.sessions == {} and provider.revoked == ["refresh-0"]
    assert await sessions.end(opened.id_hash, "csrf") is None
