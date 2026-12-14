"""Outgoing email for Clicksone.

With MAIL_HOST set, mail goes out over SMTP (for Gmail: smtp.gmail.com, port 587,
STARTTLS and an app password). Without it, mail is written to the local
``mail_outbox`` table, which is the development and test transport.

Codes, tokens and credentials are never logged.
"""

from email.message import EmailMessage
import logging
import smtplib

from sqlalchemy.orm import Session

from ..core.config import get_settings
from ..models import MailOutbox

logger = logging.getLogger("clicksone.mail")


class MailDeliveryError(Exception):
    """SMTP delivery failed. The message holds no secrets."""


def send_mail(
    db: Session,
    *,
    recipient: str,
    subject: str,
    text: str,
    html: str | None = None,
    local_token: str | None = None,
) -> None:
    """Send one email. ``local_token`` is kept only by the local outbox transport."""
    settings = get_settings()
    if not settings.smtp_enabled:
        if settings.app_env != "development":
            logger.error("Mail %r not sent: SMTP is not configured (MAIL_HOST is empty)", subject)
            raise MailDeliveryError("SMTP is not configured")
        logger.info("SMTP not configured; %r kept in the local mail_outbox", subject)
        db.add(MailOutbox(recipient=recipient, subject=subject, body=text, local_token=local_token))
        return

    message = EmailMessage()
    message["Subject"] = subject
    message["From"] = settings.mail_from or settings.mail_username
    message["To"] = recipient
    message.set_content(text)
    if html is not None:
        message.add_alternative(html, subtype="html")
    try:
        with smtplib.SMTP(settings.mail_host, settings.mail_port, timeout=settings.mail_timeout_seconds) as smtp:
            if settings.mail_use_tls:
                smtp.starttls()
            if settings.mail_username:
                smtp.login(settings.mail_username, settings.mail_password)
            smtp.send_message(message)
    except (smtplib.SMTPException, OSError) as error:
        # Error type and SMTP reply code only: the reply text can echo the login name.
        code = getattr(error, "smtp_code", None)
        reason = type(error).__name__ + (f" (SMTP {code})" if code else "")
        logger.warning("SMTP delivery of %r via %s:%s failed: %s", subject, settings.mail_host, settings.mail_port, reason)
        raise MailDeliveryError(reason) from None
    # Record that a mail went out, without its secret content.
    db.add(MailOutbox(recipient=recipient, subject=subject, body="[sent via SMTP]", local_token=None))
