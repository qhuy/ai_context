"""The single cursor pagination of the API (REU-1, PRF-2).

Lists are sorted by creation time then id, both descending, and walked with an
opaque cursor that carries the last item seen (keyset pagination, no OFFSET).
Pure: the HTTP layer gives the query parameters, services cut the pages.
"""

import base64
import binascii
import json
import uuid
from collections.abc import Callable, Iterable, Sequence
from dataclasses import dataclass
from datetime import datetime
from typing import Final

from app.platform.errors import BAD_REQUEST, INVALID_CURSOR, FieldError, InvalidInputError, MalformedRequestError

DEFAULT_LIMIT: Final = 20
MAX_LIMIT: Final = 100
_MAX_CURSOR: Final = 512


@dataclass(frozen=True, slots=True)
class Cursor:
    """The position after which the next page starts."""

    created_at: datetime
    id: uuid.UUID


@dataclass(frozen=True, slots=True)
class PageRequest:
    """A validated page request: ``limit`` items after ``after`` (None: first page)."""

    limit: int = DEFAULT_LIMIT
    after: Cursor | None = None


def parse_page(params: Iterable[tuple[str, str]]) -> PageRequest:
    """Read ``limit`` and ``cursor``.

    Another parameter, or one given twice, is ``bad_request``; a limit outside 1
    to 100 is a field error; an unreadable cursor is ``invalid_cursor``.
    """
    seen: dict[str, str] = {}
    for name, value in params:
        if name not in ("limit", "cursor") or name in seen:
            raise MalformedRequestError(BAD_REQUEST)
        seen[name] = value
    limit = DEFAULT_LIMIT
    if "limit" in seen:
        raw = seen["limit"]
        if not raw.isascii() or not raw.isdigit() or len(raw) > 3 or not 1 <= int(raw) <= MAX_LIMIT:
            raise InvalidInputError([FieldError("limit", "must be an integer between 1 and 100")])
        limit = int(raw)
    after = _decode(seen["cursor"]) if "cursor" in seen else None
    return PageRequest(limit=limit, after=after)


def _decode(value: str) -> Cursor:
    if not value or len(value) > _MAX_CURSOR or not value.isascii():
        raise MalformedRequestError(INVALID_CURSOR)
    try:
        raw = base64.urlsafe_b64decode(value + "=" * (-len(value) % 4))
        wire = json.loads(raw)
        if not isinstance(wire, dict) or set(wire) != {"t", "id"}:
            raise MalformedRequestError(INVALID_CURSOR)
        t, ident = wire["t"], wire["id"]
        if not isinstance(t, str) or not isinstance(ident, str) or len(ident) != 36:
            raise MalformedRequestError(INVALID_CURSOR)
        created = datetime.fromisoformat(t)
        if created.tzinfo is None:
            raise MalformedRequestError(INVALID_CURSOR)
        return Cursor(created_at=created, id=uuid.UUID(ident))
    except (binascii.Error, ValueError, UnicodeDecodeError) as err:
        raise MalformedRequestError(INVALID_CURSOR) from err


def encode_cursor(cursor: Cursor) -> str:
    """The opaque form of ``cursor``."""
    wire = {"t": cursor.created_at.isoformat(), "id": str(cursor.id)}
    return base64.urlsafe_b64encode(json.dumps(wire, separators=(",", ":")).encode()).decode().rstrip("=")


def cut_page[T](rows: Sequence[T], limit: int, key: Callable[[T], Cursor]) -> tuple[list[T], str | None]:
    """Cut a result read with ``limit + 1`` rows: the page and the next cursor (None on the last page)."""
    if len(rows) <= limit:
        return list(rows), None
    page = list(rows[:limit])
    return page, encode_cursor(key(page[-1]))
