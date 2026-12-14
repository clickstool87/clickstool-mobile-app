"""link Clicksone users to Firebase Authentication accounts

Revision ID: 0007_add_firebase_uid
Revises: 0006_email_verify_auto_reply
"""

from alembic import op
import sqlalchemy as sa


revision = "0007_add_firebase_uid"
down_revision = "0006_email_verify_auto_reply"
branch_labels = None
depends_on = None


def upgrade() -> None:
    inspector = sa.inspect(op.get_bind())
    # Existing users keep a null uid and stay FastAPI-managed.
    if "firebase_uid" not in {column["name"] for column in inspector.get_columns("users")}:
        op.add_column("users", sa.Column("firebase_uid", sa.String(length=128), nullable=True))
    if "ix_users_firebase_uid" not in {index["name"] for index in sa.inspect(op.get_bind()).get_indexes("users")}:
        op.create_index("ix_users_firebase_uid", "users", ["firebase_uid"], unique=True)


def downgrade() -> None:
    inspector = sa.inspect(op.get_bind())
    if "ix_users_firebase_uid" in {index["name"] for index in inspector.get_indexes("users")}:
        op.drop_index("ix_users_firebase_uid", table_name="users")
    if "firebase_uid" in {column["name"] for column in inspector.get_columns("users")}:
        with op.batch_alter_table("users") as batch:
            batch.drop_column("firebase_uid")
