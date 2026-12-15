"""add chatbot sales handoffs

Revision ID: 0004_add_sales_handoffs
Revises: 0003_add_notifications
"""

from alembic import op
import sqlalchemy as sa


revision = "0004_add_sales_handoffs"
down_revision = "0003_add_notifications"
branch_labels = None
depends_on = None


def upgrade() -> None:
    inspector = sa.inspect(op.get_bind())
    if "sales_handoffs" in inspector.get_table_names():
        return
    op.create_table(
        "sales_handoffs",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column(
            "conversation_id",
            sa.Integer(),
            sa.ForeignKey("conversations.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "customer_id",
            sa.Integer(),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "assigned_to_id",
            sa.Integer(),
            sa.ForeignKey("users.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("status", sa.String(length=24), nullable=False, server_default="waiting"),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("claimed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("resolved_at", sa.DateTime(timezone=True), nullable=True),
        sa.UniqueConstraint("conversation_id"),
    )
    op.create_index("ix_sales_handoffs_conversation_id", "sales_handoffs", ["conversation_id"])
    op.create_index("ix_sales_handoffs_customer_id", "sales_handoffs", ["customer_id"])
    op.create_index("ix_sales_handoffs_assigned_to_id", "sales_handoffs", ["assigned_to_id"])
    op.create_index("ix_sales_handoffs_status", "sales_handoffs", ["status"])


def downgrade() -> None:
    inspector = sa.inspect(op.get_bind())
    if "sales_handoffs" in inspector.get_table_names():
        op.drop_table("sales_handoffs")
