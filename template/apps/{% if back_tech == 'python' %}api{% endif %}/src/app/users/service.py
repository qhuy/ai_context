"""The account of the signed-in user (AUT-4).

Registered at its first valid request, identified by the issuer and subject of
its token, deleted with all its data on request. It stores no password (D4) and
no personal data beyond this key (PRV-1).
"""

import uuid
from dataclasses import dataclass
from datetime import datetime
from typing import Protocol

from app.platform.errors import FieldError, InvalidInputError


@dataclass(frozen=True, slots=True)
class User:
    """An account."""

    id: uuid.UUID
    issuer: str
    subject: str
    created_at: datetime


class UserRepository(Protocol):
    """Storage of accounts (implemented in repository.py)."""

    async def register(self, issuer: str, subject: str) -> User:
        """The account of the pair, created when absent."""

    async def delete(self, issuer: str, subject: str) -> None:
        """Delete the account of the pair and its data."""


def _identity(issuer: str, subject: str) -> None:
    if not issuer or not subject:
        raise InvalidInputError([FieldError("identity", "issuer and subject are required")])


class UserService:
    """The rules of accounts."""

    def __init__(self, repository: UserRepository) -> None:
        self._repository = repository

    async def register(self, issuer: str, subject: str) -> User:
        """The account of the caller, registered at its first valid request (key: issuer and subject)."""
        _identity(issuer, subject)
        return await self._repository.register(issuer, subject)

    async def delete(self, issuer: str, subject: str) -> None:
        """Remove the account of the caller and all its data (PRV-1)."""
        _identity(issuer, subject)
        await self._repository.delete(issuer, subject)

    async def owner_id(self, issuer: str, subject: str) -> uuid.UUID:
        """The account id of the caller, for the domains whose data belongs to an account."""
        return (await self.register(issuer, subject)).id
