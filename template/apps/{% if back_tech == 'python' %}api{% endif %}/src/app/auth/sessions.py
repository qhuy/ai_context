"""The web session of the back (stack-auth.md, AUT-6, PRF-5).

The browser only holds an HttpOnly cookie; tokens stay on the server. The
session lives in the database and never longer than its refresh token: the
provider must give a new one at each use (rotation); a refusal (400 or 401)
ends the session, while a provider that cannot answer (429, 5xx, timeout) keeps
it and the request gets 503. The work on a session (refresh, sign-out) is not
bound to the request: a browser that leaves never loses the new refresh token,
nor keeps a session it asked to close. It is bounded to 25 seconds.
"""

import asyncio
import base64
import hashlib
import logging
import secrets
from collections.abc import Awaitable, Callable, Coroutine
from dataclasses import dataclass, replace
from datetime import UTC, datetime, timedelta
from typing import Any, Final

from starlette.requests import Request
from starlette.responses import Response

from app.auth.identity import TOKEN_REFRESHED, security_event
from app.auth.provider import Provider, ProviderTokens
from app.auth.store import Session, SessionStore
from app.auth.verifier import InvalidTokenError, Verifier

SESSION_COOKIE: Final = "__Host-session"  # the __Host- prefix pins it to this host, path / and Secure
LOGIN_COOKIE: Final = "__Host-login"  # binds a sign-in in progress to the browser that started it
LOGIN_TTL: Final = timedelta(minutes=10)
WORK_TIMEOUT: Final = 25.0  # seconds for a change of a session: the wait for its lock and the exchange


@dataclass(frozen=True, slots=True)
class SessionSettings:
    """Settings of the web session."""

    client_id: str
    audience: str
    public_base_url: str
    web_app_url: str
    ttl: timedelta  # absolute lifetime of a session
    idle_ttl: timedelta  # a session unused for longer ends

    @property
    def callback_url(self) -> str:
        """The callback of the web sign-in."""
        return self.public_base_url + "/auth/callback"


def random_token(size: int) -> str:
    """``size`` random bytes of the cryptographic generator, base64url encoded."""
    return secrets.token_urlsafe(size)


def digest(value: str) -> bytes:
    """SHA-256 of a cookie value: the database never holds the value."""
    return hashlib.sha256(value.encode()).digest()


def pkce_challenge(verifier: str) -> str:
    """S256 challenge of a PKCE verifier (RFC 7636)."""
    return base64.urlsafe_b64encode(hashlib.sha256(verifier.encode("ascii")).digest()).decode().rstrip("=")


def set_cookie(response: Response, name: str, value: str, max_age: timedelta | None) -> None:
    """An HttpOnly, Secure, SameSite=Lax cookie on path /; ``None`` deletes it."""
    if max_age is None:
        response.set_cookie(name, "", max_age=0, expires=0, path="/", secure=True, httponly=True, samesite="lax")
    else:
        seconds = int(max_age.total_seconds())
        response.set_cookie(name, value, max_age=seconds, path="/", secure=True, httponly=True, samesite="lax")


class WebSessions:
    """Sessions of the browsers, kept in ``store``."""

    def __init__(
        self,
        settings: SessionSettings,
        provider: Provider,
        verifier: Verifier,
        store: SessionStore,
        *,
        log: logging.Logger,
        clock: Callable[[], datetime] = lambda: datetime.now(UTC),
    ) -> None:
        self.settings = settings
        self.provider = provider
        self.verifier = verifier
        self.store = store
        self.log = log
        self.now = clock
        self._work: set[asyncio.Task[Any]] = set()

    async def detached[T](self, work: Coroutine[Any, Any, T]) -> T:
        """Run ``work`` apart from the request, bounded to ``WORK_TIMEOUT``; the caller may leave."""

        async def bounded() -> T:
            async with asyncio.timeout(WORK_TIMEOUT):
                return await work

        task = asyncio.create_task(bounded())
        self._work.add(task)
        task.add_done_callback(self._work.discard)
        return await asyncio.shield(task)

    async def drain(self, within_s: float) -> None:
        """Wait for the session work still running (stop of the back)."""
        if self._work:
            await asyncio.wait(set(self._work), timeout=within_s)

    async def from_request(self, request: Request) -> Session | None:
        """The live session of the cookie of ``request``, refreshed when its access token expired, or None."""
        cookie = request.cookies.get(SESSION_COOKIE)
        if not cookie:
            return None
        hashed = digest(cookie)
        session = await self.store.session(hashed)
        if session is None:
            return None
        now = self.now()
        if now > session.expires or now - session.last_seen > self.settings.idle_ttl:
            # ASVS V3.3.2, decided here: an ended session is deleted as soon as its cookie comes back.
            self.log.info("session ended: idle or absolute lifetime reached")
            await self.store.delete_session(hashed)
            return None
        # Every request is activity: the idle time always counts from the last request.
        await self.store.touch_session(hashed, now)
        session = replace(session, last_seen=now)
        if now < session.access_expires:
            return session
        return await self.detached(self.store.change_session(hashed, self.refresh))

    async def refresh(self, current: Session) -> Session | None:
        """Spend the refresh token of ``current`` once and keep its successor; None ends the session."""
        if self.now() < current.access_expires:
            return current  # refreshed by a concurrent request
        if not current.refresh_token:
            return None
        tokens = await self.provider.token_request(
            {
                "grant_type": "refresh_token",
                "refresh_token": current.refresh_token,
                "client_id": self.settings.client_id,
            }
        )
        if tokens is None:
            self.log.info("session ended: refresh refused")
            return None
        if not tokens.refresh or tokens.refresh == current.refresh_token:
            # The protocol requires a new refresh token at each use (stack-auth.md).
            self.log.warning("session ended: refresh token not rotated by the provider")
            await self.provider.revoke(tokens.refresh or current.refresh_token, self.settings.client_id)
            return None
        try:
            access = await self.verifier.verify(tokens.access, self.settings.audience)
        except InvalidTokenError:
            access = None
        if access is None or access.identity.subject != current.identity.subject:
            self.log.info("session ended: refreshed access token refused")
            return None
        security_event(self.log, TOKEN_REFRESHED)
        return replace(
            current,
            identity=replace(access.identity, via_session=True),
            refresh_token=tokens.refresh,
            access_expires=self.access_expiry(tokens, access.expires),
        )

    def access_expiry(self, tokens: ProviderTokens, signed_expiry: datetime) -> datetime:
        """When the session must refresh its access token.

        Slightly before the provider says it expires, and never after the signed
        ``exp`` of the token itself: an ``expires_in`` absent or too long never
        extends the rights.
        """
        now = self.now()
        ttl = timedelta(seconds=tokens.expires_in)
        if ttl <= timedelta(0) or ttl > signed_expiry - now:
            ttl = signed_expiry - now
        margin = min(max(ttl / 10, timedelta(0)), timedelta(seconds=5))
        return now + ttl - margin

    async def end(self, id_hash: bytes, csrf_given: str | None) -> bool | None:
        """Close the session (CSRF token required) and revoke its refresh token at the provider.

        None: no session; False: CSRF token missing or wrong; True: closed. Under the
        lock of the session: a refresh in progress finishes first, so the refresh
        token revoked is the current one, never its predecessor.
        """
        outcome: bool | None = None

        async def close(current: Session) -> Session | None:
            nonlocal outcome
            if not same_secret(csrf_given, current.csrf_token):
                outcome = False
                return current
            await self.provider.revoke(current.refresh_token, self.settings.client_id)
            outcome = True
            return None

        await self.detached(self.store.change_session(id_hash, close))
        return outcome


def same_secret(given: str | None, expected: str) -> bool:
    """Compare two secrets in constant time; an empty one never matches."""
    return bool(given) and bool(expected) and secrets.compare_digest(str(given).encode(), expected.encode())


type SessionLookup = Callable[[Request], Awaitable[Session | None]]
