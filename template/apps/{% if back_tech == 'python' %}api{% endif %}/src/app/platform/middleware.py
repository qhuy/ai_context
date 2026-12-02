"""The middleware chain of the back, the single place where it is configured (SEC-4).

Order, outermost first: request id, access log and metrics, security headers,
CORS, recovery (with the deadline of a request), body size. Every answer, those
written by the chain itself included (500, 413, preflight), carries the request
id, the security headers and the CORS grant, and is logged and counted once.
Pure ASGI middlewares: nothing is buffered, nothing runs in a thread.
"""

import asyncio
import logging
import re
import time
import uuid
from collections.abc import Sequence
from typing import Final, Protocol

from fastapi import FastAPI
from starlette.requests import Request
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from app.platform.errors import BAD_REQUEST, PAYLOAD_TOO_LARGE, UNAVAILABLE, MalformedRequestError, ProblemError
from app.platform.logging import reset_request_id, set_request_id
from app.platform.problems import answer, problem_body, problem_headers

MAX_BODY: Final = 64 * 1024  # contract: JSON bodies of 64 KiB at most
MAX_HEADERS: Final = 32 * 1024  # bytes of the whole header block of a request
REQUEST_DEADLINE: Final = 30.0  # seconds: a request still running is cut off
_SAFE_REQUEST_ID: Final = re.compile(r"^[A-Za-z0-9._-]{1,128}$")
_SECURITY_HEADERS: Final = (
    (b"x-content-type-options", b"nosniff"),
    (b"referrer-policy", b"no-referrer"),
    (b"x-frame-options", b"DENY"),
    (b"content-security-policy", b"default-src 'none'; frame-ancestors 'none'"),
    (b"strict-transport-security", b"max-age=63072000; includeSubDomains"),
    (b"cross-origin-opener-policy", b"same-origin"),
    (b"cross-origin-resource-policy", b"same-origin"),
    (b"cache-control", b"no-store"),
    # ASVS V14.4.2: an answer of the API opened by a browser is a download.
    (b"content-disposition", b'attachment; filename="api.json"'),
)


class Observer(Protocol):
    """Receives one call per answered request (metrics)."""

    def observe(self, method: str, route: str, status: int) -> None:
        """Count one answer."""


def _header(scope: Scope, name: bytes) -> str | None:
    for key, value in scope["headers"]:
        if key == name:
            return str(value.decode("latin-1"))
    return None


def _with(message: Message, headers: Sequence[tuple[bytes, bytes]], replace: bool = False) -> None:
    """Add ``headers`` to a response start message (``replace``: drop an existing value first)."""
    current = list(message.get("headers", []))
    names = {k for k, _ in headers}
    if replace:
        current = [(k, v) for k, v in current if k not in names]
    present = {k for k, _ in current}
    current.extend((k, v) for k, v in headers if replace or k not in present)
    message["headers"] = current


class RequestIdMiddleware:
    """Keep the caller's X-Request-Id when it is a safe token, or generate one."""

    def __init__(self, app: ASGIApp) -> None:
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        given = _header(scope, b"x-request-id")
        request_id = given if given is not None and _SAFE_REQUEST_ID.fullmatch(given) else str(uuid.uuid4())
        token = set_request_id(request_id)

        async def send_with_id(message: Message) -> None:
            if message["type"] == "http.response.start":
                _with(message, [(b"x-request-id", request_id.encode())], replace=True)
            await send(message)

        try:
            await self.app(scope, receive, send_with_id)
        finally:
            reset_request_id(token)


class AccessLogMiddleware:
    """One structured event per request (no query string, no header) and the metrics."""

    def __init__(self, app: ASGIApp, log: logging.Logger, metrics: Observer | None) -> None:
        self.app = app
        self.log = log
        self.metrics = metrics

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        began = time.perf_counter()
        status = 500

        async def record(message: Message) -> None:
            nonlocal status
            if message["type"] == "http.response.start":
                status = int(message["status"])
            await send(message)

        try:
            await self.app(scope, receive, record)
        finally:
            route = getattr(scope.get("route"), "path", None) or "unmatched"
            if self.metrics is not None:
                self.metrics.observe(scope["method"], route, status)
            self.log.info(
                "request",
                extra={
                    "method": scope["method"],
                    "route": route,
                    "status": status,
                    "duration_ms": round((time.perf_counter() - began) * 1000),
                },
            )


class SecurityHeadersMiddleware:
    """The security headers of every answer."""

    def __init__(self, app: ASGIApp) -> None:
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        async def secured(message: Message) -> None:
            if message["type"] == "http.response.start":
                _with(message, _SECURITY_HEADERS)
            await send(message)

        await self.app(scope, receive, secured)


class CorsMiddleware:
    """Grant the configured origins only, with credentials, and answer their preflights."""

    def __init__(self, app: ASGIApp, origins: Sequence[str]) -> None:
        self.app = app
        self.origins = frozenset(origins)

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        origin = _header(scope, b"origin")
        allowed = origin is not None and origin in self.origins
        grant: list[tuple[bytes, bytes]] = [(b"vary", b"Origin")]
        if allowed and origin is not None:
            grant += [
                (b"access-control-allow-origin", origin.encode("latin-1")),
                (b"access-control-allow-credentials", b"true"),
                (b"access-control-expose-headers", b"X-Request-Id, Location, Retry-After"),
            ]
        # A preflight is answered here, unless its headers are over the bound: the body
        # size middleware then refuses it, with the grant.
        preflight = scope["method"] == "OPTIONS" and _header(scope, b"access-control-request-method") is not None
        if preflight and not headers_too_large(scope):
            if allowed:
                grant += [
                    (b"access-control-allow-methods", b"GET, POST, PATCH, DELETE"),
                    (b"access-control-allow-headers", b"Authorization, Content-Type, X-CSRF-Token, X-Request-Id"),
                    (b"access-control-max-age", b"600"),
                ]
            await send({"type": "http.response.start", "status": 204, "headers": grant})
            await send({"type": "http.response.body", "body": b""})
            return

        async def granted(message: Message) -> None:
            if message["type"] == "http.response.start":
                _with(message, grant)
            await send(message)

        await self.app(scope, receive, granted)


class RecoveryMiddleware:
    """Turn an unexpected error, or a request over its deadline, into an answer without detail."""

    def __init__(self, app: ASGIApp, log: logging.Logger, deadline: float = REQUEST_DEADLINE) -> None:
        self.app = app
        self.log = log
        self.deadline = deadline

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        started = False

        async def tracked(message: Message) -> None:
            nonlocal started
            if message["type"] == "http.response.start":
                started = True
            await send(message)

        try:
            async with asyncio.timeout(self.deadline):
                await self.app(scope, receive, tracked)
        except Exception as error:
            if started:
                self.log.error("error after the answer started", exc_info=error)
                return
            if isinstance(error, TimeoutError):
                self.log.warning("request cut off at its deadline", extra={"deadline_s": self.deadline})
                error = ProblemError(UNAVAILABLE)
            response = answer(Request(scope), error, self.log)
            await response(scope, receive, tracked)


def headers_too_large(scope: Scope) -> bool:
    """Whether the header block of the request is over MAX_HEADERS bytes (as the server parsed it)."""
    return sum(len(k) + len(v) + 4 for k, v in scope["headers"]) > MAX_HEADERS


class BodyLimitMiddleware:
    """Refuse headers over 32 KiB and a body announced larger than the contract allows; bound the body read."""

    def __init__(self, app: ASGIApp, limit: int = MAX_BODY) -> None:
        self.app = app
        self.limit = limit

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        length = _header(scope, b"content-length")
        code = None
        unreadable_length = length is not None and (not length.isascii() or not length.isdigit())
        if headers_too_large(scope) or unreadable_length:
            code = BAD_REQUEST
        elif length is not None and int(length) > self.limit:
            code = PAYLOAD_TOO_LARGE
        if code is not None:
            status, body = problem_body(code)
            await send({"type": "http.response.start", "status": status, "headers": problem_headers(status)})
            await send({"type": "http.response.body", "body": body})
            return
        received = 0

        async def bounded() -> Message:
            nonlocal received
            message = await receive()
            if message["type"] == "http.request":
                received += len(message.get("body", b""))
                if received > self.limit:
                    raise MalformedRequestError(PAYLOAD_TOO_LARGE)
            return message

        await self.app(scope, bounded, send)


def install_chain(app: FastAPI, log: logging.Logger, origins: Sequence[str], metrics: Observer | None) -> None:
    """Wrap ``app`` in the chain (the last middleware added is the outermost)."""
    app.add_middleware(BodyLimitMiddleware)
    app.add_middleware(RecoveryMiddleware, log=log)
    app.add_middleware(CorsMiddleware, origins=origins)
    app.add_middleware(SecurityHeadersMiddleware)
    app.add_middleware(AccessLogMiddleware, log=log, metrics=metrics)
    app.add_middleware(RequestIdMiddleware)
