from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import desc, select
from sqlalchemy.orm import Session

from .deps import get_current_user
from ..db import get_db
from ..models import Conversation, ConversationMember, Message, User
from ..schemas.messages import ConversationDetailResponse, ConversationResponse, MessageCreate, MessageResponse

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


def _conversation_response(conversation: Conversation) -> ConversationResponse:
    latest = conversation.messages[-1] if conversation.messages else None
    return ConversationResponse(
        id=conversation.id,
        name=conversation.name,
        avatar_label=conversation.avatar_label,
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
    conversations = list(
        db.scalars(
            select(Conversation)
            .join(ConversationMember)
            .where(ConversationMember.user_id == user.id)
            .order_by(desc(Conversation.created_at))
        ).unique()
    )
    query = search.strip().lower()
    results = [_conversation_response(conversation) for conversation in conversations]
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
    summary = _conversation_response(conversation)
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
    message = Message(conversation_id=conversation.id, sender_id=user.id, body=payload.body.strip())
    db.add(message)
    db.commit()
    db.refresh(message)
    return MessageResponse.model_validate(message)
