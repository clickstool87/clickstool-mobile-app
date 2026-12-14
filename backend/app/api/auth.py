from datetime import datetime, timedelta, timezone
import hashlib
import secrets

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import desc, select
from sqlalchemy.orm import Session

from ..core.config import get_settings
from ..core.security import create_access_token, hash_password, verify_password
from ..db import get_db
from ..models import MailOutbox, PasswordResetToken, User
from ..schemas.auth import (
    LoginRequest,
    PasswordResetConfirm,
    PasswordResetRequest,
    PasswordResetResponse,
    TokenResponse,
)

router = APIRouter(prefix="/auth", tags=["auth"])
RESET_MESSAGE = "If an account matches, reset instructions have been queued."


@router.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)) -> TokenResponse:
    user = db.scalar(select(User).where(User.email == payload.email.lower()))
    if user is None or not verify_password(payload.password, user.password_hash):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid email or password")
    token, expires_in = create_access_token(str(user.id))
    return TokenResponse(
        access_token=token,
        expires_in=expires_in,
        user={"id": user.id, "email": user.email, "name": user.name},
    )


@router.post("/password-reset/request", response_model=PasswordResetResponse)
def request_password_reset(
    payload: PasswordResetRequest,
    db: Session = Depends(get_db),
) -> PasswordResetResponse:
    user = db.scalar(select(User).where(User.email == payload.email.lower()))
    if user is not None:
        raw_token = secrets.token_urlsafe(32)
        token_hash = hashlib.sha256(raw_token.encode()).hexdigest()
        expires_at = datetime.now(timezone.utc) + timedelta(minutes=get_settings().reset_token_expire_minutes)
        db.add(PasswordResetToken(user_id=user.id, token_hash=token_hash, expires_at=expires_at))
        db.add(
            MailOutbox(
                recipient=user.email,
                subject="Clicksone password reset",
                body=f"Use this reset token: {raw_token}",
                local_token=raw_token,
            )
        )
        db.commit()
    return PasswordResetResponse(message=RESET_MESSAGE)


@router.post("/password-reset/confirm", response_model=PasswordResetResponse)
def confirm_password_reset(
    payload: PasswordResetConfirm,
    db: Session = Depends(get_db),
) -> PasswordResetResponse:
    token_hash = hashlib.sha256(payload.token.encode()).hexdigest()
    reset = db.scalar(select(PasswordResetToken).where(PasswordResetToken.token_hash == token_hash))
    now = datetime.now(timezone.utc)
    expires_at = reset.expires_at.replace(tzinfo=timezone.utc) if reset else now
    if reset is None or reset.used_at is not None or expires_at <= now:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Reset token is invalid or expired")
    user = db.get(User, reset.user_id)
    if user is None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Reset token is invalid or expired")
    user.password_hash = hash_password(payload.password)
    reset.used_at = now
    db.commit()
    return PasswordResetResponse(message="Password reset successful.")


@router.get("/dev/latest-reset-token")
def latest_local_reset_token(
    email: str = Query(min_length=3),
    db: Session = Depends(get_db),
) -> dict[str, str]:
    if get_settings().app_env != "development":
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Not found")
    message = db.scalar(
        select(MailOutbox)
        .where(MailOutbox.recipient == email.lower())
        .order_by(desc(MailOutbox.created_at))
    )
    if message is None or message.local_token is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="No local reset email found")
    return {"token": message.local_token}
