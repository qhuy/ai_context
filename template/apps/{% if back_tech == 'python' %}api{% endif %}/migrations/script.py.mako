"""${message}

Revision ID: ${up_revision}
Revises: ${down_revision | comma,n}
"""

from typing import Final

from alembic import op

revision: Final = ${repr(up_revision)}
down_revision: Final = ${repr(down_revision)}
branch_labels: Final = ${repr(branch_labels)}
depends_on: Final = ${repr(depends_on)}

# Hand-written SQL (asyncpg direct), one statement per item: never generated,
# never changed once merged.
_UP: Final = ()
_DOWN: Final = ()


def upgrade() -> None:
    """Apply this revision, one statement at a time."""
    for statement in _UP:
        op.execute(statement)


def downgrade() -> None:
    """Revert this revision, one statement at a time."""
    for statement in _DOWN:
        op.execute(statement)
