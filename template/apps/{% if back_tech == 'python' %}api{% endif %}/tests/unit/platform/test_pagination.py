"""The single cursor pagination (REU-1, PRF-2, CTR-3)."""

import base64
import uuid
from datetime import UTC, datetime, timedelta

import pytest

from app.platform.errors import InvalidInputError, MalformedRequestError
from app.platform.pagination import Cursor, cut_page, encode_cursor, parse_page


def test_parse_refuses_other_parameters() -> None:
    assert parse_page([]).limit == 20
    assert parse_page([("limit", "100")]).limit == 100
    for params in ([("limit", "1"), ("limit", "2")], [("page", "2")], [("cursor", "a"), ("cursor", "b")]):
        with pytest.raises(MalformedRequestError) as error:
            parse_page(params)
        assert error.value.code in ("bad_request", "invalid_cursor")
    for limit in ("0", "101", "-1", "abc", "1.5", "", "٣"):
        with pytest.raises(InvalidInputError):
            parse_page([("limit", limit)])


def test_cursor_round_trip_and_refusals() -> None:
    cursor = Cursor(created_at=datetime(2026, 1, 2, 3, 4, 5, 678901, tzinfo=UTC), id=uuid.uuid4())
    encoded = encode_cursor(cursor)
    assert "=" not in encoded
    assert parse_page([("cursor", encoded)]).after == cursor
    bad = [
        "",
        "x" * 513,
        "%%%",
        base64.urlsafe_b64encode(b"[]").decode(),
        base64.urlsafe_b64encode(b'{"t":"2026-01-01T00:00:00","id":"' + str(uuid.uuid4()).encode() + b'"}').decode(),
        base64.urlsafe_b64encode(b'{"t":"x","id":"y"}').decode(),
        base64.urlsafe_b64encode(b"\xff\xfe").decode(),
    ]
    for value in bad:
        with pytest.raises(MalformedRequestError) as error:
            parse_page([("cursor", value)])
        assert error.value.code == "invalid_cursor"


def test_cut_page() -> None:
    start = datetime(2026, 1, 1, tzinfo=UTC)
    rows = [Cursor(created_at=start - timedelta(seconds=i), id=uuid.uuid4()) for i in range(3)]
    page, next_cursor = cut_page(rows, 2, lambda c: c)
    assert page == rows[:2]
    assert next_cursor is not None
    assert parse_page([("cursor", next_cursor)]).after == rows[1]
    assert cut_page(rows, 3, lambda c: c) == (rows, None)


def test_a_limit_too_long_for_a_number_is_refused() -> None:
    with pytest.raises(InvalidInputError):
        parse_page([("limit", "9" * 5000)])
