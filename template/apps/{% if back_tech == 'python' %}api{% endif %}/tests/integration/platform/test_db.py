"""Migrations and the single transaction on a real PostgreSQL (DAT-1, DAT-2, REU-1)."""

import asyncio
import secrets
from collections.abc import AsyncIterator

import asyncpg
import pytest

from app.platform.db import Pool, open_pool, ping, transaction
from app.platform.errors import UnavailableError
from tests.conftest import API_ROOT, migrate

TABLES = "SELECT array_agg(tablename::text ORDER BY tablename) FROM pg_tables WHERE schemaname = $1"


@pytest.fixture
async def empty_schema(database_url: str) -> AsyncIterator[str]:
    name = "m_" + secrets.token_hex(6)
    conn = await asyncpg.connect(database_url)
    await conn.execute(f'CREATE SCHEMA "{name}"')
    try:
        yield name
    finally:
        await conn.execute(f'DROP SCHEMA "{name}" CASCADE')
        await conn.close()


async def test_migrations_are_versioned_and_replayable(database_url: str, empty_schema: str) -> None:
    """Up on an empty schema, up again (nothing to do), down to nothing, up again."""
    conn = await asyncpg.connect(database_url)
    try:
        await asyncio.to_thread(migrate, database_url, empty_schema, ("upgrade", "head"))
        once = await conn.fetchval(TABLES, empty_schema)
        await asyncio.to_thread(migrate, database_url, empty_schema, ("upgrade", "head"))
        assert await conn.fetchval(TABLES, empty_schema) == once
        head = max(p.name.split("_")[0] for p in (API_ROOT / "migrations" / "versions").glob("*.py"))
        version = f'SELECT version_num FROM "{empty_schema}".alembic_version'  # noqa: S608 — hex digits only
        assert await conn.fetchval(version) == head
        await asyncio.to_thread(migrate, database_url, empty_schema, ("downgrade", "base"))
        assert await conn.fetchval(TABLES, empty_schema) == ["alembic_version"]
        await asyncio.to_thread(migrate, database_url, empty_schema, ("upgrade", "head"))
        assert await conn.fetchval(TABLES, empty_schema) == once
    finally:
        await conn.close()
    assert {"users", "web_sessions", "login_requests", "alembic_version"} <= set(once)


async def _write_then_fail(pool: Pool) -> None:
    async with transaction(pool) as db:
        await db.execute("INSERT INTO users (issuer, subject) VALUES ($1, $2)", "https://i.test", "dropped")
        msg = "after the write"
        raise RuntimeError(msg)


async def test_one_transaction_commits_or_rolls_back(database_url: str, schema: str) -> None:
    pool = await open_pool(database_url, server_settings={"search_path": schema})
    try:
        async with transaction(pool) as db:
            await db.execute("INSERT INTO users (issuer, subject) VALUES ($1, $2)", "https://i.test", "kept")
        with pytest.raises(RuntimeError, match="after the write"):
            await _write_then_fail(pool)
        subjects = await pool.fetchval("SELECT array_agg(subject ORDER BY subject) FROM users")
        assert subjects == ["kept"]
        assert await ping(pool)
    finally:
        await pool.close()


async def test_an_unreachable_database_is_unavailable() -> None:
    pool = await open_pool("postgres://app:pw@127.0.0.1:1/app")  # opens nothing: the back starts anyway
    try:
        assert not await ping(pool)
        with pytest.raises(UnavailableError):
            async with transaction(pool) as db:
                await db.execute("SELECT 1")
    finally:
        await pool.close()
