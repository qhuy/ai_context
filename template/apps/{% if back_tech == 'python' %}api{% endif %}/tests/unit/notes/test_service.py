"""Rules of the notes (ARC-4): one nominal case and one error case per operation, owner scoping."""

import uuid
from dataclasses import replace
from datetime import UTC, datetime, timedelta

import pytest

from app.notes.service import Note, NoteChange, NoteService
from app.platform.errors import InvalidInputError, NotFoundError
from app.platform.pagination import Cursor, PageRequest, parse_page


class MemoryNotes:
    """``NoteRepository`` in memory, scoped by owner, newest first."""

    def __init__(self) -> None:
        self.notes: dict[uuid.UUID, tuple[uuid.UUID, Note]] = {}
        self.calls = 0
        self.clock = datetime(2026, 1, 1, tzinfo=UTC)

    async def create(self, owner: uuid.UUID, title: str, body: str) -> Note:
        self.clock += timedelta(seconds=1)
        note = Note(uuid.uuid4(), title, body, self.clock, self.clock)
        self.notes[note.id] = (owner, note)
        return note

    async def get(self, owner: uuid.UUID, note_id: uuid.UUID) -> Note | None:
        found = self.notes.get(note_id)
        return found[1] if found and found[0] == owner else None

    async def list(self, owner: uuid.UUID, limit: int, after: Cursor | None) -> list[Note]:
        self.calls += 1
        mine = sorted(
            (n for o, n in self.notes.values() if o == owner), key=lambda n: (n.created_at, n.id), reverse=True
        )
        if after is not None:
            mine = [n for n in mine if (n.created_at, n.id) < (after.created_at, after.id)]
        return mine[:limit]

    async def update(self, owner: uuid.UUID, note_id: uuid.UUID, change: NoteChange) -> Note | None:
        note = await self.get(owner, note_id)
        if note is None:
            return None
        updated = replace(
            note, title=change.title or note.title, body=note.body if change.body is None else change.body
        )
        self.notes[note_id] = (owner, updated)
        return updated

    async def delete(self, owner: uuid.UUID, note_id: uuid.UUID) -> bool:
        if await self.get(owner, note_id) is None:
            return False
        del self.notes[note_id]
        return True


async def test_notes_are_scoped_by_owner() -> None:
    service = NoteService(MemoryNotes())
    alice, bob = uuid.uuid4(), uuid.uuid4()
    note = await service.create(alice, "title", "body")
    assert await service.get(alice, note.id) == note
    with pytest.raises(NotFoundError):
        await service.get(bob, note.id)
    with pytest.raises(NotFoundError):
        await service.update(bob, note.id, NoteChange(title="stolen"))
    with pytest.raises(NotFoundError):
        await service.delete(bob, note.id)
    assert (await service.update(alice, note.id, NoteChange(body=""))).body == ""
    await service.delete(alice, note.id)
    with pytest.raises(NotFoundError):
        await service.delete(alice, note.id)


async def test_list_walks_pages_in_one_read_each() -> None:
    repository = MemoryNotes()
    service = NoteService(repository)
    owner = uuid.uuid4()
    created = [await service.create(owner, f"n{i}", "") for i in range(5)]
    first = await service.list(owner, PageRequest(limit=2))
    assert [n.title for n in first.items] == ["n4", "n3"] and first.next_cursor
    second = await service.list(owner, parse_page([("limit", "2"), ("cursor", first.next_cursor)]))
    third = await service.list(owner, parse_page([("limit", "2"), ("cursor", second.next_cursor or "")]))
    assert [n.title for n in second.items + third.items] == ["n2", "n1", "n0"]
    assert third.next_cursor is None
    assert repository.calls == 3
    assert {n.id for n in created} == {n.id for n in first.items + second.items + third.items}


async def test_an_update_needs_a_field() -> None:
    service = NoteService(MemoryNotes())
    owner = uuid.uuid4()
    note = await service.create(owner, "t", "")
    with pytest.raises(InvalidInputError):
        await service.update(owner, note.id, NoteChange())
