"""Structured logs: JSON, one event per line, with the request id (OBS-1, PRV-1)."""

import io
import json
import logging

from app.platform.logging import configure_logging, reset_request_id, set_request_id


def test_writes_one_json_event_per_line_with_the_request_id() -> None:
    stream = io.StringIO()
    root = logging.getLogger()
    handlers, level = root.handlers[:], root.level
    try:
        log = configure_logging("debug", stream)
        token = set_request_id("req-1")
        log.info("security", extra={"event": "auth.login.failed", "reason": "line\nbreak"})
        reset_request_id(token)
        try:
            raise ValueError("the secret value of the request")
        except ValueError as error:
            log.error("unexpected error", exc_info=error)
        logging.getLogger("uvicorn.error").warning("server warning")
        logging.getLogger("uvicorn.error").info("server chatter")
        logging.getLogger("api").debug("debug event")
    finally:
        root.handlers[:], root.level = handlers, level
    lines = stream.getvalue().splitlines()
    events = [json.loads(line) for line in lines]
    assert events[0]["request_id"] == "req-1" and events[0]["event"] == "auth.login.failed"
    assert "request_id" not in events[1]
    assert events[1]["error_type"] == "ValueError" and events[1]["error_at"]
    assert "secret value" not in stream.getvalue()
    assert [e["msg"] for e in events[2:]] == ["server warning", "debug event"]
    assert all(e["level"] in ("debug", "info", "warn", "error") for e in events)


def test_levels() -> None:
    stream = io.StringIO()
    root = logging.getLogger()
    handlers, level = root.handlers[:], root.level
    try:
        log = configure_logging("warn", stream)
        log.info("hidden")
        log.warning("shown")
    finally:
        root.handlers[:], root.level = handlers, level
        logging.getLogger("api").setLevel(logging.NOTSET)
    assert [json.loads(line)["msg"] for line in stream.getvalue().splitlines()] == ["shown"]
