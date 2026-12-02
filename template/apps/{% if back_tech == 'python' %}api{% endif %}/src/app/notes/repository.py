"""Notes on PostgreSQL (asyncpg, parameterised SQL only, SEC-2).

Every query is scoped by ``owner_id`` (AUT-3). The list reads one page in one
query on ``notes_owner_created_id_idx`` (keyset pagination, PRF-2).
"""

import uuid
from typing import Final

import asyncpg
from asyncpg.pool import PoolConnectionProxy

from app.notes.service import Note, NoteChange
from app.platform.pagination import Cursor

# The connection of the request, in its transaction (opened by app.platform.db).
type Connection = PoolConnectionProxy[asyncpg.Record]

# One clause per line: a copy of this domain under a longer name stays within the
# line length (MOD-1).
_CREATE: Final = """
    INSERT INTO notes (owner_id, title, body)
    VALUES ($1, $2, $3)
    RETURNING id, title, body, created_at, updated_at
"""
_GET: Final = """
    SELECT id, title, body, created_at, updated_at
    FROM notes
    WHERE id = $1 AND owner_id = $2
"""
_LIST_FIRST: Final = """
    SELECT id, title, body, created_at, updated_at
    FROM notes
    WHERE owner_id = $1
    ORDER BY created_at DESC, id DESC
    LIMIT $2
"""
_LIST_AFTER: Final = """
    SELECT id, title, body, created_at, updated_at
    FROM notes
    WHERE owner_id = $1 AND (created_at, id) < ($3::timestamptz, $4::uuid)
    ORDER BY created_at DESC, id DESC
    LIMIT $2
"""
_UPDATE: Final = """
    UPDATE notes
    SET title = COALESCE($3, title), body = COALESCE($4, body), updated_at = now()
    WHERE id = $1 AND owner_id = $2
    RETURNING id, title, body, created_at, updated_at
"""
_DELETE: Final = "DELETE FROM notes WHERE id = $1 AND owner_id = $2"


def _note(row: asyncpg.Record) -> Note:
    return Note(
        id=row["id"], title=row["title"], body=row["body"], created_at=row["created_at"], updated_at=row["updated_at"]
    )


class PostgresNoteRepository:
    """``NoteRepository`` on the connection of the request."""

    def __init__(self, connection: Connection) -> None:
        self._db = connection

    async def create(self, owner: uuid.UUID, title: str, body: str) -> Note:
        """Store a new note."""
        row = await self._db.fetchrow(_CREATE, owner, title, body)
        if row is None:
            msg = "insert returned no row"
            raise RuntimeError(msg)
        return _note(row)

    async def get(self, owner: uuid.UUID, note_id: uuid.UUID) -> Note | None:
        """A note of ``owner``."""
        row = await self._db.fetchrow(_GET, note_id, owner)
        return _note(row) if row else None

    async def list(self, owner: uuid.UUID, limit: int, after: Cursor | None) -> list[Note]:
        """At most ``limit`` notes of ``owner`` after ``after``."""
        if after is None:
            rows = await self._db.fetch(_LIST_FIRST, owner, limit)
        else:
            rows = await self._db.fetch(_LIST_AFTER, owner, limit, after.created_at, after.id)
        return [_note(row) for row in rows]

    async def update(self, owner: uuid.UUID, note_id: uuid.UUID, change: NoteChange) -> Note | None:
        """Change a note of ``owner``."""
        row = await self._db.fetchrow(_UPDATE, note_id, owner, change.title, change.body)
        return _note(row) if row else None

    async def delete(self, owner: uuid.UUID, note_id: uuid.UUID) -> bool:
        """Delete a note of ``owner``."""
        status: str = await self._db.execute(_DELETE, note_id, owner)
        return status != "DELETE 0"
