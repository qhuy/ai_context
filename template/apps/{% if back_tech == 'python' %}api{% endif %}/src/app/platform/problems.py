"""The single error handler of the back (tech-python.md, SEC-3).

Every error answer leaves in the format of the contract, ``application/problem+json``
(RFC 9457), with a stable ``code``. This module is the only place that turns an
error into an HTTP status; an unexpected error is logged once, here, and
answered without any internal detail.
"""

import json
import logging
from collections.abc import Sequence
from types import MappingProxyType
from typing import Final

from fastapi import FastAPI
from fastapi.exceptions import RequestValidationError
from fastapi.routing import APIRoute, iter_route_contexts
from starlette.exceptions import HTTPException
from starlette.requests import Request
from starlette.responses import Response

from app.platform.errors import (
    BAD_REQUEST,
    INTERNAL_ERROR,
    METHOD_NOT_ALLOWED,
    NOT_FOUND,
    UNAVAILABLE,
    VALIDATION_FAILED,
    DomainError,
    FieldError,
    InvalidInputError,
    MalformedRequestError,
    NotFoundError,
    ProblemError,
    UnavailableError,
)

PROBLEM_JSON: Final = "application/problem+json"

# Status and stable title of every code of the contract (ErrorCode).
_CATALOG: Final = MappingProxyType(
    {
        "bad_request": (400, "Bad request"),
        "invalid_cursor": (400, "Invalid cursor"),
        "unauthenticated": (401, "Authentication required"),
        "forbidden": (403, "Forbidden"),
        "csrf_failed": (403, "CSRF check failed"),
        "not_found": (404, "Not found"),
        "method_not_allowed": (405, "Method not allowed"),
        "payload_too_large": (413, "Payload too large"),
        "unsupported_media_type": (415, "Unsupported media type"),
        "validation_failed": (422, "Validation failed"),
        "rate_limited": (429, "Too many requests"),
        "internal_error": (500, "Internal error"),
        "unavailable": (503, "Service unavailable"),
    }
)


def problem_body(code: str, fields: Sequence[FieldError] = ()) -> tuple[int, bytes]:
    """The status and JSON body of ``code``; a code outside the contract never reaches a client."""
    if code not in _CATALOG:
        code = INTERNAL_ERROR
    status, title = _CATALOG[code]
    body: dict[str, object] = {"type": "about:blank", "title": title, "status": status, "code": code}
    if fields:
        body["errors"] = [{"field": f.field, "message": f.message} for f in fields]
    return status, json.dumps(body, separators=(",", ":")).encode()


def problem_headers(status: int, extra: Sequence[tuple[str, str]] = ()) -> list[tuple[bytes, bytes]]:
    """Headers of a problem answer: a 401 carries the Bearer challenge (RFC 6750)."""
    headers = [(b"content-type", PROBLEM_JSON.encode()), (b"cache-control", b"no-store")]
    if status == 401:
        headers.append((b"www-authenticate", b'Bearer realm="api"'))
    headers.extend((k.lower().encode("latin-1"), v.encode("latin-1")) for k, v in extra)
    return headers


def problem_response(code: str, fields: Sequence[FieldError] = (), headers: Sequence[tuple[str, str]] = ()) -> Response:
    """The answer of ``code``."""
    status, body = problem_body(code, fields)
    response = Response(content=body, status_code=status)
    response.raw_headers = [*problem_headers(status, headers), (b"content-length", str(len(body)).encode())]
    return response


def _allowed_methods(request: Request) -> str:
    """Methods served on the path of ``request`` (the Allow header of a 405)."""
    methods: set[str] = set()
    for context in iter_route_contexts(request.app.router.routes):
        route = context.original_route
        if isinstance(route, APIRoute) and route.path_regex.match(request.url.path):
            methods |= route.methods or set()
    return ", ".join(sorted(methods))


def answer(request: Request, error: Exception, log: logging.Logger) -> Response:
    """Translate ``error`` into its answer: the only mapping from errors to HTTP statuses."""
    match error:
        case ProblemError():
            return problem_response(error.code, headers=error.headers)
        case InvalidInputError():
            return problem_response(VALIDATION_FAILED, error.fields)
        case MalformedRequestError():
            return problem_response(error.code)
        case NotFoundError():
            return problem_response(NOT_FOUND)
        case UnavailableError():
            log.warning("dependency unavailable", extra={"error_type": type(error.__cause__ or error).__name__})
            return problem_response(UNAVAILABLE)
        case RequestValidationError():
            return problem_response(VALIDATION_FAILED, _fields(error))
        case HTTPException(status_code=404):
            return problem_response(NOT_FOUND)
        case HTTPException(status_code=405):
            return problem_response(METHOD_NOT_ALLOWED, headers=[("Allow", _allowed_methods(request))])
        case HTTPException(status_code=400):
            return problem_response(BAD_REQUEST)
        case _:
            log.error("unexpected error", exc_info=error)
            return problem_response(INTERNAL_ERROR)


def _fields(error: RequestValidationError) -> list[FieldError]:
    fields = []
    for e in error.errors():
        loc = [str(part) for part in e.get("loc", ()) if part not in ("body", "query", "path", "header")]
        fields.append(FieldError(".".join(loc), str(e.get("msg", "invalid"))))
    return fields


def register_problem_handlers(app: FastAPI, log: logging.Logger) -> None:
    """Install the handler for every error the framework or the domains raise."""

    async def handle(request: Request, error: Exception) -> Response:
        return answer(request, error, log)

    for kind in (DomainError, HTTPException, RequestValidationError):
        app.add_exception_handler(kind, handle)
