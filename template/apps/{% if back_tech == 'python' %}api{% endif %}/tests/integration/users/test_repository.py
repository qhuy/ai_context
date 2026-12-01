"""Accounts on PostgreSQL: every query of the repository against the migrated schema."""

from app.platform.db import Pool, transaction
from app.users.repository import PostgresUserRepository


async def test_register_find_and_delete(pool: Pool) -> None:
    async with transaction(pool) as db:
        users = PostgresUserRepository(db)
        created = await users.register("https://i.test", "s1")
        assert (await users.register("https://i.test", "s1")).id == created.id
        assert (await users.register("https://other.test", "s1")).id != created.id
        await users.delete("https://i.test", "s1")
        await users.delete("https://i.test", "absent")
    assert await pool.fetchval("SELECT count(*) FROM users") == 1
