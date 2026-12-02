"""Shared fixtures of the tests (DAT-2).

- ``database_url`` / ``pool``: a schema of its own per test, migrated by Alembic,
  on the PostgreSQL of TEST_DATABASE_URL; without it the integration tests are
  skipped, and REQUIRE_DB=1 (set by ``make test``) makes that a failure.
- ``FakeProvider``: an OpenID Connect provider on httpx's mock transport
  (discovery, keys, token and revocation endpoints), signing its own tokens.
- ``Clock``: a clock the tests move.
- ``running``: the application of ``create_app`` with its lifespan, behind an
  httpx client.
"""

import asyncio
import base64
import hashlib
import json
import logging
import os
import secrets
import signal
import socket
import subprocess
import sys
import threading
import time
import uuid
from collections.abc import AsyncIterator, Callable, Iterator, Mapping
from contextlib import asynccontextmanager
from dataclasses import dataclass, field
from datetime import UTC, datetime, timedelta
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import parse_qs, urlsplit, urlunsplit

import asyncpg
import httpx
import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import ec, rsa
from fastapi import FastAPI

from app.main import Wiring, create_app
from app.platform.config import Settings, load_settings
from app.platform.db import Pool, open_pool
from app.platform.logging import JsonFormatter
from app.platform.metrics import Registry

API_ROOT = Path(__file__).resolve().parents[1]
ISSUER = "https://idp.test/realms/app"
AUDIENCE = "app-api"
CLIENT_ID = "app"


# ── Database ──────────────────────────────────────────────────────────────────


def _test_database_url() -> str:
    url = os.environ.get("TEST_DATABASE_URL", "")
    if not url:
        if os.environ.get("REQUIRE_DB") == "1":
            pytest.fail("TEST_DATABASE_URL is required (REQUIRE_DB=1): start PostgreSQL with 'make infra-db'")
        pytest.skip("integration test: TEST_DATABASE_URL is not set")
    return url


def migrate(url: str, schema: str, *commands: tuple[str, str]) -> None:
    """Run Alembic commands (``("upgrade", "head")``...) on ``schema``, through a connection of the test.

    The documented way to share a connection with Alembic (``config.attributes``):
    migrations/env.py then uses it as it is.
    """
    from alembic import command  # noqa: PLC0415 — Alembic and SQLAlchemy: the tests only, never src/app
    from alembic.config import Config  # noqa: PLC0415
    from sqlalchemy.engine import Connection  # noqa: PLC0415
    from sqlalchemy.ext.asyncio import create_async_engine  # noqa: PLC0415
    from sqlalchemy.pool import NullPool  # noqa: PLC0415

    def apply(connection: Connection) -> None:
        config = Config(str(API_ROOT / "alembic.ini"))
        config.attributes["connection"] = connection
        for name, target in commands:
            getattr(command, name)(config, target)

    async def run() -> None:
        engine = create_async_engine(
            "postgresql+asyncpg://",
            async_creator=lambda: asyncpg.connect(url, server_settings={"search_path": schema}),
            poolclass=NullPool,
        )
        try:
            async with engine.connect() as connection:
                await connection.run_sync(apply)
                await connection.commit()
        finally:
            await engine.dispose()

    asyncio.run(run())


@pytest.fixture
def database_url() -> str:
    """TEST_DATABASE_URL, or a skip (a failure with REQUIRE_DB=1)."""
    return _test_database_url()


@pytest.fixture
async def schema(database_url: str) -> AsyncIterator[str]:
    """A schema of its own, migrated, dropped after the test."""
    name = "t_" + secrets.token_hex(6)
    conn = await asyncpg.connect(database_url)
    try:
        await conn.execute(f'CREATE SCHEMA "{name}"')  # name made of hexadecimal digits only
    finally:
        await conn.close()
    await asyncio.to_thread(migrate, database_url, name, ("upgrade", "head"))
    try:
        yield name
    finally:
        conn = await asyncpg.connect(database_url)
        try:
            await conn.execute(f'DROP SCHEMA "{name}" CASCADE')
        finally:
            await conn.close()


@pytest.fixture
async def pool(database_url: str, schema: str) -> AsyncIterator[Pool]:
    """A pool on the schema of the test."""
    created = await open_pool(database_url, server_settings={"search_path": schema})
    try:
        yield created
    finally:
        await created.close()


# ── Clock ─────────────────────────────────────────────────────────────────────


@dataclass
class Clock:
    """A clock the tests move; ``monotonic`` follows it."""

    now: datetime = field(default_factory=lambda: datetime.now(UTC))
    _origin: float = field(default_factory=time.monotonic)

    def __call__(self) -> datetime:
        return self.now

    def monotonic(self) -> float:
        return self._origin + (self.now - datetime(2000, 1, 1, tzinfo=UTC)).total_seconds()

    def advance(self, **delta: float) -> None:
        self.now += timedelta(**delta)


# ── Fake identity provider ────────────────────────────────────────────────────


@dataclass
class _Key:
    kid: str
    alg: str
    private: Any
    jwk: dict[str, Any]


def _ec_key(kid: str) -> _Key:
    private = ec.generate_private_key(ec.SECP256R1())
    jwk = json.loads(jwt.algorithms.ECAlgorithm.to_jwk(private.public_key()))
    jwk.update(kid=kid, use="sig", alg="ES256")
    return _Key(kid, "ES256", private, jwk)


def _rsa_key(kid: str, bits: int = 2048) -> _Key:
    private = rsa.generate_private_key(public_exponent=65537, key_size=bits)
    jwk = json.loads(jwt.algorithms.RSAAlgorithm.to_jwk(private.public_key()))
    jwk.update(kid=kid, use="sig", alg="RS256")
    return _Key(kid, "RS256", private, jwk)


@dataclass
class Grant:
    """An authorization code given by the fake provider."""

    subject: str
    roles: list[str]
    nonce: str
    challenge: str
    redirect_uri: str
    auth_time: int | None = None


class FakeProvider:
    """An OpenID Connect provider on httpx's mock transport.

    It signs access and ID tokens with its current key, keeps the codes it
    gave, rotates refresh tokens (each one is used once) and records every call.
    Tests change its behaviour through its attributes.
    """

    def __init__(self, issuer: str = ISSUER) -> None:
        self.issuer = issuer
        self.keys = [_ec_key("k1")]
        self.codes: dict[str, Grant] = {}
        self.refresh_tokens: dict[str, Grant] = {}
        self.revoked: list[str] = []
        self.calls: list[str] = []
        self.access_ttl = 300
        self.token_status: int | None = None  # answer of the token endpoint, forced
        self.rotate_refresh = True
        self.refresh_value: str | None = None  # the refresh token given, forced ("" for none)
        self.discovery_status = 200
        self.jwks_status = 200
        self.hold: asyncio.Event | None = None  # the token endpoint waits for it
        self.on_token: Callable[[], None] | None = None
        self.transport = httpx.MockTransport(self._handle)

    def client(self) -> httpx.AsyncClient:
        """The HTTP client the back uses to reach this provider."""
        return httpx.AsyncClient(transport=self.transport, follow_redirects=False)

    def rotate_key(self) -> None:
        """Publish a new signing key and sign with it from now on."""
        self.keys.insert(0, _ec_key(f"k{len(self.keys) + 1}"))

    def token(
        self,
        *,
        subject: str | None = "user-1",
        roles: list[str] | None = None,
        audience: str = AUDIENCE,
        issuer: str | None = None,
        expires_in: int | None = None,
        key: _Key | None = None,
        headers: Mapping[str, Any] | None = None,
        **claims: Any,
    ) -> str:
        """A token signed by this provider (or by ``key``); claims set to None are left out."""
        signer = key or self.keys[0]
        now = int(time.time())
        body: dict[str, Any] = {
            "iss": issuer or self.issuer,
            "aud": audience,
            "sub": subject,
            "iat": now,
            "exp": now + (self.access_ttl if expires_in is None else expires_in),
            "roles": ["user"] if roles is None else roles,
        }
        body.update(claims)
        body = {k: v for k, v in body.items() if v is not None}
        return jwt.encode(body, signer.private, algorithm=signer.alg, headers={"kid": signer.kid, **(headers or {})})

    def grant(
        self, nonce: str, challenge: str, redirect_uri: str, subject: str = "user-1", roles: list[str] | None = None
    ) -> str:
        """An authorization code, as the provider gives it at the end of a sign-in."""
        code = secrets.token_urlsafe(16)
        self.codes[code] = Grant(subject, ["user"] if roles is None else roles, nonce, challenge, redirect_uri)
        return code

    def _tokens(self, grant: Grant, *, id_token: bool) -> dict[str, Any]:
        refresh = secrets.token_urlsafe(24) if self.refresh_value is None else self.refresh_value
        if refresh:
            self.refresh_tokens[refresh] = grant
        answer: dict[str, Any] = {
            "access_token": self.token(subject=grant.subject, roles=grant.roles),
            "token_type": "Bearer",
            "expires_in": self.access_ttl,
        }
        if refresh:
            answer["refresh_token"] = refresh
        if id_token:
            answer["id_token"] = self.token(
                subject=grant.subject, audience=CLIENT_ID, nonce=grant.nonce, auth_time=grant.auth_time
            )
        return answer

    async def _handle(self, request: httpx.Request) -> httpx.Response:
        path = request.url.path
        self.calls.append(f"{request.method} {path}")
        base = self.issuer
        if path.endswith("/.well-known/openid-configuration"):
            doc = {
                "issuer": self.issuer,
                "authorization_endpoint": base + "/protocol/openid-connect/auth",
                "token_endpoint": base + "/protocol/openid-connect/token",
                "revocation_endpoint": base + "/protocol/openid-connect/revoke",
                "jwks_uri": base + "/protocol/openid-connect/certs",
            }
            return httpx.Response(self.discovery_status, json=doc)
        if path.endswith("/certs"):
            return httpx.Response(self.jwks_status, json={"keys": [k.jwk for k in self.keys]})
        if path.endswith("/revoke"):
            self.revoked.append(parse_qs(request.content.decode())["token"][0])
            return httpx.Response(200)
        if path.endswith("/token"):
            if self.on_token is not None:
                self.on_token()
            if self.hold is not None:
                await self.hold.wait()
            if self.token_status is not None:
                return httpx.Response(self.token_status, json={"error": "forced"})
            form = {k: v[0] for k, v in parse_qs(request.content.decode()).items()}
            if form.get("grant_type") == "authorization_code":
                grant = self.codes.pop(form.get("code", ""), None)
                verifier = form.get("code_verifier", "")
                challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).decode().rstrip("=")
                if grant is None or grant.challenge != challenge or grant.redirect_uri != form.get("redirect_uri"):
                    return httpx.Response(400, json={"error": "invalid_grant"})
                return httpx.Response(200, json=self._tokens(grant, id_token=True))
            if form.get("grant_type") == "refresh_token":
                old = form.get("refresh_token", "")
                grant = self.refresh_tokens.get(old)
                if grant is None:
                    return httpx.Response(400, json={"error": "invalid_grant"})
                if self.rotate_refresh:
                    del self.refresh_tokens[old]
                    return httpx.Response(200, json=self._tokens(grant, id_token=False))
                answer = self._tokens(grant, id_token=False)
                answer["refresh_token"] = old
                return httpx.Response(200, json=answer)
            return httpx.Response(400, json={"error": "unsupported_grant_type"})
        return httpx.Response(404)


@pytest.fixture
def provider() -> FakeProvider:
    """A fresh fake identity provider."""
    return FakeProvider()


@pytest.fixture
def clock() -> Clock:
    """A clock the test moves."""
    return Clock()


# ── Application ───────────────────────────────────────────────────────────────


def settings_for(database_url: str = "postgres://app:x@127.0.0.1:1/app", **values: str) -> Settings:
    """Settings of a test application (values by environment variable name)."""
    env = {
        "DATABASE_URL": database_url,
        "OIDC_ISSUER": ISSUER,
        "OIDC_AUDIENCE": AUDIENCE,
        "OIDC_CLIENT_ID": CLIENT_ID,
        "PUBLIC_BASE_URL": "http://api.test",
        "WEB_APP_URL": "http://web.test",
        "CORS_ALLOWED_ORIGINS": "http://web.test",
    }
    env.update(values)
    return load_settings(env)


class LogCapture(logging.Handler):
    """The JSON events written by the application during a test."""

    def __init__(self) -> None:
        super().__init__()
        self.setFormatter(JsonFormatter())
        self.lines: list[str] = []

    def emit(self, record: logging.LogRecord) -> None:
        self.lines.append(self.format(record))

    def events(self) -> list[dict[str, Any]]:
        return [json.loads(line) for line in self.lines]

    def text(self) -> str:
        return "\n".join(self.lines)


@pytest.fixture
def logs() -> Iterator[LogCapture]:
    """The JSON events of the logger ``api`` during the test."""
    capture = LogCapture()
    log = logging.getLogger("api")
    level, propagate = log.level, log.propagate
    log.addHandler(capture)
    log.setLevel(logging.DEBUG)
    log.propagate = False
    try:
        yield capture
    finally:
        log.removeHandler(capture)
        log.setLevel(level)
        log.propagate = propagate


@dataclass
class Running:
    """A running application: its client, its state and its parts."""

    app: FastAPI
    client: httpx.AsyncClient
    state: dict[str, Any]
    metrics: Registry | None


@asynccontextmanager
async def running(
    settings: Settings,
    *,
    provider: FakeProvider | None = None,
    clock: Clock | None = None,
    schema: str | None = None,
    metrics: bool = False,
    wiring_extra: Mapping[str, Any] | None = None,
) -> AsyncIterator[Running]:
    """``create_app(settings)`` with its lifespan, behind an httpx client on 127.0.0.1."""
    fake = provider or FakeProvider()
    wiring = Wiring(
        http_client=fake.client,
        clock=clock or (lambda: datetime.now(UTC)),
        monotonic=clock.monotonic if clock else time.monotonic,
        db_settings={"search_path": schema} if schema else {},
        **dict(wiring_extra or {}),
    )
    registry = Registry() if metrics else None
    app = create_app(settings, logging.getLogger("api"), registry, wiring)
    async with app.router.lifespan_context(app) as state:
        assert state is not None

        async def with_state(scope: Any, receive: Any, send: Any) -> None:
            scope["state"] = dict(state)
            await app(scope, receive, send)

        transport = httpx.ASGITransport(app=with_state, client=("127.0.0.1", 50000))
        async with httpx.AsyncClient(transport=transport, base_url="http://api.test") as client:
            yield Running(app, client, dict(state), registry)


def bearer(token: str) -> dict[str, str]:
    """The Authorization header of ``token``."""
    return {"Authorization": f"Bearer {token}"}


def query_of(location: str) -> dict[str, str]:
    """The query parameters of a redirect."""
    return {k: v[0] for k, v in parse_qs(urlsplit(location).query).items()}


def new_subject() -> str:
    """A subject no other test uses."""
    return "user-" + uuid.uuid4().hex[:12]


# ── Processes: a real back, its own database, a key server ─────────────────────


@pytest.fixture
async def fresh_database(database_url: str) -> AsyncIterator[str]:
    """A database of its own, migrated (the back of a process reads DATABASE_URL as it is)."""
    name = "d_" + secrets.token_hex(6)
    admin = await asyncpg.connect(database_url)
    try:
        await admin.execute(f'CREATE DATABASE "{name}"')  # hexadecimal digits only
        url = urlunsplit(urlsplit(database_url)._replace(path="/" + name))
        await asyncio.to_thread(migrate, url, "public", ("upgrade", "head"))
        yield url
    finally:
        await admin.execute(f'DROP DATABASE IF EXISTS "{name}" WITH (FORCE)')
        await admin.close()


class KeyServer:
    """Discovery and keys of a fake provider over real HTTP, for a back started as a process."""

    def __init__(self) -> None:
        self._server = ThreadingHTTPServer(("127.0.0.1", 0), self._handler())
        self.issuer = f"http://127.0.0.1:{self._server.server_address[1]}"
        self.provider = FakeProvider(self.issuer)
        self._thread = threading.Thread(target=self._server.serve_forever, daemon=True)

    def _handler(self) -> type[BaseHTTPRequestHandler]:
        outer = self

        class Handler(BaseHTTPRequestHandler):
            def do_GET(self) -> None:
                body: dict[str, object]
                if self.path == "/.well-known/openid-configuration":
                    body = {
                        "issuer": outer.issuer,
                        "authorization_endpoint": outer.issuer + "/auth",
                        "token_endpoint": outer.issuer + "/token",
                        "jwks_uri": outer.issuer + "/certs",
                    }
                elif self.path == "/certs":
                    body = {"keys": [k.jwk for k in outer.provider.keys]}
                else:
                    self.send_error(404)
                    return
                data = json.dumps(body).encode()
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)

            def log_message(self, format: str, *args: Any) -> None:
                return

        return Handler

    def __enter__(self) -> KeyServer:
        self._thread.start()
        return self

    def __exit__(self, *_: object) -> None:
        self._server.shutdown()
        self._server.server_close()


@pytest.fixture
def key_server() -> Iterator[KeyServer]:
    """A provider that serves its discovery document and its keys over HTTP."""
    with KeyServer() as server:
        yield server


def free_port() -> int:
    """A TCP port free on 127.0.0.1 right now."""
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return int(sock.getsockname()[1])


@dataclass
class BackProcess:
    """A back started as a process: its address, its output, the time it took to be ready."""

    process: subprocess.Popen[bytes]
    url: str
    stdout: Path
    stderr: Path
    ready_s: float = 0.0

    def stop(self, timeout: float = 10.0) -> int:
        """SIGTERM, then the exit code (a stop longer than ``timeout`` fails the test)."""
        if self.process.poll() is None:
            self.process.send_signal(signal.SIGTERM)
        try:
            return self.process.wait(timeout)
        except subprocess.TimeoutExpired:
            self.process.kill()
            pytest.fail(f"the back did not stop within {timeout} s after SIGTERM")

    def events(self) -> list[dict[str, Any]]:
        """The lines of the standard output, each a JSON object."""
        return [json.loads(line) for line in self.stdout.read_text().splitlines()]


def start_back(
    env: Mapping[str, str], workdir: Path, *, source: Path = API_ROOT, args: tuple[str, ...] = (), wait: bool = True
) -> BackProcess:
    """``python -m app`` of ``source`` (its src/ on PYTHONPATH), ready when /readyz answers 200."""
    port = env.get("PORT") or str(free_port())
    full = {
        "PATH": os.environ.get("PATH", ""),
        "PYTHONPATH": str(source / "src"),
        "PYTHONDONTWRITEBYTECODE": "1",
        "PORT": port,
        "OIDC_AUDIENCE": AUDIENCE,
        "OIDC_CLIENT_ID": CLIENT_ID,
        "METRICS_ENABLED": "false",
        **env,
    }
    name = secrets.token_hex(4)
    stdout, stderr = workdir / f"back-{name}.log", workdir / f"back-{name}.err"
    began = time.perf_counter()
    with stdout.open("wb") as out, stderr.open("wb") as err:  # the process keeps its own copies
        process = subprocess.Popen(  # noqa: S603 — this interpreter, fixed arguments
            [sys.executable, "-m", "app", *args], cwd=source, env=full, stdout=out, stderr=err
        )
    back = BackProcess(process, f"http://127.0.0.1:{port}", stdout, stderr)
    if not wait:
        return back
    with httpx.Client(timeout=1.0) as client:
        while time.perf_counter() - began < 30:
            if process.poll() is not None:
                pytest.fail(
                    f"the back exited ({process.returncode}): {stdout.read_text()[-2000:]} {stderr.read_text()[-500:]}"
                )
            try:
                if client.get(back.url + "/readyz").status_code == 200:
                    back.ready_s = time.perf_counter() - began
                    return back
            except httpx.TransportError:
                pass
            time.sleep(0.002)
    back.stop()
    pytest.fail("the back was not ready within 30 s")
