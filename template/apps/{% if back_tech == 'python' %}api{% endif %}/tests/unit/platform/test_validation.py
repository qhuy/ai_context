"""Input validation at the boundary (SEC-1, ASVS V5.1.2, V5.1.3, V5.1.4)."""

import pytest
from pydantic import BaseModel, ConfigDict, Field
from starlette.requests import Request

from app.platform.errors import InvalidInputError, MalformedRequestError
from app.platform.validation import InputModel, decode_json_object, media_type, read_json, validate_input


class _Input(InputModel):
    title: str = Field(min_length=1, max_length=3)
    count: int = 0


def _request(body: bytes, content_type: str | None) -> Request:
    headers = [(b"content-type", content_type.encode())] if content_type else []
    sent = False

    async def receive() -> dict[str, object]:
        nonlocal sent
        if sent:
            return {"type": "http.disconnect"}
        sent = True
        return {"type": "http.request", "body": body, "more_body": False}

    return Request({"type": "http", "method": "POST", "path": "/", "headers": headers, "query_string": b""}, receive)


async def test_decode_checks_the_request() -> None:
    assert (await read_json(_request(b'{"title":"a"}', "application/json; charset=utf-8"), _Input)).title == "a"
    for content_type in (None, "text/plain", "application/jsonx", "multipart/form-data"):
        with pytest.raises(MalformedRequestError) as error:
            await read_json(_request(b'{"title":"a"}', content_type), _Input)
        assert error.value.code == "unsupported_media_type"
    for body in (b"", b"{", b'{"title":"a"} {}', b'{"title":"a","title":"b"}', b'{"title":"a","count":NaN}'):
        with pytest.raises(MalformedRequestError) as error:
            await read_json(_request(body, "application/json"), _Input)
        assert error.value.code == "bad_request", body
    for body, field in (
        (b"[]", ""),
        (b"null", ""),
        (b'{"title":"a","extra":1}', "extra"),
        (b'{"title":1}', "title"),
        (b'{"title":null}', "title"),
        (b'{"title":"a","count":"1"}', "count"),
        (b"{}", "title"),
    ):
        with pytest.raises(InvalidInputError) as invalid:
            await read_json(_request(body, "application/json"), _Input)
        assert field in [f.field for f in invalid.value.fields], body


def test_decode_refuses_invalid_utf8() -> None:
    with pytest.raises(MalformedRequestError):
        decode_json_object(b'{"title":"\xff"}')


def test_refuses_what_the_database_cannot_hold() -> None:
    for raw in (b'{"title":"a\\u0000b"}', b'{"title":"\\ud800"}', b'{"a\\u0000":"x"}', b'{"x":["\\udfff"]}'):
        with pytest.raises(InvalidInputError):
            decode_json_object(raw)


def test_length_counts_characters_not_bytes() -> None:
    assert validate_input(_Input, {"title": "été"}).title == "été"  # three characters, five bytes
    with pytest.raises(InvalidInputError) as error:
        validate_input(_Input, {"title": "abcd"})
    assert error.value.fields[0].field == "title"


def test_media_type() -> None:
    assert media_type(" Application/JSON ; charset=utf-8") == "application/json"
    assert media_type(None) == ""


def test_a_number_too_long_for_python_is_refused() -> None:
    with pytest.raises(MalformedRequestError):
        decode_json_object(b'{"count":' + b"9" * 5000 + b"}")


def test_nesting_is_bounded() -> None:
    """A body nested deeper than 32 levels is bad_request, never a server error."""
    assert decode_json_object(b'{"a":' + b"[" * 20 + b"]" * 20 + b"}")["a"]
    for depth in (40, 970, 100_000):
        with pytest.raises(MalformedRequestError) as error:
            decode_json_object(b'{"a":' + b"[" * depth + b"]" * depth + b"}")
        assert error.value.code == "bad_request", depth


class _Loose(BaseModel):
    title: str


class _Open(InputModel):
    model_config = ConfigDict(extra="allow")

    title: str


def test_only_strict_input_models_are_read() -> None:
    """V5.1.2, V5.1.4: every input refuses unknown fields (mass assignment) and loose types."""
    for model in (_Loose, _Open):
        with pytest.raises(TypeError):
            validate_input(model, {"title": "a"})  # type: ignore[type-var]
    with pytest.raises(InvalidInputError) as invalid:
        validate_input(_Input, {"title": "a", "owner_id": "x"})
    assert [(f.field, f.message) for f in invalid.value.fields] == [("owner_id", "unknown field")]
    with pytest.raises(InvalidInputError) as loose:
        validate_input(_Input, {"title": "a", "count": "1"})
    assert [f.field for f in loose.value.fields] == ["count"]
