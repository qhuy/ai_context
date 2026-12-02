"""Structured logs of the back: JSON, one event per line, on the standard output.

The request id travels in a context variable set by the request id middleware
and is added to every event written while the request runs (OBS-1). Fields are
given with ``extra=``; an exception is written as its type and the places it went
through, never its message (it may carry a value of the request, PRV-1).
"""

import contextvars
import json
import logging
import sys
import traceback
from datetime import UTC, datetime
from types import MappingProxyType
from typing import Final, TextIO, override

_REQUEST_ID: Final[contextvars.ContextVar[str]] = contextvars.ContextVar("request_id", default="")
_LEVELS: Final = MappingProxyType(
    {"debug": logging.DEBUG, "info": logging.INFO, "warn": logging.WARNING, "error": logging.ERROR}
)
# Attributes every LogRecord has: anything else came from extra= and is written.
_RECORD_FIELDS: Final = frozenset(
    {
        "name",
        "msg",
        "args",
        "levelname",
        "levelno",
        "pathname",
        "filename",
        "module",
        "exc_info",
        "exc_text",
        "stack_info",
        "lineno",
        "funcName",
        "created",
        "msecs",
        "relativeCreated",
        "thread",
        "threadName",
        "processName",
        "process",
        "taskName",
        "message",
        "asctime",
    }
)


def set_request_id(request_id: str) -> contextvars.Token[str]:
    """Attach ``request_id`` to the events of the current request."""
    return _REQUEST_ID.set(request_id)


def reset_request_id(token: contextvars.Token[str]) -> None:
    """Detach the request id once the request is answered."""
    _REQUEST_ID.reset(token)


def current_request_id() -> str:
    """The request id of the current request, or an empty string."""
    return _REQUEST_ID.get()


class JsonFormatter(logging.Formatter):
    """One JSON object per event: time, level, msg, request_id, then the fields."""

    @override
    def format(self, record: logging.LogRecord) -> str:
        event: dict[str, object] = {
            "time": datetime.fromtimestamp(record.created, UTC).isoformat(timespec="milliseconds"),
            "level": record.levelname.lower().replace("warning", "warn"),
            "msg": record.getMessage(),
        }
        request_id = _REQUEST_ID.get()
        if request_id:
            event["request_id"] = request_id
        for key, value in vars(record).items():
            if key not in _RECORD_FIELDS and not key.startswith("_"):
                event[key] = value
        if record.exc_info and record.exc_info[1] is not None:
            error = record.exc_info[1]
            event["error_type"] = type(error).__name__
            frames = traceback.extract_tb(error.__traceback__)
            event["error_at"] = [f"{f.filename.rsplit('/', 1)[-1]}:{f.lineno}:{f.name}" for f in frames[-8:]]
        return json.dumps(event, default=str, ensure_ascii=False, separators=(",", ":"))


def configure_logging(level: str, stream: TextIO | None = None) -> logging.Logger:
    """Send every log of the process (the back, uvicorn, asyncio, warnings) as JSON to ``stream``.

    Returns the logger of the back (``api``).
    """
    handler = logging.StreamHandler(stream if stream is not None else sys.stdout)
    handler.setFormatter(JsonFormatter())
    root = logging.getLogger()
    root.handlers[:] = [handler]
    root.setLevel(logging.WARNING)
    logging.captureWarnings(capture=True)
    api = logging.getLogger("api")
    api.setLevel(_LEVELS[level])
    # The access log is the back's own (one "request" event); uvicorn keeps its
    # warnings and errors only, written by the handler above.
    for name in ("uvicorn", "uvicorn.error", "uvicorn.access"):
        server = logging.getLogger(name)
        server.handlers.clear()
        server.propagate = True
        server.setLevel(logging.WARNING)
    return api
