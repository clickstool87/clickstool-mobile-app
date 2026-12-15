from sqlalchemy import select

from .core.security import hash_password
from .db import Base, SessionLocal, engine
from .models import Conversation, ConversationMember, Message, Service, User

DEMO_EMAIL = "demo@clicksone.dev"
DEMO_PASSWORD = "Clicksone!123"
SECOND_EMAIL = "other@clicksone.dev"
SECOND_PASSWORD = "Clicksone!123"


def seed() -> None:
    Base.metadata.create_all(bind=engine)
    with SessionLocal() as db:
        demo = db.scalar(select(User).where(User.email == DEMO_EMAIL))
        if demo is None:
            demo = User(
                email=DEMO_EMAIL,
                password_hash=hash_password(DEMO_PASSWORD),
                name="Ayesha Khan",
                location="Lahore, Pakistan",
            )
            db.add(demo)
            db.flush()
            db.add_all(
                [
                    Service(name="Logo & Brand Identity", price="$250", status="In Progress", icon="✦", status_color=0xFFFFA62B, user_id=demo.id),
                    Service(name="Web Design & Dev", price="$800", status="Active", icon="◈", status_color=0xFF37B980, user_id=demo.id),
                    Service(name="Social Media Design", price="$150", status="Active", icon="◎", status_color=0xFF37B980, user_id=demo.id),
                    Service(name="Video Editing", price="$300", status="Pending", icon="▶", status_color=0xFF9B91AB, user_id=demo.id),
                ]
            )
        other = db.scalar(select(User).where(User.email == SECOND_EMAIL))
        if other is None:
            other = User(
                email=SECOND_EMAIL,
                password_hash=hash_password(SECOND_PASSWORD),
                name="Clicks Team",
                location="Remote",
                role="sales",
            )
            db.add(other)
            db.flush()
        conversation = db.scalar(select(Conversation).where(Conversation.name == "Clicks Team"))
        if conversation is None:
            conversation = Conversation(name="Clicks Team", avatar_label="C")
            db.add(conversation)
            db.flush()
            db.add_all(
                [
                    ConversationMember(conversation_id=conversation.id, user_id=demo.id),
                    ConversationMember(conversation_id=conversation.id, user_id=other.id),
                    Message(conversation_id=conversation.id, sender_id=other.id, body="Welcome to the Clicksone project space."),
                    Message(conversation_id=conversation.id, sender_id=other.id, body="Your latest project update is ready to review."),
                ]
            )
        db.commit()
    print(f"Seeded {DEMO_EMAIL} / {DEMO_PASSWORD}")


if __name__ == "__main__":
    seed()
