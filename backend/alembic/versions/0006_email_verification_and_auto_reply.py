"""signup email verification codes and linked assistant replies

Revision ID: 0006_email_verify_auto_reply
Revises: 0005_add_message_source
"""

from alembic import op
import sqlalchemy as sa


revision = "0006_email_verify_auto_reply"
down_revision = "0005_add_message_source"
branch_labels = None
depends_on = None


def _columns(table: str) -> set[str]:
    return {column["name"] for column in sa.inspect(op.get_bind()).get_columns(table)}


def upgrade() -> None:
    inspector = sa.inspect(op.get_bind())

    # Existing accounts keep signing in: the flag starts false for every current row.
    if "email_verification_pending" not in _columns("users"):
        op.add_column(
            "users",
            sa.Column("email_verification_pending", sa.Boolean(), nullable=False, server_default=sa.false()),
        )

    if "email_verification_codes" not in inspector.get_table_names():
        op.create_table(
            "email_verification_codes",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("code_hash", sa.String(length=128), nullable=False),
            sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("failed_attempts", sa.Integer(), nullable=False, server_default="0"),
            sa.Column("sent_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("used_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        )
        op.create_index(
            "ix_email_verification_codes_user_id", "email_verification_codes", ["user_id"], unique=True
        )

    if "reply_to_id" not in _columns("messages"):
        # SQLite cannot ALTER in a foreign key; the unique index below is what prevents duplicates.
        op.add_column("messages", sa.Column("reply_to_id", sa.Integer(), nullable=True))
        if op.get_bind().dialect.name != "sqlite":
            op.create_foreign_key(
                "fk_messages_reply_to_id", "messages", "messages", ["reply_to_id"], ["id"], ondelete="SET NULL"
            )
    indexes = {index["name"] for index in sa.inspect(op.get_bind()).get_indexes("messages")}
    if "uq_messages_reply_to_id" not in indexes:
        op.create_index("uq_messages_reply_to_id", "messages", ["reply_to_id"], unique=True)


def downgrade() -> None:
    inspector = sa.inspect(op.get_bind())
    indexes = {index["name"] for index in inspector.get_indexes("messages")}
    if "uq_messages_reply_to_id" in indexes:
        op.drop_index("uq_messages_reply_to_id", table_name="messages")
    if "reply_to_id" in _columns("messages"):
        with op.batch_alter_table("messages") as batch:
            batch.drop_column("reply_to_id")
    if "email_verification_codes" in inspector.get_table_names():
        op.drop_table("email_verification_codes")
    if "email_verification_pending" in _columns("users"):
        with op.batch_alter_table("users") as batch:
            batch.drop_column("email_verification_pending")
