"""Users (AUT-4): registered at their first valid request.

Identified by the issuer and subject of their token. Minimal personal data
(PRV-1): no email, no name, no password (D4).

Revision ID: 0001
Revises:
"""

from typing import Final

from alembic import op

revision: Final = "0001"
down_revision: Final = None
branch_labels: Final = None
depends_on: Final = None

_UP: Final = (
    """
    CREATE TABLE users (
        id         uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
        issuer     text        NOT NULL,
        subject    text        NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT users_identity_key UNIQUE (issuer, subject)
    )
    """,
)
_DOWN: Final = ("DROP TABLE users",)


def upgrade() -> None:
    """Apply this revision, one statement at a time."""
    for statement in _UP:
        op.execute(statement)


def downgrade() -> None:
    """Revert this revision, one statement at a time."""
    for statement in _DOWN:
        op.execute(statement)
