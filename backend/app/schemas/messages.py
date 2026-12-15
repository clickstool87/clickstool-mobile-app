from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class MessageResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    conversation_id: int
    sender_id: int
    sender_name: str = ""
    body: str
    source: str = "user"
    reply_to_id: int | None = None
    created_at: datetime


class ConversationResponse(BaseModel):
    id: int
    name: str
    avatar_label: str
    # "team" marks the customer's single Clicks Team thread; everything else is "direct".
    kind: str = "direct"
    preview: str
    timestamp: datetime | None
    unread_count: int


class ConversationDetailResponse(ConversationResponse):
    messages: list[MessageResponse]


class MessageCreate(BaseModel):
    body: str = Field(min_length=1, max_length=5000)
