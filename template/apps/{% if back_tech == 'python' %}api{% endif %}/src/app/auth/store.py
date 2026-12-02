"""Storage of the web sessions and of the sign-ins in progress (AUT-6, PRF-5).

Kept in PostgreSQL, so that a restart never closes a session nor loses a sign-in
in progress. The browser only holds random values; the database only holds their
SHA-256 hashes. The refresh token of the identity provider never leaves the
server. Each operation runs in its own transaction, outside the transaction of
the request: a request that fails afterwards never rolls a token rotation back.
"""

from collections.abc import Awaitable, Callable
from dataclasses import dataclass
from datetime import datetime
from typing import Final, Protocol

import asyncpg

from app.auth.identity import Identity
from app.platform.db import Pool, transaction

_SAVE_LOGIN: Final = "INSERT INTO login_requests (state_hash, code_verifier, nonce, expires_at) VALUES ($1, $2, $3, $4)"
_PURGE_LOGINS: Final = "DELETE FROM login_requests WHERE expires_at < now()"
# A sign-in state is used once: it is deleted as it is read.
_TAKE_LOGIN: Final = (
    "DELETE FROM login_requests WHERE state_hash = $1 AND expires_at > now() RETURNING code_verifier, nonce"
)
_PURGE_SESSIONS: Final = "DELETE FROM web_sessions WHERE expires_at < now()"
_CREATE_SESSION: Final = (
    "INSERT INTO web_sessions (id_hash, csrf_token, issuer, subject, roles, refresh_token, access_expires_at,"
    " expires_at, last_seen_at) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)"
)
_GET_SESSION: Final = (
    "SELECT id_hash, csrf_token, issuer, subject, roles, refresh_token, access_expires_at, expires_at, last_seen_at"
    " FROM web_sessions WHERE id_hash = $1"
)
# Taken before a refresh or a sign-out: concurrent requests of one session
# never spend its refresh token twice.
_LOCK_SESSION: Final = (
    "SELECT id_hash, csrf_token, issuer, subject, roles, refresh_token, access_expires_at, expires_at, last_seen_at"
    " FROM web_sessions WHERE id_hash = $1 AND expires_at > now() FOR UPDATE"
)
_UPDATE_TOKENS: Final = (
    "UPDATE web_sessions SET roles = $2, refresh_token = $3, access_expires_at = $4 WHERE id_hash = $1"
)
# GREATEST keeps concurrent requests from moving the last activity back.
_TOUCH_SESSION: Final = "UPDATE web_sessions SET last_seen_at = GREATEST(last_seen_at, $2) WHERE id_hash = $1"
_DELETE_SESSION: Final = "DELETE FROM web_sessions WHERE id_hash = $1"


@dataclass(frozen=True, slots=True)
class LoginRequest:
    """A sign-in in progress, keyed by the hash of its state."""

    code_verifier: str
    nonce: str


@dataclass(frozen=True, slots=True)
class Session:
    """A web session, keyed by the hash of its cookie value."""

    id_hash: bytes
    csrf_token: str
    identity: Identity
    refresh_token: str
    access_expires: datetime
    expires: datetime  # absolute end of the session
    last_seen: datetime  # last activity (idle lifetime)


type SessionChange = Callable[[Session], Awaitable[Session | None]]


class SessionStore(Protocol):
    """Storage of sessions and sign-ins in progress (declared by its consumer, ``WebSessions``)."""

    async def save_login(self, state_hash: bytes, login: LoginRequest, expires: datetime) -> None:
        """Keep a sign-in in progress."""

    async def take_login(self, state_hash: bytes) -> LoginRequest | None:
        """Read and delete a sign-in in progress (None: unknown or expired)."""

    async def create_session(self, session: Session) -> None:
        """Keep a new session."""

    async def session(self, id_hash: bytes) -> Session | None:
        """A session, expired or not (the caller decides)."""

    async def change_session(self, id_hash: bytes, change: SessionChange) -> Session | None:
        """Run ``change`` on the locked session and keep its result; None (ended) deletes it."""

    async def touch_session(self, id_hash: bytes, at: datetime) -> None:
        """Record the last activity of a session."""

    async def delete_session(self, id_hash: bytes) -> None:
        """Delete a session."""


def _session(row: asyncpg.Record) -> Session:
    return Session(
        id_hash=bytes(row["id_hash"]),
        csrf_token=row["csrf_token"],
        identity=Identity(issuer=row["issuer"], subject=row["subject"], roles=tuple(row["roles"]), via_session=True),
        refresh_token=row["refresh_token"],
        access_expires=row["access_expires_at"],
        expires=row["expires_at"],
        last_seen=row["last_seen_at"],
    )


class PostgresSessionStore:
    """``SessionStore`` on PostgreSQL."""

    def __init__(self, pool: Pool) -> None:
        self._pool = pool

    async def save_login(self, state_hash: bytes, login: LoginRequest, expires: datetime) -> None:
        """Keep a sign-in in progress, after removing the expired ones."""
        async with transaction(self._pool) as db:
            await db.execute(_PURGE_LOGINS)
            await db.execute(_SAVE_LOGIN, state_hash, login.code_verifier, login.nonce, expires)

    async def take_login(self, state_hash: bytes) -> LoginRequest | None:
        """Read and delete a sign-in in progress."""
        async with transaction(self._pool) as db:
            row = await db.fetchrow(_TAKE_LOGIN, state_hash)
        return LoginRequest(code_verifier=row["code_verifier"], nonce=row["nonce"]) if row else None

    async def create_session(self, session: Session) -> None:
        """Keep a new session, after removing the expired ones."""
        s = session
        async with transaction(self._pool) as db:
            await db.execute(_PURGE_SESSIONS)
            await db.execute(
                _CREATE_SESSION,
                s.id_hash,
                s.csrf_token,
                s.identity.issuer,
                s.identity.subject,
                list(s.identity.roles),
                s.refresh_token,
                s.access_expires,
                s.expires,
                s.last_seen,
            )

    async def session(self, id_hash: bytes) -> Session | None:
        """A session, expired or not."""
        async with transaction(self._pool) as db:
            row = await db.fetchrow(_GET_SESSION, id_hash)
        return _session(row) if row else None

    async def change_session(self, id_hash: bytes, change: SessionChange) -> Session | None:
        """Lock the session row for the time of ``change`` (concurrent requests wait)."""
        async with transaction(self._pool) as db:
            row = await db.fetchrow(_LOCK_SESSION, id_hash)
            if row is None:
                return None
            changed = await change(_session(row))
            if changed is None:
                await db.execute(_DELETE_SESSION, id_hash)
                return None
            await db.execute(
                _UPDATE_TOKENS, id_hash, list(changed.identity.roles), changed.refresh_token, changed.access_expires
            )
            return changed

    async def touch_session(self, id_hash: bytes, at: datetime) -> None:
        """Record the last activity of a session."""
        async with transaction(self._pool) as db:
            await db.execute(_TOUCH_SESSION, id_hash, at)

    async def delete_session(self, id_hash: bytes) -> None:
        """Delete a session (sign-out, end of life)."""
        async with transaction(self._pool) as db:
            await db.execute(_DELETE_SESSION, id_hash)
