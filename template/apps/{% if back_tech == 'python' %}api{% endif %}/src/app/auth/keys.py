"""Cache of the public keys published by the identity provider (JWKS, AUT-1).

A known key is served from the cache; an unknown ``kid``, or a cache older than
an hour, downloads the keys again. Downloads are shared (callers wait for the one
in flight, and a caller that goes away never cancels it) and budgeted (three at
once, then one per second): a flood of forged ``kid`` values is refused at once
instead of queuing, and a real new key after a rotation is still fetched. A known
key stays usable while the provider cannot be reached.
"""

import asyncio
import json
import time
from collections.abc import Awaitable, Callable
from typing import Any, Final

import httpx
import jwt

from app.auth.provider import read_bounded
from app.platform.errors import UnavailableError

_MAX_AGE: Final = 3600.0
_DOWNLOAD_TIMEOUT: Final = 5.0
_MIN_RSA_BITS: Final = 2048


class NoUsableKeyError(Exception):
    """No usable key for this token (unknown kid, key of another algorithm, budget spent)."""


class KeySet:
    """The published keys, read from the address given by ``url``."""

    def __init__(
        self,
        url: Callable[[], Awaitable[str]],
        client: httpx.AsyncClient,
        clock: Callable[[], float] = time.monotonic,
        burst: float = 3.0,
        per_second: float = 1.0,
    ) -> None:
        self._url = url
        self._client = client
        self._clock = clock
        self._burst = burst
        self._per_second = per_second
        self._keys: dict[str, dict[str, Any]] = {}
        self._fetched_at: float | None = None
        self._inflight: asyncio.Task[None] | None = None
        self._budget = burst
        self._refilled = clock()

    def _fresh(self) -> bool:
        return self._fetched_at is not None and self._clock() - self._fetched_at < _MAX_AGE

    async def key(self, kid: str, alg: str) -> jwt.PyJWK:
        """The public key ``kid`` for a token signed with ``alg``."""
        if kid in self._keys and self._fresh():
            return _usable(self._keys[kid], alg)
        try:
            await self._download()
        except UnavailableError, NoUsableKeyError:
            if kid in self._keys:  # provider down: a known key stays usable
                return _usable(self._keys[kid], alg)
            raise
        if kid not in self._keys:
            msg = "unknown signing key"
            raise NoUsableKeyError(msg)
        return _usable(self._keys[kid], alg)

    async def _download(self) -> None:
        task = self._inflight
        if task is None:
            now = self._clock()
            self._budget = min(self._burst, self._budget + (now - self._refilled) * self._per_second)
            self._refilled = now
            if self._budget < 1:
                msg = "key download budget spent"
                raise NoUsableKeyError(msg)
            self._budget -= 1
            task = asyncio.create_task(self._refresh())
            task.add_done_callback(_consume)
            self._inflight = task
        await asyncio.shield(task)

    async def _refresh(self) -> None:
        try:
            async with asyncio.timeout(_DOWNLOAD_TIMEOUT):
                url = await self._url()
                async with self._client.stream("GET", url, headers={"Accept": "application/json"}) as response:
                    if response.status_code != 200:
                        msg = f"keys: status {response.status_code}"
                        raise UnavailableError(msg)
                    raw = await read_bounded(response)
            doc = json.loads(raw)
        except (httpx.HTTPError, TimeoutError, ValueError) as err:
            msg = "keys of the identity provider unreachable"
            raise UnavailableError(msg) from err
        finally:
            self._inflight = None
        keys = doc.get("keys") if isinstance(doc, dict) else None
        found: dict[str, dict[str, Any]] = {}
        for jwk in keys if isinstance(keys, list) else []:
            if isinstance(jwk, dict) and _valid(jwk):
                found[jwk["kid"]] = jwk
        self._keys, self._fetched_at = found, self._clock()


def _valid(jwk: dict[str, Any]) -> bool:
    """A signing key with a kid, of a supported type (EC P-256, RSA of 2048 bits or more, Ed25519)."""
    if not isinstance(jwk.get("kid"), str) or not jwk["kid"] or jwk.get("use", "sig") != "sig":
        return False
    if jwk.get("kty") == "RSA":  # checked before PyJWT reads it: a short key is refused, never used
        modulus = jwk.get("n")
        if not isinstance(modulus, str) or len(modulus.rstrip("=")) * 6 < _MIN_RSA_BITS:
            return False
    try:
        jwt.PyJWK(jwk)
    except jwt.PyJWKError, jwt.InvalidKeyError, ValueError, TypeError:
        return False
    return True


def _usable(jwk: dict[str, Any], alg: str) -> jwt.PyJWK:
    """The key for ``alg``: a key declared for another algorithm, or of another type, is refused."""
    declared = jwk.get("alg")
    if declared not in (None, alg):
        msg = "key declared for another algorithm"
        raise NoUsableKeyError(msg)
    try:
        return jwt.PyJWK(jwk, algorithm=alg)
    except (jwt.PyJWKError, jwt.InvalidKeyError, ValueError, TypeError) as err:
        msg = "key of another type than the algorithm"
        raise NoUsableKeyError(msg) from err


def _consume(task: asyncio.Task[None]) -> None:
    if not task.cancelled():
        task.exception()
