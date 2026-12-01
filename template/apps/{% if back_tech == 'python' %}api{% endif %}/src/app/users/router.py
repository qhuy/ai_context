"""Routes of the account: ``GET /v1/me`` and ``DELETE /v1/me`` (role ``user``)."""

from typing import Annotated, Final

from fastapi import APIRouter, Depends
from starlette.responses import Response

from app.auth.dependencies import requires
from app.auth.identity import Identity
from app.platform.routing import add_route
from app.users.dependencies import user_read, user_service
from app.users.schemas import UserRead
from app.users.service import UserService

_USER: Final = requires("user")


async def get_me(
    identity: Annotated[Identity, Depends(_USER)], service: Annotated[UserService, Depends(user_service)]
) -> UserRead:
    """The signed-in user, registered at its first valid request."""
    return user_read(await service.register(identity.issuer, identity.subject), identity)


async def delete_me(
    identity: Annotated[Identity, Depends(_USER)], service: Annotated[UserService, Depends(user_service)]
) -> Response:
    """Delete the account of the signed-in user and all its data."""
    await service.delete(identity.issuer, identity.subject)
    return Response(status_code=204)


def build_router() -> APIRouter:
    """The routes of the account."""
    router = APIRouter()
    add_route(router, "GET", "/v1/me", get_me, access=_USER, response_model=UserRead)
    add_route(router, "DELETE", "/v1/me", delete_me, access=_USER, status_code=204)
    return router
