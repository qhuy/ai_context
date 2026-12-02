"""The example module of the starter code (D8, ARC-4): the rules of notes.

The model of a domain that crosses every layer (router.py -> service.py ->
repository.py), scoped to its owner: another owner's note is never read,
changed or deleted. ``make remove-example`` removes it; the README explains how
to copy it into a new domain.
"""

import uuid
from dataclasses import dataclass
from datetime import datetime
from typing import Protocol

from app.platform.errors import FieldError, InvalidInputError, NotFoundError
from app.platform.pagination import Cursor, PageRequest, cut_page


@dataclass(frozen=True, slots=True)
class Note:
    """A note of the domain."""

    id: uuid.UUID
    title: str
    body: str
    created_at: datetime
    updated_at: datetime


@dataclass(frozen=True, slots=True)
class NoteChange:
    """The fields to change; None leaves a field as it is."""

    title: str | None = None
    body: str | None = None


@dataclass(frozen=True, slots=True)
class NotePage:
    """One page of notes and the cursor of the next one."""

    items: list[Note]
    next_cursor: str | None


class NoteRepository(Protocol):
    """Storage of notes, always scoped by owner (implemented in repository.py)."""

    async def create(self, owner: uuid.UUID, title: str, body: str) -> Note:
        """Store a new note."""

    async def get(self, owner: uuid.UUID, note_id: uuid.UUID) -> Note | None:
        """A note of ``owner``."""

    async def list(self, owner: uuid.UUID, limit: int, after: Cursor | None) -> list[Note]:
        """At most ``limit`` notes of ``owner`` after ``after``, newest first, in one query."""

    async def update(self, owner: uuid.UUID, note_id: uuid.UUID, change: NoteChange) -> Note | None:
        """Change a note of ``owner``."""

    async def delete(self, owner: uuid.UUID, note_id: uuid.UUID) -> bool:
        """Delete a note of ``owner``; whether it existed."""


class NoteService:
    """The rules of notes."""

    def __init__(self, repository: NoteRepository) -> None:
        self._repository = repository

    async def create(self, owner: uuid.UUID, title: str, body: str) -> Note:
        """Add a note of ``owner``."""
        return await self._repository.create(owner, title, body)

    async def get(self, owner: uuid.UUID, note_id: uuid.UUID) -> Note:
        """A note of ``owner``; another owner's note is not found."""
        note = await self._repository.get(owner, note_id)
        if note is None:
            raise NotFoundError
        return note

    async def list(self, owner: uuid.UUID, page: PageRequest) -> NotePage:
        """One page of the notes of ``owner``, newest first."""
        rows = await self._repository.list(owner, page.limit + 1, page.after)
        items, next_cursor = cut_page(rows, page.limit, lambda n: Cursor(created_at=n.created_at, id=n.id))
        return NotePage(items=items, next_cursor=next_cursor)

    async def update(self, owner: uuid.UUID, note_id: uuid.UUID, change: NoteChange) -> Note:
        """Change at least one field of a note of ``owner``."""
        if change.title is None and change.body is None:
            raise InvalidInputError([FieldError("", "at least one of title and body")])
        note = await self._repository.update(owner, note_id, change)
        if note is None:
            raise NotFoundError
        return note

    async def delete(self, owner: uuid.UUID, note_id: uuid.UUID) -> None:
        """Remove a note of ``owner``."""
        if not await self._repository.delete(owner, note_id):
            raise NotFoundError
