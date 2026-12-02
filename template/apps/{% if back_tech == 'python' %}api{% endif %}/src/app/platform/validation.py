"""Input validation at the boundary (SEC-1, REU-1): the single reader of request bodies.

A body is exactly one JSON object of media type ``application/json``, of at most
64 KiB (bounded by the body size middleware), read strictly: invalid UTF-8,
duplicate names, ``NaN``, trailing data or nesting deeper than 32 levels are
``400``; a value that is not an object, an unknown field, a wrong type, ``null``, a text that PostgreSQL cannot
hold (U+0000, unpaired surrogate) or a broken bound is ``422`` with the fields.
Every input model derives from ``InputModel`` (unknown fields refused, strict
types): ``validate_input`` reads no other.
It runs inside the route, after the access rule: an anonymous caller gets 401.
"""

import json
from typing import Any, Final, NoReturn

from pydantic import BaseModel, ConfigDict, ValidationError
from starlette.requests import Request

from app.platform.errors import (
    BAD_REQUEST,
    UNSUPPORTED_MEDIA_TYPE,
    FieldError,
    InvalidInputError,
    MalformedRequestError,
)

_JSON: Final = "application/json"
MAX_DEPTH: Final = 32


class InputModel(BaseModel):
    """The base of every request body: unknown fields refused (no mass assignment), strict types."""

    model_config = ConfigDict(extra="forbid", strict=True, frozen=True)


def media_type(content_type: str | None) -> str:
    """The media type of a Content-Type header, lower-cased, without its parameters."""
    return (content_type or "").split(";", 1)[0].strip().lower()


def unusable_text(value: str) -> bool:
    """Whether ``value`` holds a character PostgreSQL text cannot store (U+0000, an unpaired surrogate)."""
    return "\x00" in value or any(0xD800 <= ord(c) <= 0xDFFF for c in value)


def _no_duplicates(pairs: list[tuple[str, Any]]) -> dict[str, Any]:
    names = [name for name, _ in pairs]
    if len(set(names)) != len(names):
        raise MalformedRequestError(BAD_REQUEST)
    return dict(pairs)


def _no_constant(_: str) -> NoReturn:
    raise MalformedRequestError(BAD_REQUEST)


def _unusable_fields(value: object) -> list[FieldError]:
    """Texts PostgreSQL cannot hold; walked without recursion, nesting bounded to MAX_DEPTH."""
    found: list[FieldError] = []
    pending: list[tuple[object, str, int]] = [(value, "", 0)]
    while pending:
        item, path, depth = pending.pop()
        if depth > MAX_DEPTH:
            raise MalformedRequestError(BAD_REQUEST)
        if isinstance(item, str) and unusable_text(item):
            found.append(FieldError(path, "must not contain U+0000 nor an unpaired surrogate"))
        elif isinstance(item, dict):
            found += [FieldError(path or name, "invalid field name") for name in item if unusable_text(name)]
            inner = [(v, f"{path}.{name}" if path else name, depth + 1) for name, v in item.items()]
            pending.extend(reversed(inner))
        elif isinstance(item, list):
            pending.extend(reversed([(v, f"{path}[{i}]", depth + 1) for i, v in enumerate(item)]))
    return found


def decode_json_object(raw: bytes) -> dict[str, Any]:
    """Decode ``raw`` as exactly one JSON object, strictly."""
    try:
        text = raw.decode("utf-8", errors="strict")
        value = json.loads(text, object_pairs_hook=_no_duplicates, parse_constant=_no_constant)
    except (UnicodeDecodeError, ValueError, RecursionError) as err:  # ValueError: JSON errors, numbers too long
        raise MalformedRequestError(BAD_REQUEST) from err
    if not isinstance(value, dict):
        raise InvalidInputError([FieldError("", "a JSON object is expected")])
    fields = _unusable_fields(value)
    if fields:
        raise InvalidInputError(fields)
    return value


def validate_input[M: InputModel](model: type[M], data: dict[str, Any]) -> M:
    """``data`` checked by ``model`` (strict, unknown fields refused); field errors are 422."""
    config = model.model_config
    if InputModel not in model.__mro__ or config.get("extra") != "forbid" or not config.get("strict"):
        msg = f"{model.__name__}: an input model derives from InputModel and keeps its configuration"
        raise TypeError(msg)
    try:
        return model.model_validate(data, strict=True)
    except ValidationError as err:
        fields = []
        for e in err.errors(include_input=False, include_url=False, include_context=False):
            name = ".".join(str(part) for part in e["loc"])
            message = "unknown field" if e["type"] == "extra_forbidden" else e["msg"]
            fields.append(FieldError(name, message))
        raise InvalidInputError(fields) from None


async def read_json[M: InputModel](request: Request, model: type[M]) -> M:
    """The body of ``request`` as ``model``."""
    if media_type(request.headers.get("content-type")) != _JSON:
        raise MalformedRequestError(UNSUPPORTED_MEDIA_TYPE)
    return validate_input(model, decode_json_object(await request.body()))
