from datetime import datetime, timedelta, timezone
import hashlib
import hmac
import html
import secrets
from urllib.parse import quote

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import desc, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ..core.config import get_settings
from ..core.security import create_access_token, hash_password, verify_password
from ..db import get_db
from ..models import EmailVerificationCode, MailOutbox, PasswordResetToken, User
from ..schemas.auth import (
    EmailVerificationRequest,
    EmailVerificationResend,
    FirebaseSessionRequest,
    LoginRequest,
    PasswordResetConfirm,
    PasswordResetRequest,
    PasswordResetResponse,
    SignupRequest,
    SignupResponse,
    TokenResponse,
    UserSummary,
)
from ..services import firebase
from ..services.mail import MailDeliveryError, send_mail

router = APIRouter(prefix="/auth", tags=["auth"])
RESET_MESSAGE = "If an account matches, reset instructions have been queued."
SIGNUP_MESSAGE = "Account created. Enter the 6-digit code we sent to your email."
SIGNUP_MAIL_FAILED_MESSAGE = "Account created, but the code email could not be sent. Tap Resend code."
VERIFY_SUBJECT = "Your Clicksone verification code"
RESET_SUBJECT = "Clicksone password reset"
INVALID_CODE = "The code is invalid or has expired."
NOT_VERIFIED = "Please verify your email before signing in."


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _aware(value: datetime) -> datetime:
    return value if value.tzinfo else value.replace(tzinfo=timezone.utc)


def _code_hash(user_id: int, code: str) -> str:
    key = get_settings().jwt_secret_key.encode()
    return hmac.new(key, f"email-verify:{user_id}:{code}".encode(), hashlib.sha256).hexdigest()


def _issue_verification_code(db: Session, user: User) -> None:
    """Create a new code for the user, replacing (and so invalidating) any earlier one, and email it."""
    settings = get_settings()
    code = f"{secrets.randbelow(1_000_000):06d}"
    now = _now()
    record = db.scalar(select(EmailVerificationCode).where(EmailVerificationCode.user_id == user.id))
    if record is None:
        record = EmailVerificationCode(user_id=user.id)
        db.add(record)
    record.code_hash = _code_hash(user.id, code)
    record.expires_at = now + timedelta(minutes=settings.email_code_expire_minutes)
    record.failed_attempts = 0
    record.sent_at = now
    record.used_at = None
    minutes = settings.email_code_expire_minutes
    send_mail(
        db,
        recipient=user.email,
        subject=VERIFY_SUBJECT,
        text=(
            f"Hi {user.name},\n\n"
            f"Your Clicksone verification code is {code}.\n"
            f"It expires in {minutes} minutes and can be used once.\n\n"
            "If you did not create a Clicksone account, you can ignore this email."
        ),
        html=(
            f"<p>Hi {html.escape(user.name)},</p>"
            f"<p>Your Clicksone verification code is</p>"
            f"<p style=\"font-size:28px;font-weight:700;letter-spacing:6px\">{code}</p>"
            f"<p>It expires in {minutes} minutes and can be used once.</p>"
            "<p>If you did not create a Clicksone account, you can ignore this email.</p>"
        ),
        local_token=code,
    )


@router.post('/signup', response_model=SignupResponse, status_code=status.HTTP_201_CREATED)
def signup(payload: SignupRequest, db: Session = Depends(get_db)) -> SignupResponse:
    email = payload.email.lower()
    if db.scalar(select(User).where(User.email == email)) is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail='An account with this email already exists.',
        )
    firebase_uid = None
    password_hash = hash_password(payload.password)
    if payload.firebase_id_token:
        try:
            identity = firebase.verify_id_token(payload.firebase_id_token)
        except firebase.FirebaseError:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail='Firebase sign-up could not be verified.')
        if identity.email != email:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail='Firebase account email does not match.')
        if db.scalar(select(User).where(User.firebase_uid == identity.uid)) is not None:
            raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail='An account with this email already exists.')
        firebase_uid = identity.uid
        # The password lives in Firebase; keep an unusable local hash so FastAPI login can't bypass it.
        password_hash = hash_password(secrets.token_urlsafe(32))
    user = User(
        email=email,
        password_hash=password_hash,
        name=payload.name.strip(),
        location='',
        email_verification_pending=True,
        firebase_uid=firebase_uid,
    )
    db.add(user)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail='An account with this email already exists.',
        )
    db.refresh(user)
    message, code_sent = SIGNUP_MESSAGE, True
    try:
        _issue_verification_code(db, user)
        db.commit()
    except MailDeliveryError:
        db.rollback()
        message, code_sent = SIGNUP_MAIL_FAILED_MESSAGE, False
    return SignupResponse(
        message=message,
        user=UserSummary.model_validate(user),
        verification_required=True,
        code_sent=code_sent,
    )


@router.post('/verify-email', response_model=PasswordResetResponse)
def verify_email(payload: EmailVerificationRequest, db: Session = Depends(get_db)) -> PasswordResetResponse:
    settings = get_settings()
    user = db.scalar(select(User).where(User.email == payload.email.lower()))
    record = (
        db.scalar(select(EmailVerificationCode).where(EmailVerificationCode.user_id == user.id))
        if user is not None and user.email_verification_pending
        else None
    )
    now = _now()
    if (
        record is None
        or record.used_at is not None
        or _aware(record.expires_at) <= now
        or record.failed_attempts >= settings.email_code_max_attempts
    ):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=INVALID_CODE)
    if not hmac.compare_digest(record.code_hash, _code_hash(user.id, payload.code)):
        record.failed_attempts += 1
        db.commit()
        if record.failed_attempts >= settings.email_code_max_attempts:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Too many incorrect codes. Tap Resend code to get a new one.",
            )
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=INVALID_CODE)
    if user.firebase_uid:
        # The code is right for this account: now record that in Firebase too. If Firebase
        # can't be reached the code stays unused, so the customer can simply try again.
        try:
            firebase.mark_email_verified(user.firebase_uid)
        except firebase.FirebaseError:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Your code is correct, but verification could not be finished. Please tap Verify again.",
            )
    record.used_at = now
    user.email_verification_pending = False
    db.commit()
    return PasswordResetResponse(message="Email verified. You can now sign in.")


@router.post("/firebase/session", response_model=TokenResponse)
def firebase_session(payload: FirebaseSessionRequest, db: Session = Depends(get_db)) -> TokenResponse:
    """Swap a Firebase ID token for a Clicksone access token, after mapping it to the right user."""
    try:
        identity = firebase.verify_id_token(payload.id_token)
    except firebase.FirebaseError:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired sign-in")
    # Only an account linked at signup maps; never link by email alone.
    user = db.scalar(select(User).where(User.firebase_uid == identity.uid))
    if user is None and identity.sign_in_provider == "google.com" and identity.email_verified:
        # First Google sign-in: Google has verified the email, so create the
        # Clicksone account. An existing account with this email is not taken
        # over; that person signs in with their password instead.
        if db.scalar(select(User).where(User.email == identity.email)) is not None:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="An account with this email already exists. Sign in with your email and password.",
            )
        user = User(
            email=identity.email,
            # The password lives with Google; keep an unusable local hash.
            password_hash=hash_password(secrets.token_urlsafe(32)),
            name=identity.name or identity.email.split("@")[0],
            location="",
            email_verification_pending=False,
            firebase_uid=identity.uid,
        )
        db.add(user)
        try:
            db.commit()
        except IntegrityError:
            db.rollback()
            raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="An account with this email already exists.")
        db.refresh(user)
    if user is None or user.email != identity.email:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="This sign-in is not linked to a Clicksone account.")
    if user.email_verification_pending or not identity.email_verified:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=NOT_VERIFIED)
    token, expires_in = create_access_token(str(user.id))
    return TokenResponse(
        access_token=token,
        expires_in=expires_in,
        user={"id": user.id, "email": user.email, "name": user.name},
    )


@router.post('/verify-email/resend', response_model=PasswordResetResponse)
def resend_verification_code(
    payload: EmailVerificationResend,
    db: Session = Depends(get_db),
) -> PasswordResetResponse:
    settings = get_settings()
    generic = PasswordResetResponse(message="If this email is waiting for verification, a new code has been sent.")
    user = db.scalar(select(User).where(User.email == payload.email.lower()))
    if user is None or not user.email_verification_pending:
        return generic
    record = db.scalar(select(EmailVerificationCode).where(EmailVerificationCode.user_id == user.id))
    if record is not None:
        wait = settings.email_code_resend_seconds - int((_now() - _aware(record.sent_at)).total_seconds())
        if wait > 0:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail=f"Please wait {wait} seconds before requesting another code.",
            )
    try:
        _issue_verification_code(db, user)
        db.commit()
    except MailDeliveryError:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="The email could not be sent right now. Please try again.",
        )
    return generic


@router.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)) -> TokenResponse:
    user = db.scalar(select(User).where(User.email == payload.email.lower()))
    if user is None or not verify_password(payload.password, user.password_hash):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid email or password")
    if user.email_verification_pending:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=NOT_VERIFIED)
    token, expires_in = create_access_token(str(user.id))
    return TokenResponse(
        access_token=token,
        expires_in=expires_in,
        user={"id": user.id, "email": user.email, "name": user.name},
    )


def _reset_link(raw_token: str, email: str) -> str:
    base = get_settings().frontend_base_url.rstrip("/")
    return f"{base}/#/reset-password?token={quote(raw_token, safe='')}&email={quote(email, safe='')}"


@router.post("/password-reset/request", response_model=PasswordResetResponse)
def request_password_reset(
    payload: PasswordResetRequest,
    db: Session = Depends(get_db),
) -> PasswordResetResponse:
    user = db.scalar(select(User).where(User.email == payload.email.lower()))
    if user is not None and user.firebase_uid:
        # Firebase-managed password: Firebase sends its own reset email.
        try:
            firebase.send_password_reset_email(user.email)
        except firebase.FirebaseError:
            pass  # Same answer either way, so the response never reveals whether an account exists.
    elif user is not None:
        raw_token = secrets.token_urlsafe(32)
        token_hash = hashlib.sha256(raw_token.encode()).hexdigest()
        minutes = get_settings().reset_token_expire_minutes
        expires_at = _now() + timedelta(minutes=minutes)
        db.add(PasswordResetToken(user_id=user.id, token_hash=token_hash, expires_at=expires_at))
        link = _reset_link(raw_token, user.email)
        try:
            send_mail(
                db,
                recipient=user.email,
                subject=RESET_SUBJECT,
                text=(
                    f"Hi {user.name},\n\n"
                    f"Open this link to choose a new Clicksone password:\n{link}\n\n"
                    f"The link expires in {minutes} minutes and works once.\n"
                    "If you did not ask for a reset, you can ignore this email."
                ),
                html=(
                    f"<p>Hi {html.escape(user.name)},</p>"
                    f"<p><a href=\"{html.escape(link)}\">Reset your Clicksone password</a></p>"
                    f"<p>The link expires in {minutes} minutes and works once.</p>"
                    "<p>If you did not ask for a reset, you can ignore this email.</p>"
                ),
                local_token=raw_token,
            )
            db.commit()
        except MailDeliveryError:
            # Same answer either way, so the response never reveals whether an account exists.
            db.rollback()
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
        .where(MailOutbox.recipient == email.lower(), MailOutbox.subject == RESET_SUBJECT)
        .order_by(desc(MailOutbox.created_at), desc(MailOutbox.id))
    )
    if message is None or message.local_token is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="No local reset email found")
    return {"token": message.local_token}
