"""Providers of the users domain (``Depends``), and the ports it fills for other domains."""

import uuid
from typing import Annotated

from fastapi import Depends

from app.auth.identity import Identity
from app.platform.db import RequestConnection
from app.users.repository import PostgresUserRepository
from app.users.schemas import UserRead
from app.users.service import User, UserService


def user_service(connection: RequestConnection) -> UserService:
    """The account service on the transaction of the request."""
    return UserService(PostgresUserRepository(connection))


def user_read(user: User, identity: Identity) -> UserRead:
    """The User of the contract: the account and the roles of the token."""
    return UserRead(
        id=user.id, issuer=user.issuer, subject=user.subject, roles=list(identity.roles), created_at=user.created_at
    )


class _Accounts:
    """``app.auth.dependencies.AccountDirectory``: the account shown by GET /auth/session."""

    def __init__(self, service: UserService) -> None:
        self._service = service

    async def profile(self, identity: Identity) -> dict[str, object]:
        user = await self._service.register(identity.issuer, identity.subject)
        return user_read(user, identity).model_dump(mode="json", by_alias=True)


def account_directory(service: Annotated[UserService, Depends(user_service)]) -> _Accounts:
    """Provider of the accounts port of ``app.auth`` (wired by create_app)."""
    return _Accounts(service)


class Owners:
    """The account id that owns the data of a caller: the port of every domain whose data belongs to an account."""

    def __init__(self, service: UserService) -> None:
        self._service = service

    async def owner_id(self, issuer: str, subject: str) -> uuid.UUID:
        """The account id of the pair, registered at its first request."""
        return await self._service.owner_id(issuer, subject)


def owner_directory(service: Annotated[UserService, Depends(user_service)]) -> Owners:
    """Provider of the owners port of the domains (wired by create_app)."""
    return Owners(service)
