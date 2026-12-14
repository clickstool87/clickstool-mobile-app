"""Instant acknowledgement in a customer's chat, from simple templates.

Each customer message gets exactly one reply, linked through ``reply_to_id``.
Messages from staff or from the assistant itself never get one.
"""

import re
import secrets

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.security import hash_password
from ..models import Message, User

ASSISTANT_EMAIL = "assistant@clicksone.dev"
ASSISTANT_NAME = "Clicksone Assistant"
ASSISTANT_SOURCE = "assistant"
CUSTOMER_ROLE = "client"

DEFAULT_REPLY = "Hi! Hope you're doing well. Thanks for reaching out to Clicksone. Our team will reply here shortly."
GREETING_REPLY = "Hi, welcome to Clicksone! Hope you're doing well. Our team will reply here shortly."
SERVICES_REPLY = "Thanks for asking about our services. Our team will follow up here shortly."

_GREETING = re.compile(
    r"^\s*(hi+|hello+|hey+|hiya|salam|salaam|assalam[\w ]*|aoa|good (morning|afternoon|evening))\b[\s!.,?]*",
    re.IGNORECASE,
)
_SERVICES = re.compile(
    r"\b(services?|logo|brand(ing)?|design|website|web|app|video|editing|social media|"
    r"seo|marketing|price|prices|pricing|cost|quote|package|packages|hire)\b",
    re.IGNORECASE,
)


def reply_text(body: str) -> str:
    """Pick the acknowledgement for a customer message."""
    if _SERVICES.search(body):
        return SERVICES_REPLY
    if _GREETING.match(body) and len(body.split()) <= 4:
        return GREETING_REPLY
    return DEFAULT_REPLY


def _assistant_user(db: Session) -> User:
    assistant = db.scalar(select(User).where(User.email == ASSISTANT_EMAIL))
    if assistant is None:
        assistant = User(
            email=ASSISTANT_EMAIL,
            # Nobody signs in as the assistant: a random password no one knows.
            password_hash=hash_password(secrets.token_urlsafe(32)),
            name=ASSISTANT_NAME,
            location="Online",
            role=ASSISTANT_SOURCE,
        )
        db.add(assistant)
        db.flush()
    return assistant


def add_auto_reply(db: Session, sender: User, message: Message) -> Message | None:
    """Add the reply to a just-saved customer message, unless it already has one."""
    if sender.role != CUSTOMER_ROLE or message.source != "user":
        return None
    existing = db.scalar(select(Message).where(Message.reply_to_id == message.id))
    if existing is not None:
        return existing
    reply = Message(
        conversation_id=message.conversation_id,
        sender_id=_assistant_user(db).id,
        body=reply_text(message.body),
        source=ASSISTANT_SOURCE,
        reply_to_id=message.id,
    )
    db.add(reply)
    return reply
