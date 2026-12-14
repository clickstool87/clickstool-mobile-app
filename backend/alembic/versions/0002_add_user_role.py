"""add default user role

Revision ID: 0002_add_user_role
Revises: 0001_initial
"""
from alembic import op
import sqlalchemy as sa


revision = "0002_add_user_role"
down_revision = "0001_initial"
branch_labels = None
depends_on = None


def upgrade() -> None:
    inspector = sa.inspect(op.get_bind())
    if not any(column["name"] == "role" for column in inspector.get_columns("users")):
        op.add_column(
            "users",
            sa.Column("role", sa.String(length=40), server_default="client", nullable=False),
        )


def downgrade() -> None:
    inspector = sa.inspect(op.get_bind())
    if any(column["name"] == "role" for column in inspector.get_columns("users")):
        op.drop_column("users", "role")
