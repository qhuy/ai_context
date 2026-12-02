"""Providers of the notes domain (``Depends``) and the port it consumes."""

import uuid
from typing import Final, Protocol

from app.notes.repository import PostgresNoteRepository
from app.notes.service import NoteService
from app.platform.db import RequestConnection
from app.platform.routing import Port


class OwnerDirectory(Protocol):
    """The account that owns the data of a caller (provided by the users domain, wired by create_app)."""

    async def owner_id(self, issuer: str, subject: str) -> uuid.UUID:
        """The account id of the pair, registered at its first request."""


OWNERS: Final = Port[OwnerDirectory]("notes.owners")


def note_service(connection: RequestConnection) -> NoteService:
    """The note service on the transaction of the request."""
    return NoteService(PostgresNoteRepository(connection))
