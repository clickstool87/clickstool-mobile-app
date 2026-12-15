from sqlalchemy import ForeignKey, Integer, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from ..db import Base


class Service(Base):
    __tablename__ = "services"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    name: Mapped[str] = mapped_column(String(120))
    price: Mapped[str] = mapped_column(String(32))
    status: Mapped[str] = mapped_column(String(32))
    icon: Mapped[str] = mapped_column(String(8), default="•")
    status_color: Mapped[int] = mapped_column(Integer, default=0xFF37B980)

    user: Mapped["User"] = relationship(back_populates="services")
