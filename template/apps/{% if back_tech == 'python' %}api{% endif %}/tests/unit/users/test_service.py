"""Rules of accounts (AUT-4): one nominal case and one error case per operation."""

import uuid
from datetime import UTC, datetime

import pytest

from app.platform.errors import InvalidInputError
from app.users.service import User, UserService


class MemoryUsers:
    """``UserRepository`` in memory."""

    def __init__(self) -> None:
        self.users: dict[tuple[str, str], User] = {}

    async def register(self, issuer: str, subject: str) -> User:
        return self.users.setdefault((issuer, subject), User(uuid.uuid4(), issuer, subject, datetime.now(UTC)))

    async def delete(self, issuer: str, subject: str) -> None:
        self.users.pop((issuer, subject), None)


async def test_register_is_keyed_by_issuer_and_subject() -> None:
    service = UserService(MemoryUsers())
    first = await service.register("https://a.test", "sub")
    assert await service.register("https://a.test", "sub") == first
    assert (await service.register("https://b.test", "sub")).id != first.id  # another issuer: another user
    assert await service.owner_id("https://a.test", "sub") == first.id


async def test_delete_removes_the_account() -> None:
    repository = MemoryUsers()
    service = UserService(repository)
    await service.register("https://a.test", "sub")
    await service.delete("https://a.test", "sub")
    assert repository.users == {}


@pytest.mark.parametrize(("issuer", "subject"), [("", "sub"), ("https://a.test", "")])
async def test_an_identity_without_issuer_or_subject_is_refused(issuer: str, subject: str) -> None:
    service = UserService(MemoryUsers())
    with pytest.raises(InvalidInputError):
        await service.register(issuer, subject)
    with pytest.raises(InvalidInputError):
        await service.delete(issuer, subject)
