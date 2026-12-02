"""Routes of the contract: deny by default, 404 and 405 in the single format, declared query only (AUT-2, SEC-1)."""

import json
from pathlib import Path

import pytest
from fastapi import FastAPI

from app.platform.routing import Port, served_routes, verify_routes, write_inventory
from tests.conftest import running, settings_for


async def test_routing() -> None:
    """404 and 405 (with Allow) in the problem format, before any authentication; no HEAD, no trailing slash."""
    async with running(settings_for()) as api:
        missing = await api.client.get("/v1/nothing")
        trailing = await api.client.get("/v1/me/")
        case = await api.client.get("/V1/me")
        wrong = await api.client.put("/v1/me")
        head = await api.client.head("/healthz")
        anonymous = await api.client.get("/v1/me")
    assert [missing.status_code, trailing.status_code, case.status_code] == [404, 404, 404]
    assert missing.json()["code"] == "not_found"
    assert wrong.status_code == 405 and wrong.json()["code"] == "method_not_allowed"
    assert wrong.headers["allow"] == "DELETE, GET"
    assert head.status_code == 405 and head.headers["allow"] == "GET"
    assert anonymous.status_code == 401 and anonymous.headers["www-authenticate"].startswith("Bearer")


async def test_router_refuses_undeclared_query_parameters() -> None:
    async with running(settings_for()) as api:
        unknown = await api.client.get("/healthz", params={"debug": "1"})
        login = await api.client.get("/auth/login", params={"next": "/x"})
        repeated = await api.client.get("/auth/callback?state=a&state=b&code=c")
    assert [unknown.status_code, login.status_code, repeated.status_code] == [400, 400, 400]
    assert unknown.json()["code"] == "bad_request"


async def test_registration_refuses_mistakes(tmp_path: Path) -> None:
    """A route registered twice, or a port that create_app does not wire, stop the start."""
    async with running(settings_for()) as api:
        served = served_routes(api.app)
        file = tmp_path / "routes.jsonl"
        write_inventory(api.app, str(file))
        lines = [json.loads(line) for line in file.read_text().splitlines()]
        assert {(r["method"], r["path"]) for r in lines} == {(m, p) for m, p, _ in served}
        assert ("GET", "/v1/me", "user") in served
        api.app.router.routes.append(api.app.router.routes[0])
        with pytest.raises(RuntimeError, match="registered twice"):
            verify_routes(api.app)
    bare = FastAPI(openapi_url=None, docs_url=None, redoc_url=None)
    port = Port[object]("test.port")
    with pytest.raises(RuntimeError, match="not wired"):
        port()

    async def needs(value: object = None) -> None:
        return None

    from fastapi import APIRouter, Depends  # noqa: PLC0415

    from app.platform.routing import PUBLIC, add_route  # noqa: PLC0415

    router = APIRouter()

    async def endpoint(dependency: object = Depends(port)) -> None:
        return None

    add_route(router, "GET", "/x", endpoint, access=PUBLIC)
    bare.include_router(router)
    with pytest.raises(RuntimeError, match=r"port test\.port used by /x is not wired"):
        verify_routes(bare)
