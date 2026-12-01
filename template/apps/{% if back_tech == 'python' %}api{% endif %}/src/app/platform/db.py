"""PostgreSQL of the back: the pool, the single transaction helper, the driver errors.

One request = one transaction, opened and committed here only (tech-python.md,
REU-1): routes receive it through ``Depends(request_transaction)``, the session
store of ``app.auth`` through ``transaction``. A database that cannot be reached
becomes ``UnavailableError`` (503), never a trace.
"""

import asyncio
from collections.abc import AsyncIterator, Mapping
from contextlib import asynccontextmanager
from typing import Annotated, Final, Protocol

import asyncpg
from fastapi import Depends
from starlette.requests import Request

from app.platform.errors import UnavailableError

type Pool = asyncpg.Pool[asyncpg.Record]


class ConnectionInit(Protocol):
    """Run on each new connection of the pool (the tests count queries with it)."""

    async def __call__(self, connection: asyncpg.Connection[asyncpg.Record], /) -> None:
        """Prepare ``connection``."""


type Connection = asyncpg.pool.PoolConnectionProxy[asyncpg.Record]

_UNREACHABLE: Final = (
    OSError,
    TimeoutError,
    asyncpg.PostgresConnectionError,
    asyncpg.ConnectionDoesNotExistError,
    asyncpg.CannotConnectNowError,
    asyncpg.TooManyConnectionsError,
)


async def open_pool(
    dsn: str,
    *,
    max_size: int = 10,
    server_settings: Mapping[str, str] | None = None,
    init: ConnectionInit | None = None,
) -> Pool:
    """A bounded pool that opens no connection yet: the back starts even when the database is down."""
    return await asyncpg.create_pool(
        dsn,
        min_size=0,
        max_size=max_size,
        max_inactive_connection_lifetime=300.0,
        timeout=3.0,
        command_timeout=15.0,
        server_settings={"application_name": "api", **(server_settings or {})},
        init=init,
    )


async def ping(pool: Pool) -> bool:
    """Whether the database answers within one second."""
    try:
        async with asyncio.timeout(1.0):
            answer = await pool.fetchval("SELECT 1")
    except (*_UNREACHABLE, asyncpg.PostgresError):
        return False
    return bool(answer == 1)


@asynccontextmanager
async def transaction(pool: Pool) -> AsyncIterator[Connection]:
    """A connection in a transaction: committed when the block ends, rolled back on error.

    The only way the back opens a transaction.
    """
    try:
        async with pool.acquire() as connection, connection.transaction():
            yield connection
    except _UNREACHABLE as err:
        raise UnavailableError("database unreachable") from err


async def request_transaction(request: Request) -> AsyncIterator[Connection]:
    """The transaction of the current request (``Depends``, scope ``function``: committed before the answer)."""
    async with transaction(request.state.pool) as connection:
        yield connection


type RequestConnection = Annotated[Connection, Depends(request_transaction, scope="function")]
