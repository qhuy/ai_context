"""Liveness and readiness probes (OBS-1): liveness never depends on the database; readiness does."""

from typing import Literal

from fastapi import APIRouter
from pydantic import BaseModel
from starlette.requests import Request

from app.platform.db import ping
from app.platform.errors import UNAVAILABLE, ProblemError
from app.platform.routing import PUBLIC, add_route


class Health(BaseModel):
    """The Health schema of the contract."""

    status: Literal["ok"] = "ok"


async def healthz() -> Health:
    """The process answers."""
    return Health()


async def readyz(request: Request) -> Health:
    """The process answers and its database too; 503 ``unavailable`` otherwise."""
    if not await ping(request.state.pool):
        raise ProblemError(UNAVAILABLE)
    return Health()


def build_router() -> APIRouter:
    """The probes, public and rate limited like the other public routes."""
    router = APIRouter()
    add_route(router, "GET", "/healthz", healthz, access=PUBLIC, limit="public", response_model=Health)
    add_route(router, "GET", "/readyz", readyz, access=PUBLIC, limit="public", response_model=Health)
    return router
