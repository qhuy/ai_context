"""Alembic environment of the back (DAT-1): online migrations on PostgreSQL only.

The revisions are hand-written SQL (asyncpg direct, no metadata to compare), run
in order, one transaction each, under an advisory lock (two deployments never
migrate at once). DATABASE_URL and LOG_LEVEL come from the environment, checked
like the API does; the outcome is one JSON event (``migrations applied`` with the
count and the versions, or ``migrations failed``), never a trace.
"""

import asyncio
import os
from collections.abc import Collection, Mapping
from typing import Any, Final

import asyncpg
from alembic import context
from alembic.runtime.migration import MigrationContext, MigrationInfo
from sqlalchemy import pool
from sqlalchemy.engine import Connection
from sqlalchemy.ext.asyncio import create_async_engine

from app.platform.config import ConfigurationError, load_migration_settings
from app.platform.logging import configure_logging

_LOCK: Final = "SELECT pg_advisory_lock(7428035114)"


def _run(connection: Connection, applied: list[str]) -> None:
    connection.exec_driver_sql(_LOCK)
    connection.commit()

    def record(ctx: MigrationContext, step: MigrationInfo, heads: Collection[Any], run_args: Mapping[str, Any]) -> None:
        if step.is_upgrade:
            applied.append(str(step.up_revision_id))

    context.configure(
        connection=connection, target_metadata=None, transaction_per_migration=True, on_version_apply=record
    )
    with context.begin_transaction():
        context.run_migrations()


async def _migrate(dsn: str) -> list[str]:
    engine = create_async_engine(
        "postgresql+asyncpg://", async_creator=lambda: asyncpg.connect(dsn, timeout=5), poolclass=pool.NullPool
    )
    applied: list[str] = []
    try:
        async with engine.connect() as connection:
            await connection.run_sync(_run, applied)
    finally:
        await engine.dispose()
    return applied


def _main() -> None:
    shared = context.config.attributes.get("connection")
    if shared is not None:  # a caller that holds the connection (the tests): Alembic's documented recipe
        _run(shared, [])
        return
    if context.is_offline_mode():
        msg = "offline migrations (--sql) are not supported: run them against the database"
        raise SystemExit(msg)
    try:
        settings = load_migration_settings(os.environ)
    except ConfigurationError as err:
        configure_logging("info").error("migrations failed", extra={"error": str(err)})
        raise SystemExit(1) from None
    log = configure_logging(settings.log_level)
    try:
        applied = asyncio.run(_migrate(settings.database_url.get_secret_value()))
    except Exception as err:
        # The message of a migration error names a statement or the database,
        # never a value of a request.
        log.error("migrations failed", extra={"error": str(err)}, exc_info=err)
        raise SystemExit(1) from None
    log.info("migrations applied", extra={"count": len(applied), "versions": applied})


_main()
