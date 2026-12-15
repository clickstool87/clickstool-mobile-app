from datetime import datetime

from sqlalchemy import DateTime, ForeignKey, Index, String, Text, func
from sqlalchemy.orm import Mapped, mapped_column, relationship

from ..db import Base


class Message(Base):
    __tablename__ = "messages"
    # One automated reply per customer message, enforced by the database.
    __table_args__ = (Index("uq_messages_reply_to_id", "reply_to_id", unique=True),)

    id: Mapped[int] = mapped_column(primary_key=True)
    conversation_id: Mapped[int] = mapped_column(ForeignKey("conversations.id", ondelete="CASCADE"), index=True)
    sender_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    body: Mapped[str] = mapped_column(Text)
    # "user" for people, "assistant" for automated replies (column added by migration 0005).
    source: Mapped[str] = mapped_column(String(24), default="user", server_default="user")
    # The customer message an automated reply answers.
    reply_to_id: Mapped[int | None] = mapped_column(
        ForeignKey("messages.id", ondelete="SET NULL"), nullable=True, default=None
    )
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), index=True)

    conversation: Mapped["Conversation"] = relationship(back_populates="messages")
    sender: Mapped["User"] = relationship(lazy="joined")

    @property
    def sender_name(self) -> str:
        return self.sender.name if self.sender is not None else ""
