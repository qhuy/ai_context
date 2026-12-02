"""Notes on PostgreSQL: every query of the repository against the migrated schema (PRF-2)."""

import uuid

from app.notes.repository import PostgresNoteRepository
from app.notes.service import NoteChange
from app.platform.db import Pool, transaction
from app.platform.pagination import Cursor


async def test_every_query_of_the_repository(pool: Pool) -> None:
    async with transaction(pool) as db:
        owner = await db.fetchval("INSERT INTO users (issuer, subject) VALUES ('https://i.test', 's') RETURNING id")
        notes = PostgresNoteRepository(db)
        first = await notes.create(owner, "a", "")
        second = await notes.create(owner, "b", "x")
        assert await notes.get(owner, first.id) == first
        assert await notes.get(uuid.uuid4(), first.id) is None
        listed = await notes.list(owner, 10, None)
        assert {n.id for n in listed} == {first.id, second.id}
        assert (listed[0].created_at, listed[0].id) > (listed[1].created_at, listed[1].id)
        after = await notes.list(owner, 10, Cursor(created_at=listed[0].created_at, id=listed[0].id))
        assert [n.id for n in after] == [listed[1].id]
        changed = await notes.update(owner, first.id, NoteChange(title="c"))
        assert changed is not None and changed.title == "c" and changed.body == ""
        assert await notes.update(uuid.uuid4(), first.id, NoteChange(title="x")) is None
        assert await notes.delete(owner, first.id) is True
        assert await notes.delete(owner, first.id) is False


async def test_list_has_its_index(pool: Pool) -> None:
    """The list order is served by notes_owner_created_id_idx (owner, created_at DESC, id DESC)."""
    definition = await pool.fetchval(
        "SELECT pg_get_indexdef(i.indexrelid) FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid"
        " WHERE i.indrelid = 'notes'::regclass AND c.relname = 'notes_owner_created_id_idx'"
    )
    assert definition is not None and "(owner_id, created_at DESC, id DESC)" in definition
