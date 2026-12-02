"""The single composition point of the back (ARC-3): ``create_app()``.

Configuration in, application out: the shared resources (database pool, HTTP
client of the identity provider, session service, rate limiters) are born in the
``lifespan`` and reach the routes through ``Depends`` and the request state; the
routers of every domain are included here, and the ports a domain consumes are
wired here (``dependency_overrides``). No business logic lives here.
"""

import asyncio
import logging
import time
from collections.abc import AsyncIterator, Callable, Mapping
from contextlib import asynccontextmanager
from dataclasses import dataclass, field
from datetime import UTC, datetime
from types import MappingProxyType
from typing import Any, Final

import httpx
from fastapi import FastAPI

from app.auth import router as auth_router
from app.auth.dependencies import ACCOUNTS, Guard
from app.auth.keys import KeySet
from app.auth.provider import Provider, new_http_client
from app.auth.sessions import SessionSettings, WebSessions
from app.auth.store import PostgresSessionStore
from app.auth.verifier import Verifier
from app.platform import health
from app.platform.config import Settings
from app.platform.db import ConnectionInit, open_pool
from app.platform.metrics import Registry
from app.platform.middleware import install_chain
from app.platform.problems import register_problem_handlers
from app.platform.ratelimit import RateLimiter
from app.platform.routing import verify_routes
from app.users import router as users_router
from app.users.dependencies import account_directory

# isort: split
# example:begin (make remove-example deletes this block)
from app.notes import router as notes_router
from app.notes.dependencies import OWNERS
from app.users.dependencies import owner_directory

# example:end

# Rate limits per client and per minute (AUT-7): the sign-in endpoints and the
# other public routes. 150 sign-ins a minute leave room for a whole conformance
# pass and stop an automated client.
_LIMITS: Final = MappingProxyType({"login": 150, "callback": 150, "public": 300})


def _utc_now() -> datetime:
    return datetime.now(UTC)


@dataclass(frozen=True, slots=True)
class Wiring:
    """What a test may replace; production keeps the defaults."""

    http_client: Callable[[], httpx.AsyncClient] = new_http_client
    clock: Callable[[], datetime] = _utc_now
    monotonic: Callable[[], float] = time.monotonic
    db_settings: Mapping[str, str] = field(default_factory=dict)
    db_init: ConnectionInit | None = None
    db_max_size: int = 10


def create_app(
    settings: Settings, log: logging.Logger, metrics: Registry | None = None, wiring: Wiring | None = None
) -> FastAPI:
    """The API configured by ``settings``."""
    wired = wiring or Wiring()

    @asynccontextmanager
    async def lifespan(_: FastAPI) -> AsyncIterator[dict[str, Any]]:
        pool = await open_pool(
            settings.database_url.get_secret_value(),
            max_size=wired.db_max_size,
            server_settings=wired.db_settings,
            init=wired.db_init,
        )
        client = wired.http_client()
        try:
            provider = Provider(settings.oidc_issuer, settings.oidc_discovery_url, client, log, wired.monotonic)
            jwks_url = settings.oidc_jwks_url

            async def keys_address() -> str:
                return jwks_url if jwks_url else await provider.jwks_url()

            verifier = Verifier(settings.oidc_issuer, KeySet(keys_address, client, wired.monotonic))
            sessions = WebSessions(
                SessionSettings(
                    client_id=settings.oidc_client_id,
                    audience=settings.oidc_audience,
                    public_base_url=settings.public_base_url,
                    web_app_url=settings.web_app_url,
                    ttl=settings.session_ttl,
                    idle_ttl=settings.session_idle_ttl,
                ),
                provider,
                verifier,
                PostgresSessionStore(pool),
                log=log,
                clock=wired.clock,
            )
            yield {
                "pool": pool,
                "sessions": sessions,
                "guard": Guard(verifier, settings.oidc_audience, sessions, log),
                "limiters": {name: RateLimiter(n, 60.0, wired.monotonic) for name, n in _LIMITS.items()},
                "client_ip_header": settings.client_ip_header,
            }
            await sessions.drain(settings.shutdown_grace.total_seconds())
        finally:
            await client.aclose()
            try:
                await asyncio.wait_for(pool.close(), timeout=5.0)
            except TimeoutError:
                pool.terminate()

    app = FastAPI(lifespan=lifespan, docs_url=None, redoc_url=None, openapi_url=None, redirect_slashes=False)
    app.include_router(health.build_router())
    app.include_router(users_router.build_router())
    app.include_router(auth_router.build_router())
    app.dependency_overrides[ACCOUNTS] = account_directory
    # example:begin (make remove-example deletes this block)
    app.include_router(notes_router.build_router())
    app.dependency_overrides[OWNERS] = owner_directory
    # example:end
    register_problem_handlers(app, log)
    install_chain(app, log, settings.cors_allowed_origins, metrics)
    verify_routes(app)
    return app
