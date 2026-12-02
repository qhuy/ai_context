"""The single error handler: every error in application/problem+json (SEC-3, CTR-3)."""

import json
import logging

from fastapi.exceptions import RequestValidationError
from starlette.exceptions import HTTPException
from starlette.requests import Request

from app.platform.errors import (
    FieldError,
    InvalidInputError,
    MalformedRequestError,
    NotFoundError,
    ProblemError,
    UnavailableError,
)
from app.platform.problems import answer, problem_response
from tests.conftest import LogCapture

EXPECTED = {
    "bad_request": 400,
    "invalid_cursor": 400,
    "unauthenticated": 401,
    "forbidden": 403,
    "csrf_failed": 403,
    "not_found": 404,
    "method_not_allowed": 405,
    "payload_too_large": 413,
    "unsupported_media_type": 415,
    "validation_failed": 422,
    "rate_limited": 429,
    "internal_error": 500,
    "unavailable": 503,
}


def _request() -> Request:
    from fastapi import FastAPI  # noqa: PLC0415

    return Request(
        {"type": "http", "method": "GET", "path": "/x", "headers": [], "query_string": b"", "app": FastAPI()}
    )


def test_maps_every_kind_of_error(logs: LogCapture) -> None:
    for code, status in EXPECTED.items():
        response = problem_response(code)
        body = json.loads(bytes(response.body))
        assert response.status_code == status
        assert body == {"type": "about:blank", "title": body["title"], "status": status, "code": code}
        assert response.headers["content-type"] == "application/problem+json"
        assert response.headers["cache-control"] == "no-store"
        assert ("www-authenticate" in response.headers) == (status == 401)
    unknown = json.loads(bytes(problem_response("teapot").body))
    assert unknown["code"] == "internal_error" and unknown["status"] == 500
    log = logging.getLogger("api")
    cases = [
        (ProblemError("rate_limited", (("Retry-After", "7"),)), 429),
        (InvalidInputError([FieldError("title", "too long")]), 422),
        (MalformedRequestError("invalid_cursor"), 400),
        (NotFoundError(), 404),
        (UnavailableError("database down"), 503),
        (RequestValidationError([{"loc": ("query", "limit"), "msg": "bad", "type": "x"}]), 422),
        (HTTPException(404), 404),
        (HTTPException(405), 405),
        (HTTPException(400), 400),
        (KeyError("password=hunter2"), 500),
    ]
    for error, status in cases:
        response = answer(_request(), error, log)
        assert response.status_code == status, error
        body = json.loads(bytes(response.body))
        assert set(body) <= {"type", "title", "status", "code", "errors"}
    assert answer(_request(), cases[0][0], log).headers["retry-after"] == "7"
    fields = json.loads(bytes(answer(_request(), cases[1][0], log).body))["errors"]
    assert fields == [{"field": "title", "message": "too long"}]
    assert "hunter2" not in logs.text()
    assert [e["error_type"] for e in logs.events() if e["level"] == "error"] == ["KeyError"]
