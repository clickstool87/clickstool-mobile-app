"""add message source metadata

Revision ID: 0005_add_message_source
Revises: 0004_add_sales_handoffs
"""

from alembic import op
import sqlalchemy as sa


revision = "0005_add_message_source"
down_revision = "0004_add_sales_handoffs"
branch_labels = None
depends_on = None


def upgrade() -> None:
    inspector = sa.inspect(op.get_bind())
    columns = {column["name"] for column in inspector.get_columns("messages")}
    if "source" not in columns:
        op.add_column(
            "messages",
            sa.Column("source", sa.String(length=24), nullable=False, server_default="user"),
        )


def downgrade() -> None:
    inspector = sa.inspect(op.get_bind())
    columns = {column["name"] for column in inspector.get_columns("messages")}
    if "source" in columns:
        op.drop_column("messages", "source")
