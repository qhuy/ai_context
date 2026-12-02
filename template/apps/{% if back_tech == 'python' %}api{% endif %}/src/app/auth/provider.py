"""The OpenID Connect provider seen by the back: discovery, token and revocation endpoints.

The discovery document is read once, on first use, by one download shared by
every caller and detached from them (bounded to five seconds): a caller that
goes away never cancels it for the others. A failure is shared too, and the
document is read again only after a delay that doubles at each failure (one
second to thirty), so a provider that is down is not called in a loop.
Every exchange is bounded in time and size, and never follows a redirect: a
code or a token only goes to the addresses of the discovery document.
"""

import asyncio
import json
import logging
import time
from collections.abc import Callable, Mapping
from dataclasses import dataclass
from typing import Final

import httpx

from app.platform.errors import UnavailableError

MAX_ANSWER: Final = 1 << 20  # bytes read from any answer of the provider
EXCHANGE_TIMEOUT: Final = 10.0  # seconds for a whole exchange, its answer included
_DISCOVERY_TIMEOUT: Final = 5.0
_FIRST_DELAY: Final = 1.0
_MAX_DELAY: Final = 30.0


@dataclass(frozen=True, slots=True)
class Discovery:
    """The endpoints named by the discovery document."""

    issuer: str
    authorization_endpoint: str
    token_endpoint: str
    revocation_endpoint: str
    jwks_uri: str


@dataclass(frozen=True, slots=True)
class ProviderTokens:
    """The answer of the token endpoint."""

    access: str
    id: str
    refresh: str
    expires_in: float


def new_http_client() -> httpx.AsyncClient:
    """The HTTP client of every call to the provider: TLS checked, no redirect, bounded time."""
    return httpx.AsyncClient(
        follow_redirects=False,
        timeout=httpx.Timeout(EXCHANGE_TIMEOUT, connect=5.0),
        limits=httpx.Limits(max_connections=20, max_keepalive_connections=5),
        trust_env=False,
    )


async def read_bounded(response: httpx.Response, limit: int = MAX_ANSWER) -> bytes:
    """The body of ``response``, refused beyond ``limit`` bytes."""
    chunks: list[bytes] = []
    size = 0
    async for chunk in response.aiter_bytes():
        size += len(chunk)
        if size > limit:
            msg = "answer of the provider too large"
            raise UnavailableError(msg)
        chunks.append(chunk)
    return b"".join(chunks)


def _text(doc: Mapping[str, object], name: str) -> str:
    value = doc.get(name)
    return value if isinstance(value, str) else ""


class Provider:
    """The provider of ``issuer``; ``discovery_url``, when given, is where its document is read."""

    def __init__(
        self,
        issuer: str,
        discovery_url: str | None,
        client: httpx.AsyncClient,
        log: logging.Logger,
        clock: Callable[[], float] = time.monotonic,
    ) -> None:
        self.issuer = issuer
        # OpenID Connect Discovery § 4: the issuer without its trailing slash.
        self._discovery_url = discovery_url or issuer.rstrip("/") + "/.well-known/openid-configuration"
        self._client = client
        self._log = log
        self._clock = clock
        self._doc: Discovery | None = None
        self._inflight: asyncio.Task[Discovery] | None = None
        self._failures = 0
        self._retry_at = 0.0
        self._tasks: set[asyncio.Task[None]] = set()

    async def metadata(self) -> Discovery:
        """The discovery document; ``UnavailableError`` while the provider cannot be read."""
        if self._doc is not None:
            return self._doc
        task = self._inflight
        if task is None:
            if self._clock() < self._retry_at:
                msg = "identity provider unreachable (retry later)"
                raise UnavailableError(msg)
            task = asyncio.create_task(self._read())
            task.add_done_callback(_consume)
            self._inflight = task
        return await asyncio.shield(task)

    async def _read(self) -> Discovery:
        try:
            async with asyncio.timeout(_DISCOVERY_TIMEOUT):
                doc = await self._fetch()
        except (UnavailableError, httpx.HTTPError, TimeoutError, ValueError) as err:
            self._failures += 1
            delay = min(_MAX_DELAY, _FIRST_DELAY * 2 ** (self._failures - 1))
            self._retry_at = self._clock() + delay
            msg = "identity provider discovery failed"
            raise UnavailableError(msg) from err
        finally:
            self._inflight = None
        self._doc, self._failures = doc, 0
        return doc

    async def _fetch(self) -> Discovery:
        async with self._client.stream("GET", self._discovery_url, headers={"Accept": "application/json"}) as response:
            if response.status_code != 200:
                msg = f"discovery: status {response.status_code}"
                raise UnavailableError(msg)
            raw = await read_bounded(response)
        doc = json.loads(raw)
        if not isinstance(doc, dict):
            msg = "discovery document is not an object"
            raise UnavailableError(msg)
        found = Discovery(
            issuer=_text(doc, "issuer"),
            authorization_endpoint=_text(doc, "authorization_endpoint"),
            token_endpoint=_text(doc, "token_endpoint"),
            revocation_endpoint=_text(doc, "revocation_endpoint"),
            jwks_uri=_text(doc, "jwks_uri"),
        )
        # OpenID Connect Discovery § 4.3: the document must name this very issuer.
        if found.issuer != self.issuer or not found.authorization_endpoint or not found.token_endpoint:
            msg = "discovery document does not match the configured issuer"
            raise UnavailableError(msg)
        return found

    async def jwks_url(self) -> str:
        """The ``jwks_uri`` of the discovery document."""
        doc = await self.metadata()
        if not doc.jwks_uri:
            msg = "discovery document has no jwks_uri"
            raise UnavailableError(msg)
        return doc.jwks_uri

    async def token_request(self, form: Mapping[str, str]) -> ProviderTokens | None:
        """Post ``form`` to the token endpoint.

        The tokens, or None when the provider refused the grant or the client (400
        or 401, RFC 6749 § 5.2). Any other answer, 429 included, says nothing of
        the grant: ``UnavailableError``.
        """
        doc = await self.metadata()
        try:
            async with (
                asyncio.timeout(EXCHANGE_TIMEOUT),
                self._client.stream(
                    "POST", doc.token_endpoint, data=dict(form), headers={"Accept": "application/json"}
                ) as response,
            ):
                if response.status_code in (400, 401):
                    return None
                raw = await read_bounded(response)
                status = response.status_code
        except (httpx.HTTPError, TimeoutError) as err:
            msg = "token endpoint unreachable"
            raise UnavailableError(msg) from err
        try:
            answer = json.loads(raw)
        except ValueError as err:
            msg = "token endpoint: unexpected answer"
            raise UnavailableError(msg) from err
        if status != 200 or not isinstance(answer, dict) or not _text(answer, "access_token"):
            msg = f"token endpoint: unexpected answer (status {status})"
            raise UnavailableError(msg)
        expires = answer.get("expires_in")
        expires_in = float(expires) if isinstance(expires, int | float) and 0 < expires < 1e9 else 0.0
        return ProviderTokens(
            access=_text(answer, "access_token"),
            id=_text(answer, "id_token"),
            refresh=_text(answer, "refresh_token"),
            expires_in=expires_in,
        )

    async def revoke(self, refresh: str, client_id: str) -> None:
        """Ask the provider to revoke a refresh token (RFC 7009); a failure is logged, never raised."""
        try:
            doc = await self.metadata()
            if not doc.revocation_endpoint or not refresh:
                self._log.warning("refresh token not revoked at the provider: no revocation endpoint")
                return
            form = {"token": refresh, "token_type_hint": "refresh_token", "client_id": client_id}
            async with (
                asyncio.timeout(EXCHANGE_TIMEOUT),
                self._client.stream("POST", doc.revocation_endpoint, data=form) as response,
            ):
                await read_bounded(response, 1 << 16)
                if response.status_code != 200:
                    self._log.warning(
                        "refresh token not revoked at the provider", extra={"status": response.status_code}
                    )
        except UnavailableError, httpx.HTTPError, TimeoutError:
            self._log.warning("refresh token not revoked at the provider", extra={"error": "provider unreachable"})


def _consume(task: asyncio.Task[Discovery]) -> None:
    """Read the outcome of a shared download, so that a failure nobody awaited is not reported twice."""
    if not task.cancelled():
        task.exception()
