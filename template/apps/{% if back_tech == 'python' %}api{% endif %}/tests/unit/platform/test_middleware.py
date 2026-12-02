"""The middleware chain: request id, access log, security headers, CORS, recovery, body size (SEC-3, SEC-4, OBS-1)."""

import asyncio
import json
import logging
from collections.abc import AsyncIterator

import httpx
from fastapi import APIRouter, FastAPI
from starlette.requests import Request

from app.platform.middleware import MAX_BODY, RecoveryMiddleware, install_chain
from app.platform.problems import register_problem_handlers
from app.platform.routing import PUBLIC, add_route
from app.platform.validation import InputModel, read_json
from tests.conftest import LogCapture, running, settings_for

SECURITY_HEADERS = {
    "x-content-type-options": "nosniff",
    "referrer-policy": "no-referrer",
    "x-frame-options": "DENY",
    "content-security-policy": "default-src 'none'; frame-ancestors 'none'",
    "strict-transport-security": "max-age=63072000; includeSubDomains",
    "cache-control": "no-store",
    "content-disposition": 'attachment; filename="api.json"',
}


async def test_chain_headers_cors_and_errors(logs: LogCapture) -> None:
    """Every answer carries the request id, the security headers and, for an allowed origin only, CORS."""
    async with running(settings_for()) as api:
        allowed = await api.client.get("/healthz", headers={"Origin": "http://web.test", "X-Request-Id": "abc.DEF-1_2"})
        assert allowed.status_code == 200
        assert allowed.headers["x-request-id"] == "abc.DEF-1_2"
        for name, value in SECURITY_HEADERS.items():
            assert allowed.headers[name] == value
        assert allowed.headers["access-control-allow-origin"] == "http://web.test"
        assert allowed.headers["access-control-allow-credentials"] == "true"
        assert "server" not in allowed.headers
        other = await api.client.get(
            "/healthz", headers={"Origin": "http://evil.test", "X-Request-Id": "bad id with spaces"}
        )
        assert "access-control-allow-origin" not in other.headers
        assert other.headers["x-request-id"] != "bad id with spaces" and len(other.headers["x-request-id"]) == 36
        preflight = await api.client.options(
            "/v1/me", headers={"Origin": "http://web.test", "Access-Control-Request-Method": "POST"}
        )
        assert preflight.status_code == 204
        assert preflight.headers["access-control-allow-methods"] == "GET, POST, PATCH, DELETE"
        assert "X-CSRF-Token" in preflight.headers["access-control-allow-headers"]
        denied = await api.client.options(
            "/v1/me", headers={"Origin": "http://evil.test", "Access-Control-Request-Method": "POST"}
        )
        assert "access-control-allow-methods" not in denied.headers
        unavailable = await api.client.get("/readyz", headers={"Origin": "http://web.test"})
        assert unavailable.status_code == 503
        assert unavailable.headers["access-control-allow-origin"] == "http://web.test"
        assert unavailable.json()["code"] == "unavailable"
    requests = [e for e in logs.events() if e["msg"] == "request"]
    assert {(e["route"], e["status"]) for e in requests} >= {("/healthz", 200), ("/readyz", 503), ("unmatched", 204)}
    assert all("request_id" in e and "duration_ms" in e for e in requests)
    assert any(e["request_id"] == "abc.DEF-1_2" for e in requests)


class _Text(InputModel):
    text: str


def _faulty_app(log: logging.Logger) -> FastAPI:
    app = FastAPI(redirect_slashes=False, openapi_url=None, docs_url=None, redoc_url=None)
    router = APIRouter()

    async def boom() -> None:
        msg = "secret detail of the failure"
        raise RuntimeError(msg)

    async def echo(request: Request) -> _Text:
        return _Text(text=(await read_json(request, _Text)).text)

    async def slow() -> None:
        await asyncio.sleep(5)

    add_route(router, "GET", "/boom", boom, access=PUBLIC)
    add_route(router, "POST", "/echo", echo, access=PUBLIC, response_model=_Text)
    add_route(router, "GET", "/slow", slow, access=PUBLIC)
    app.include_router(router)
    register_problem_handlers(app, log)
    install_chain(app, log, ("http://web.test",), None)
    return app


async def test_recovery_answers_without_detail(logs: LogCapture) -> None:
    """An unexpected error is one 500 problem without detail, logged once with its type, never its message."""
    app = _faulty_app(logging.getLogger("api"))
    async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://api.test") as client:
        answer = await client.get("/boom", headers={"Origin": "http://web.test"})
    assert answer.status_code == 500
    assert answer.headers["content-type"] == "application/problem+json"
    assert answer.json() == {"type": "about:blank", "title": "Internal error", "status": 500, "code": "internal_error"}
    assert answer.headers["x-content-type-options"] == "nosniff"
    assert answer.headers["access-control-allow-origin"] == "http://web.test"
    errors = [e for e in logs.events() if e["level"] == "error"]
    assert len(errors) == 1 and errors[0]["error_type"] == "RuntimeError" and errors[0]["request_id"]
    assert "secret detail" not in logs.text()


async def test_a_request_past_its_deadline_is_cut_off(logs: LogCapture) -> None:
    async def slow(scope: object, receive: object, send: object) -> None:
        await asyncio.sleep(5)

    log = logging.getLogger("api")
    sent: list[dict[str, object]] = []

    async def receive() -> dict[str, object]:
        return {"type": "http.request", "body": b""}

    async def send(message: dict[str, object]) -> None:
        sent.append(message)

    scope: dict[str, object] = {
        "type": "http",
        "method": "GET",
        "path": "/",
        "headers": [],
        "query_string": b"",
        "app": None,
    }
    await RecoveryMiddleware(slow, log, deadline=0.05)(scope, receive, send)  # type: ignore[arg-type]  # a bare ASGI callable
    assert sent[0]["status"] == 503
    assert any(e["msg"] == "request cut off at its deadline" for e in logs.events())


async def test_every_answer_with_a_body_names_its_type() -> None:
    """ASVS V14.4.1: success, error, 404, 405 and 413 answers all state their content type."""
    app = _faulty_app(logging.getLogger("api"))
    async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://api.test") as client:
        answers = [
            await client.post("/echo", json={"text": "hi"}),
            await client.post("/echo", content=b"{}", headers={"Content-Type": "text/plain"}),
            await client.get("/missing"),
            await client.delete("/echo"),
            await client.post("/echo", content=b"x" * (MAX_BODY + 1), headers={"Content-Type": "application/json"}),
        ]
    assert [a.status_code for a in answers] == [200, 415, 404, 405, 413]
    assert answers[0].headers["content-type"] == "application/json"
    for answer in answers[1:]:
        assert answer.headers["content-type"] == "application/problem+json"
        assert json.loads(answer.content)["status"] == answer.status_code
    assert answers[3].headers["allow"] == "POST"


async def test_body_size_is_bounded_even_without_its_length() -> None:
    app = _faulty_app(logging.getLogger("api"))

    async def chunks() -> AsyncIterator[bytes]:
        for _ in range(3):
            yield b"x" * (MAX_BODY // 2)

    async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://api.test") as client:
        streamed = await client.post("/echo", content=chunks(), headers={"Content-Type": "application/json"})
        bad_length = await client.post(
            "/echo", content=b"{}", headers={"Content-Type": "application/json", "Content-Length": "abc"}
        )
    assert streamed.status_code == 413 and streamed.json()["code"] == "payload_too_large"
    assert bad_length.status_code == 400


async def test_headers_are_bounded() -> None:
    """A request whose headers exceed 32 KiB is refused in the problem format."""
    async with running(settings_for()) as api:
        large = await api.client.get("/healthz", headers={"X-Large": "a" * 40_000})
        split = await api.client.get("/healthz", headers={f"X-Part-{i}": "a" * 4_000 for i in range(9)})
        fine = await api.client.get("/healthz", headers={"X-Small": "a" * 1_000})
        preflight = await api.client.options(
            "/v1/me",
            headers={"Origin": "http://web.test", "Access-Control-Request-Method": "GET", "X-Large": "a" * 40_000},
        )
    assert large.status_code == 400 and large.json()["code"] == "bad_request"
    assert split.status_code == 400
    assert preflight.status_code == 400  # CORS does not answer it by itself
    assert preflight.headers["access-control-allow-origin"] == "http://web.test"
    assert fine.status_code == 200


async def test_the_body_limit_is_the_one_of_the_contract() -> None:
    """V12.1.1: the whole application refuses a body announced over 64 KiB, before any route."""
    assert MAX_BODY == 64 * 1024
    async with running(settings_for()) as api:
        over = await api.client.post("/auth/logout", content=b"x" * (MAX_BODY + 1))
        at = await api.client.post("/auth/logout", content=b"x" * MAX_BODY)
    assert over.status_code == 413 and over.json()["code"] == "payload_too_large"
    assert at.status_code != 413
