from datetime import datetime

from sqlalchemy import Boolean, DateTime, String, false, func
from sqlalchemy.orm import Mapped, mapped_column, relationship

from ..db import Base


class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(primary_key=True)
    email: Mapped[str] = mapped_column(String(255), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(512))
    name: Mapped[str] = mapped_column(String(120))
    location: Mapped[str] = mapped_column(String(120), default="")
    # client, sales or assistant (column added by migration 0002).
    role: Mapped[str] = mapped_column(String(40), default="client", server_default="client")
    # Only new signups start pending; existing and seeded accounts stay able to sign in.
    email_verification_pending: Mapped[bool] = mapped_column(Boolean, default=False, server_default=false())
    # Set for accounts whose password lives in Firebase Authentication; null = FastAPI-managed.
    firebase_uid: Mapped[str | None] = mapped_column(String(128), unique=True, index=True, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    services: Mapped[list["Service"]] = relationship(back_populates="user", cascade="all, delete-orphan")
