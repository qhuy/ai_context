"""Example module notes (ARC-4, D8).

``make remove-example`` removes its code but keeps this revision as it is (a
merged migration is never changed); the last revision it adds drops the table.

Every note belongs to one user and goes with it (PRV-1: account deletion is
effective). The index serves the only list order (owner, created_at then id,
descending: keyset pagination, PRF-2).

Revision ID: 0003
Revises: 0002
"""

from typing import Final

from alembic import op

revision: Final = "0003"
down_revision: Final = "0002"
branch_labels: Final = None
depends_on: Final = None

_UP: Final = (
    """
    CREATE TABLE notes (
        id         uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_id   uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        title      text        NOT NULL CHECK (char_length(title) BETWEEN 1 AND 200),
        body       text        NOT NULL DEFAULT '' CHECK (char_length(body) <= 10000),
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
    )
    """,
    "CREATE INDEX notes_owner_created_id_idx ON notes (owner_id, created_at DESC, id DESC)",
)
_DOWN: Final = ("DROP TABLE notes",)


def upgrade() -> None:
    """Apply this revision, one statement at a time."""
    for statement in _UP:
        op.execute(statement)


def downgrade() -> None:
    """Revert this revision, one statement at a time."""
    for statement in _DOWN:
        op.execute(statement)
