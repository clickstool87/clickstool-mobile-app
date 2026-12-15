from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import desc, select
from sqlalchemy.orm import Session

from .deps import get_current_user
from ..db import get_db
from ..models import Conversation, ConversationMember, Message, User
from ..schemas.messages import ConversationDetailResponse, ConversationResponse, MessageCreate, MessageResponse
from ..services.auto_reply import CUSTOMER_ROLE, add_auto_reply

router = APIRouter(prefix="/messages", tags=["messages"])


def _member_conversation(db: Session, user_id: int, conversation_id: int) -> Conversation:
    conversation = db.scalar(
        select(Conversation)
        .join(ConversationMember)
        .where(Conversation.id == conversation_id, ConversationMember.user_id == user_id)
    )
    if conversation is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Conversation not found")
    return conversation


TEAM_NAME = "Clicks Team"
TEAM_AVATAR = "C"


def _customer_thread(db: Session, user: User) -> Conversation:
    """The one thread a customer sees: their oldest conversation, or a new Clicks Team thread.

    Picking the oldest keeps the id stable across refreshes; other threads stay in the
    database with their history and are only left out of the customer's list.
    """
    conversation = db.scalar(
        select(Conversation)
        .join(ConversationMember)
        .where(ConversationMember.user_id == user.id)
        .order_by(Conversation.id)
        .limit(1)
    )
    if conversation is None:
        conversation = Conversation(name=TEAM_NAME, avatar_label=TEAM_AVATAR)
        db.add(conversation)
        db.flush()
        db.add(ConversationMember(conversation_id=conversation.id, user_id=user.id))
        db.commit()
        db.refresh(conversation)
    return conversation


def _is_team_thread(db: Session, user: User, conversation: Conversation) -> bool:
    return user.role == CUSTOMER_ROLE and _customer_thread(db, user).id == conversation.id


def _conversation_response(conversation: Conversation, team: bool = False) -> ConversationResponse:
    latest = conversation.messages[-1] if conversation.messages else None
    return ConversationResponse(
        id=conversation.id,
        name=TEAM_NAME if team else conversation.name,
        avatar_label=TEAM_AVATAR if team else conversation.avatar_label,
        kind="team" if team else "direct",
        preview=latest.body if latest else "",
        timestamp=latest.created_at if latest else None,
        unread_count=len(conversation.messages),
    )


@router.get("/conversations", response_model=list[ConversationResponse])
def list_conversations(
    search: str = Query(default=""),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[ConversationResponse]:
    if user.role == CUSTOMER_ROLE:
        results = [_conversation_response(_customer_thread(db, user), team=True)]
    else:
        conversations = list(
            db.scalars(
                select(Conversation)
                .join(ConversationMember)
                .where(ConversationMember.user_id == user.id)
                .order_by(desc(Conversation.created_at))
            ).unique()
        )
        results = [_conversation_response(conversation) for conversation in conversations]
    query = search.strip().lower()
    if query:
        results = [item for item in results if query in item.name.lower() or query in item.preview.lower()]
    return results


@router.get("/conversations/{conversation_id}", response_model=ConversationDetailResponse)
def get_conversation(
    conversation_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ConversationDetailResponse:
    conversation = _member_conversation(db, user.id, conversation_id)
    summary = _conversation_response(conversation, team=_is_team_thread(db, user, conversation))
    return ConversationDetailResponse(
        **summary.model_dump(),
        messages=[MessageResponse.model_validate(message) for message in conversation.messages],
    )


@router.post("/conversations/{conversation_id}/messages", response_model=MessageResponse, status_code=201)
def create_message(
    conversation_id: int,
    payload: MessageCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> MessageResponse:
    conversation = _member_conversation(db, user.id, conversation_id)
    message = Message(conversation_id=conversation.id, sender_id=user.id, body=payload.body.strip(), source="user")
    db.add(message)
    db.flush()
    # Saved in the same transaction: a customer message never exists without its one reply.
    add_auto_reply(db, user, message)
    db.commit()
    db.refresh(message)
    return MessageResponse.model_validate(message)
