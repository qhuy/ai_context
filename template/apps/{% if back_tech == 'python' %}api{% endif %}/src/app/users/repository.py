"""Accounts on PostgreSQL (asyncpg, parameterised SQL only, SEC-2)."""

from typing import Final

import asyncpg
from asyncpg.pool import PoolConnectionProxy

from app.users.service import User

# The connection of the request, in its transaction (opened by app.platform.db).
type Connection = PoolConnectionProxy[asyncpg.Record]

# Registers the caller at its first valid request; returns the account of the
# pair whether it was just created or already there.
_REGISTER: Final = """
WITH inserted AS (
    INSERT INTO users (issuer, subject) VALUES ($1, $2)
    ON CONFLICT (issuer, subject) DO NOTHING
    RETURNING id, created_at
)
SELECT id, created_at FROM inserted
UNION ALL
SELECT id, created_at FROM users WHERE issuer = $1 AND subject = $2
LIMIT 1
"""
# A concurrent first request inserted the account after this statement began:
# a new statement sees it.
_FIND: Final = "SELECT id, created_at FROM users WHERE issuer = $1 AND subject = $2"
# The notes of the account go with it (foreign key ON DELETE CASCADE).
_DELETE: Final = "DELETE FROM users WHERE issuer = $1 AND subject = $2"


class PostgresUserRepository:
    """``UserRepository`` on the connection of the request."""

    def __init__(self, connection: Connection) -> None:
        self._db = connection

    async def register(self, issuer: str, subject: str) -> User:
        """The account of the pair, created when absent."""
        row = await self._db.fetchrow(_REGISTER, issuer, subject) or await self._db.fetchrow(_FIND, issuer, subject)
        if row is None:
            msg = "account neither created nor found"
            raise RuntimeError(msg)
        return User(id=row["id"], issuer=issuer, subject=subject, created_at=row["created_at"])

    async def delete(self, issuer: str, subject: str) -> None:
        """Delete the account of the pair and its data."""
        await self._db.execute(_DELETE, issuer, subject)
