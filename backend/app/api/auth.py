from datetime import datetime, timedelta, timezone
import hashlib
import hmac
import html
import secrets
from urllib.parse import quote

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy import desc, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ..core.config import get_settings
from ..core.rate_limit import client_ip, enforce, limiter, too_many
from ..core.security import create_access_token, hash_password, verify_password
from ..db import get_db
from ..models import (
    Conversation,
    ConversationMember,
    EmailVerificationCode,
    MailOutbox,
    Message,
    PasswordResetToken,
    Service,
    User,
)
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
from ..services import firebase, firestore_admin
from .deps import get_current_user
from ..services.mail import MailDeliveryError, send_mail

router = APIRouter(prefix="/auth", tags=["auth"])
RESET_MESSAGE = "If an account matches, reset instructions have been queued."
SIGNUP_MESSAGE = "Account created. Enter the 6-digit code we sent to your email."
SIGNUP_MAIL_FAILED_MESSAGE = "Account created, but the code email could not be sent. Tap Resend code."
VERIFY_SUBJECT = "Your Clicksone verification code"
RESET_SUBJECT = "Clicksone password reset"
INVALID_CODE = "The code is invalid or has expired."
NOT_VERIFIED = "Please verify your email before signing in."


def _limit(key: str, limit: int, window: int) -> None:
    """Throttle one request unless limits are switched off."""
    if get_settings().rate_limit_enabled:
        enforce(key, limit, window)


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


def _retire(user: User) -> None:
    """Free an email for a new signup. The old row is kept (with a placeholder email and no
    password) instead of deleted, so its id is never reused and its chats stay with it."""
    user.email = f"deleted-{user.id}@accounts.clicksone.invalid"
    user.firebase_uid = None
    user.password_hash = hash_password(secrets.token_urlsafe(32))
    user.email_verification_pending = False


def _is_stale(user: User) -> bool:
    """True when an email can be taken by a new signup: it was never verified, or its
    Firebase account was deleted (e.g. from the Firebase console)."""
    if user.email_verification_pending:
        return True
    if not user.firebase_uid or not get_settings().firebase_enabled:
        return False
    try:
        return not firebase.account_exists(user.firebase_uid)
    except firebase.FirebaseError:
        return False  # Can't tell: keep the account.


@router.post('/signup', response_model=SignupResponse, status_code=status.HTTP_201_CREATED)
def signup(payload: SignupRequest, request: Request, db: Session = Depends(get_db)) -> SignupResponse:
    """Save the signup and email a code. Nothing goes to Firebase until the code is checked
    and the person signs in, so an unverified email is never saved in Firebase."""
    settings = get_settings()
    _limit(f"signup:ip:{client_ip(request)}", settings.signup_per_ip, settings.signup_window_seconds)
    email = payload.email.lower()
    existing = db.scalar(select(User).where(User.email == email))
    if existing is not None:
        if not _is_stale(existing):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail='An account with this email already exists.',
            )
        _retire(existing)
        db.flush()
    user = User(
        email=email,
        password_hash=hash_password(payload.password),
        name=payload.name.strip(),
        location='',
        email_verification_pending=True,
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


def _move_to_firebase(db: Session, user: User, password: str) -> None:
    """First sign-in of a verified account: create its Firebase account with the password just
    checked, so the app can use Firebase (and Firestore) from now on. A Firebase account with
    this email that no Clicksone account uses (left over from an older signup) is replaced.
    If Firebase can't be reached the sign-in still works and this runs again next time."""
    settings = get_settings()
    has_admin = bool(settings.firebase_credentials_file or settings.firebase_auth_emulator_host)
    if not settings.firebase_enabled or not has_admin:
        return
    try:
        leftover = firebase.uid_for_email(user.email)
        if leftover:
            if db.scalar(select(User).where(User.firebase_uid == leftover)) is not None:
                return
            firebase.delete_account(leftover)
        user.firebase_uid = firebase.create_verified_account(user.email, password, user.name)
    except firebase.FirebaseError:
        return
    # The password lives in Firebase now; FastAPI login can't bypass it.
    user.password_hash = hash_password(secrets.token_urlsafe(32))
    db.commit()


@router.post('/verify-email', response_model=PasswordResetResponse)
def verify_email(
    payload: EmailVerificationRequest,
    request: Request,
    db: Session = Depends(get_db),
) -> PasswordResetResponse:
    limits = get_settings()
    _limit(f"verify:ip:{client_ip(request)}", limits.verify_per_ip, limits.verify_window_seconds)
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
def firebase_session(
    payload: FirebaseSessionRequest,
    request: Request,
    db: Session = Depends(get_db),
) -> TokenResponse:
    """Swap a Firebase ID token for a Clicksone access token, after mapping it to the right user."""
    limits = get_settings()
    _limit(f"session:ip:{client_ip(request)}", limits.session_per_ip, limits.session_window_seconds)
    try:
        identity = firebase.verify_id_token(payload.id_token)
    except firebase.FirebaseError:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired sign-in")
    # Only an account linked at signup maps; never link by email alone.
    user = db.scalar(select(User).where(User.firebase_uid == identity.uid))
    if user is None and identity.sign_in_provider == "google.com" and identity.email_verified:
        # First Google sign-in: Google has verified the email, so create the
        # Clicksone account. An existing account with this email is not taken
        # over (that person signs in with their password instead), unless it
        # was never verified or its Firebase account was deleted.
        existing = db.scalar(select(User).where(User.email == identity.email))
        if existing is not None:
            if not _is_stale(existing):
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail="An account with this email already exists. Sign in with your email and password.",
                )
            _retire(existing)
            db.flush()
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
        firebase=True,
    )


@router.post('/verify-email/resend', response_model=PasswordResetResponse)
def resend_verification_code(
    payload: EmailVerificationResend,
    request: Request,
    db: Session = Depends(get_db),
) -> PasswordResetResponse:
    settings = get_settings()
    _limit(
        f"resend:email:{payload.email.lower()}",
        settings.resend_per_email,
        settings.resend_window_seconds,
    )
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
def login(payload: LoginRequest, request: Request, db: Session = Depends(get_db)) -> TokenResponse:
    settings = get_settings()
    email = payload.email.lower()
    _limit(f"login:ip:{client_ip(request)}", settings.login_per_ip, settings.login_ip_window_seconds)
    # After several wrong passwords the account is paused for a while, even
    # for the right password, so it cannot be guessed.
    failures_key = f"login:fail:{email}"
    if settings.rate_limit_enabled:
        wait = limiter.retry_after(
            failures_key,
            settings.login_failures_per_email,
            settings.login_failure_window_seconds,
        )
        if wait is not None:
            raise too_many(wait)
    user = db.scalar(select(User).where(User.email == email))
    if user is None or not verify_password(payload.password, user.password_hash):
        if settings.rate_limit_enabled:
            limiter.record(failures_key)
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid email or password")
    limiter.clear(failures_key)
    if user.email_verification_pending:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=NOT_VERIFIED)
    signed_up = db.scalar(select(EmailVerificationCode.id).where(EmailVerificationCode.user_id == user.id))
    if user.firebase_uid is None and signed_up is not None:
        # Accounts made through Sign Up (not seeded demo or team accounts) move to Firebase.
        _move_to_firebase(db, user, payload.password)
    token, expires_in = create_access_token(str(user.id))
    return TokenResponse(
        access_token=token,
        expires_in=expires_in,
        user={"id": user.id, "email": user.email, "name": user.name},
        firebase=user.firebase_uid is not None,
    )


def _reset_link(raw_token: str, email: str) -> str:
    base = get_settings().frontend_base_url.rstrip("/")
    return f"{base}/#/reset-password?token={quote(raw_token, safe='')}&email={quote(email, safe='')}"


def _send_firebase_reset(db: Session, user: User) -> None:
    """Email a Firebase reset link. Never raises: the reset answer is the same either way."""
    try:
        link = firebase.password_reset_link(user.email)
    except firebase.FirebaseError:
        # No service account here: let Firebase send its own email instead.
        try:
            firebase.send_password_reset_email(user.email)
        except firebase.FirebaseError:
            pass
        return
    # Each email gets its own reference so Yahoo/Gmail don't fold resets into
    # one thread, where people open an older, already-used link.
    ref = secrets.token_hex(2).upper()
    try:
        send_mail(
            db,
            recipient=user.email,
            subject=f"{RESET_SUBJECT} (ref {ref})",
            text=(
                f"Hi {user.name},\n\n"
                f"Open this link to choose a new Clicksone password:\n{link}\n\n"
                "The link expires in 1 hour and works once. Use the link in the newest\n"
                "reset email: once you set a new password, earlier links stop working.\n"
                "If you did not ask for a reset, you can ignore this email.\n\n"
                f"Reference: {ref}"
            ),
            html=(
                f"<p>Hi {html.escape(user.name)},</p>"
                f"<p><a href=\"{html.escape(link)}\">Reset your Clicksone password</a></p>"
                "<p>The link expires in 1 hour and works once. Use the link in the newest "
                "reset email: once you set a new password, earlier links stop working.</p>"
                "<p>If the button does not open, copy this address into your browser:<br>"
                f"{html.escape(link)}</p>"
                "<p>If you did not ask for a reset, you can ignore this email.</p>"
                f"<p>Reference: {ref}</p>"
            ),
        )
        db.commit()
    except MailDeliveryError:
        db.rollback()


@router.post("/password-reset/request", response_model=PasswordResetResponse)
def request_password_reset(
    payload: PasswordResetRequest,
    request: Request,
    db: Session = Depends(get_db),
) -> PasswordResetResponse:
    settings = get_settings()
    _limit(f"reset:ip:{client_ip(request)}", settings.reset_per_ip, settings.reset_window_seconds)
    _limit(
        f"reset:email:{payload.email.lower()}",
        settings.reset_per_email,
        settings.reset_window_seconds,
    )
    user = db.scalar(select(User).where(User.email == payload.email.lower()))
    if user is not None and user.firebase_uid:
        # Firebase-managed password: Firebase makes the link, we email it over
        # SMTP like the OTP, so it reaches every inbox.
        _send_firebase_reset(db, user)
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


def _erase_local_data(db: Session, user: User) -> None:
    """Remove the person's data from the API's database. The row itself stays as an
    empty placeholder (see [_retire]) so its id, and so any old sign-in token, can
    never point at a new account."""
    member_of = db.scalars(select(ConversationMember.conversation_id).where(ConversationMember.user_id == user.id)).all()
    for conversation_id in set(member_of):
        others = db.scalars(
            select(User.role)
            .join(ConversationMember, ConversationMember.user_id == User.id)
            .where(ConversationMember.conversation_id == conversation_id, User.id != user.id)
        ).all()
        # The customer's own chats with the team or assistant go completely.
        if all(role != "client" for role in others):
            conversation = db.get(Conversation, conversation_id)
            if conversation is not None:
                db.delete(conversation)
    db.flush()
    for model, column in (
        (Message, Message.sender_id),
        (ConversationMember, ConversationMember.user_id),
        (EmailVerificationCode, EmailVerificationCode.user_id),
        (PasswordResetToken, PasswordResetToken.user_id),
        (Service, Service.user_id),
    ):
        for row in db.scalars(select(model).where(column == user.id)).all():
            db.delete(row)
    for mail in db.scalars(select(MailOutbox).where(MailOutbox.recipient == user.email)).all():
        db.delete(mail)
    _retire(user)
    user.name = "Deleted account"
    user.location = ""


@router.delete("/account", response_model=PasswordResetResponse)
def delete_account(
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> PasswordResetResponse:
    """Delete the signed-in customer's account everywhere: Firestore data, the
    Firebase sign-in (so the email can be used for a new account) and the API's
    own records. Firebase goes first: if it fails nothing is removed here and
    the app can simply try again."""
    _limit(f"delete-account:{user.id}", 5, 3600)
    settings = get_settings()
    if settings.firebase_enabled:
        has_admin = bool(settings.firebase_credentials_file or settings.firebase_auth_emulator_host)
        try:
            uid = user.firebase_uid or (firebase.uid_for_email(user.email) if has_admin else None)
            if uid:
                if not has_admin:
                    raise firebase.FirebaseError("No Firebase service account")
                firestore_admin.delete_user_data(uid)
                firebase.delete_account(uid)
        except firebase.FirebaseError:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Could not delete your account right now. Please try again.",
            ) from None
    _erase_local_data(db, user)
    db.commit()
    return PasswordResetResponse(message="Your account has been deleted.")
