from datetime import datetime, timedelta, timezone
import logging
import smtplib
from urllib.parse import parse_qs, urlsplit

import pytest
from sqlalchemy import select

from app.core.config import get_settings
from app.models import EmailVerificationCode, MailOutbox, Message, User
from app.services.auto_reply import DEFAULT_REPLY, GREETING_REPLY, SERVICES_REPLY

NEW_EMAIL = "new.customer@gmail.com"
NEW_PASSWORD = "Customer!234"


def signup(client, email=NEW_EMAIL):
    return client.post(
        "/api/v1/auth/signup",
        json={"name": "New Customer", "email": email, "password": NEW_PASSWORD},
    )


def latest_mail(db, recipient, subject_word):
    db.expire_all()
    return db.scalar(
        select(MailOutbox)
        .where(MailOutbox.recipient == recipient, MailOutbox.subject.contains(subject_word))
        .order_by(MailOutbox.id.desc())
    )


def make_resend_possible(db, email=NEW_EMAIL):
    """Move the last send back in time, past the resend cooldown."""
    user = db.scalar(select(User).where(User.email == email))
    record = db.scalar(select(EmailVerificationCode).where(EmailVerificationCode.user_id == user.id))
    record.sent_at = datetime.now(timezone.utc) - timedelta(minutes=5)
    db.commit()


def login_status(client, email, password):
    return client.post("/api/v1/auth/login", json={"email": email, "password": password}).status_code


# --- Signup email verification -------------------------------------------------------------


def test_signup_sends_six_digit_code_and_blocks_login_until_verified(client, db):
    response = signup(client)
    assert response.status_code == 201
    assert response.json()["verification_required"] is True

    mail = latest_mail(db, NEW_EMAIL, "verification code")
    code = mail.local_token
    assert code is not None and len(code) == 6 and code.isdigit()
    assert code in mail.body

    record = db.scalar(select(EmailVerificationCode))
    assert code not in record.code_hash  # only a keyed hash is stored

    assert login_status(client, NEW_EMAIL, NEW_PASSWORD) == 403
    # A wrong password still says only "invalid", so pending status is not revealed.
    assert login_status(client, NEW_EMAIL, "Wrong!2345") == 401

    verified = client.post("/api/v1/auth/verify-email", json={"email": NEW_EMAIL, "code": code})
    assert verified.status_code == 200
    assert login_status(client, NEW_EMAIL, NEW_PASSWORD) == 200

    # Single use.
    again = client.post("/api/v1/auth/verify-email", json={"email": NEW_EMAIL, "code": code})
    assert again.status_code == 400


def test_existing_and_demo_accounts_still_sign_in(client):
    assert login_status(client, "demo@clicksone.dev", "Clicksone!123") == 200
    assert login_status(client, "other@clicksone.dev", "Clicksone!123") == 200


def test_code_expires(client, db):
    signup(client)
    code = latest_mail(db, NEW_EMAIL, "verification code").local_token
    record = db.scalar(select(EmailVerificationCode))
    record.expires_at = datetime.now(timezone.utc) - timedelta(seconds=1)
    db.commit()
    response = client.post("/api/v1/auth/verify-email", json={"email": NEW_EMAIL, "code": code})
    assert response.status_code == 400


def test_failed_attempts_are_limited(client, db):
    signup(client)
    code = latest_mail(db, NEW_EMAIL, "verification code").local_token
    wrong = "000000" if code != "000000" else "111111"
    limit = get_settings().email_code_max_attempts
    statuses = [
        client.post("/api/v1/auth/verify-email", json={"email": NEW_EMAIL, "code": wrong}).status_code
        for _ in range(limit)
    ]
    assert statuses[-1] == 429
    # After the limit even the right code is refused until a new one is sent.
    blocked = client.post("/api/v1/auth/verify-email", json={"email": NEW_EMAIL, "code": code})
    assert blocked.status_code == 400


def test_resend_is_rate_limited_and_invalidates_previous_code(client, db):
    signup(client)
    first = latest_mail(db, NEW_EMAIL, "verification code").local_token

    too_soon = client.post("/api/v1/auth/verify-email/resend", json={"email": NEW_EMAIL})
    assert too_soon.status_code == 429

    make_resend_possible(db)
    resent = client.post("/api/v1/auth/verify-email/resend", json={"email": NEW_EMAIL})
    assert resent.status_code == 200
    second = latest_mail(db, NEW_EMAIL, "verification code").local_token

    if first != second:
        old = client.post("/api/v1/auth/verify-email", json={"email": NEW_EMAIL, "code": first})
        assert old.status_code == 400
    ok = client.post("/api/v1/auth/verify-email", json={"email": NEW_EMAIL, "code": second})
    assert ok.status_code == 200


def test_resend_answer_is_generic_for_unknown_and_verified_accounts(client):
    unknown = client.post("/api/v1/auth/verify-email/resend", json={"email": "nobody@clicksone.dev"})
    verified = client.post("/api/v1/auth/verify-email/resend", json={"email": "demo@clicksone.dev"})
    assert unknown.status_code == verified.status_code == 200
    assert unknown.json() == verified.json()


# --- Password reset link -------------------------------------------------------------------


def test_reset_email_has_one_time_link_to_frontend(client, db):
    response = client.post("/api/v1/auth/password-reset/request", json={"email": "demo@clicksone.dev"})
    assert response.status_code == 200
    mail = latest_mail(db, "demo@clicksone.dev", "password reset")
    link = next(word for word in mail.body.split() if word.startswith("http"))
    parts = urlsplit(link)
    assert f"{parts.scheme}://{parts.netloc}" == "http://127.0.0.1:3000"
    route = urlsplit(parts.fragment)
    assert route.path == "/reset-password"
    token = parse_qs(route.query)["token"][0]
    assert token == mail.local_token

    new_password = "BrandNew!234"
    assert client.post(
        "/api/v1/auth/password-reset/confirm", json={"token": token, "password": new_password}
    ).status_code == 200
    assert login_status(client, "demo@clicksone.dev", new_password) == 200
    assert login_status(client, "demo@clicksone.dev", "Clicksone!123") == 401
    reused = client.post("/api/v1/auth/password-reset/confirm", json={"token": token, "password": "Another!2345"})
    assert reused.status_code == 400


# --- SMTP transport (fake server, nothing leaves the machine) ------------------------------


class FakeSMTP:
    sent: list = []
    logins: list = []
    fail = False

    def __init__(self, host, port, timeout=None):
        self.host, self.port = host, port

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False

    def starttls(self):
        pass

    def login(self, username, password):
        FakeSMTP.logins.append(username)

    def send_message(self, message):
        if FakeSMTP.fail:
            raise smtplib.SMTPAuthenticationError(535, b"Username and Password not accepted secret@example")
        FakeSMTP.sent.append(message)


@pytest.fixture
def smtp(monkeypatch):
    FakeSMTP.sent, FakeSMTP.logins, FakeSMTP.fail = [], [], False
    monkeypatch.setattr(smtplib, "SMTP", FakeSMTP)
    settings = get_settings()
    monkeypatch.setattr(settings, "mail_host", "smtp.gmail.com")
    monkeypatch.setattr(settings, "mail_username", "sender@example.com")
    monkeypatch.setattr(settings, "mail_password", "app-password-value")
    monkeypatch.setattr(settings, "mail_from", "Clicksone <sender@example.com>")
    return FakeSMTP


def test_smtp_sends_code_and_keeps_no_secret_locally(client, db, smtp, caplog):
    caplog.set_level(logging.DEBUG)
    assert signup(client).status_code == 201
    assert len(smtp.sent) == 1 and smtp.logins == ["sender@example.com"]
    message = smtp.sent[0]
    assert message["To"] == NEW_EMAIL
    text = message.get_body(("plain",)).get_content()
    code = next(word.rstrip(".") for word in text.split() if word.rstrip(".").isdigit() and len(word.rstrip(".")) == 6)

    outbox = latest_mail(db, NEW_EMAIL, "verification code")
    assert outbox.local_token is None and code not in outbox.body
    assert code not in caplog.text and "app-password-value" not in caplog.text

    assert client.post("/api/v1/auth/verify-email", json={"email": NEW_EMAIL, "code": code}).status_code == 200


def test_smtp_reset_link_is_clickable_html(client, smtp):
    client.post("/api/v1/auth/password-reset/request", json={"email": "demo@clicksone.dev"})
    html = smtp.sent[0].get_body(("html",)).get_content()
    assert '<a href="http://127.0.0.1:3000/#/reset-password?token=' in html


def test_smtp_failure_is_reported_without_secrets(client, db, smtp, caplog):
    smtp.fail = True
    caplog.set_level(logging.DEBUG)
    response = signup(client)
    assert response.status_code == 201
    assert "could not be sent" in response.json()["message"]
    assert "secret@example" not in caplog.text and "app-password-value" not in caplog.text
    # Reset keeps its generic answer even when delivery fails.
    reset = client.post("/api/v1/auth/password-reset/request", json={"email": "demo@clicksone.dev"})
    assert reset.status_code == 200
    # Resend after a failure is allowed straight away and reports the failure.
    assert client.post("/api/v1/auth/verify-email/resend", json={"email": NEW_EMAIL}).status_code == 502


# --- Instant reply in the customer's chat --------------------------------------------------


def _token(client, email="demo@clicksone.dev"):
    return client.post("/api/v1/auth/login", json={"email": email, "password": "Clicksone!123"}).json()[
        "access_token"
    ]


def _send(client, token, conversation_id, body):
    return client.post(
        f"/api/v1/messages/conversations/{conversation_id}/messages",
        headers={"Authorization": f"Bearer {token}"},
        json={"body": body},
    )


def _messages(client, token, conversation_id):
    return client.get(
        f"/api/v1/messages/conversations/{conversation_id}",
        headers={"Authorization": f"Bearer {token}"},
    ).json()["messages"]


def test_each_customer_message_gets_exactly_one_linked_reply(client):
    token = _token(client)
    conversation_id = client.get(
        "/api/v1/messages/conversations", headers={"Authorization": f"Bearer {token}"}
    ).json()[0]["id"]
    before = len(_messages(client, token, conversation_id))

    first = _send(client, token, conversation_id, "Hello!").json()
    second = _send(client, token, conversation_id, "How much does a logo design cost?").json()

    for _ in range(3):  # reloads must not add anything
        messages = _messages(client, token, conversation_id)
    assert len(messages) == before + 4

    replies = [m for m in messages if m["source"] == "assistant"]
    assert [r["reply_to_id"] for r in replies] == [first["id"], second["id"]]
    assert all(r["sender_name"] == "Clicksone Assistant" for r in replies)
    assert replies[0]["body"] == GREETING_REPLY
    assert replies[1]["body"] == SERVICES_REPLY
    # Each reply comes straight after its message.
    ids = [m["id"] for m in messages]
    assert ids.index(replies[0]["id"]) == ids.index(first["id"]) + 1
    assert ids.index(replies[1]["id"]) == ids.index(second["id"]) + 1


def test_staff_messages_get_no_auto_reply(client):
    token = _token(client, "other@clicksone.dev")
    conversation_id = client.get(
        "/api/v1/messages/conversations", headers={"Authorization": f"Bearer {token}"}
    ).json()[0]["id"]
    before = len(_messages(client, token, conversation_id))
    _send(client, token, conversation_id, "Your files are ready.")
    messages = _messages(client, token, conversation_id)
    assert len(messages) == before + 1
    assert all(m["source"] != "assistant" for m in messages)


def test_database_refuses_a_second_reply_to_the_same_message(client, db):
    token = _token(client)
    conversation_id = client.get(
        "/api/v1/messages/conversations", headers={"Authorization": f"Bearer {token}"}
    ).json()[0]["id"]
    sent = _send(client, token, conversation_id, "Just checking in").json()
    reply = db.scalar(select(Message).where(Message.reply_to_id == sent["id"]))
    assert reply.body == DEFAULT_REPLY
    db.add(Message(conversation_id=conversation_id, sender_id=reply.sender_id, body="dup", reply_to_id=sent["id"]))
    with pytest.raises(Exception):
        db.commit()
    db.rollback()


# --- Recipient routing ---------------------------------------------------------------------


def _code_in(message):
    text = message.get_body(("plain",)).get_content()
    return next(w.rstrip(".") for w in text.split() if w.rstrip(".").isdigit() and len(w.rstrip(".")) == 6)


def test_each_code_goes_to_the_registered_address(client, db, smtp):
    first, second = "first.customer@example.com", "second.customer@example.org"
    assert signup(client, first).status_code == 201
    assert signup(client, second).status_code == 201
    # Sender is the configured account; each recipient is the account's own email.
    assert [m["To"] for m in smtp.sent] == [first, second]
    assert all(m["From"] == "Clicksone <sender@example.com>" for m in smtp.sent)
    first_code = _code_in(smtp.sent[0])

    # Resend for the first account goes to that same address and replaces its code.
    make_resend_possible(db, first)
    assert client.post("/api/v1/auth/verify-email/resend", json={"email": first.upper()}).status_code == 200
    assert smtp.sent[-1]["To"] == first
    new_code = _code_in(smtp.sent[-1])
    if new_code != first_code:
        old = client.post("/api/v1/auth/verify-email", json={"email": first, "code": first_code})
        assert old.status_code == 400
    assert client.post("/api/v1/auth/verify-email", json={"email": first, "code": new_code}).status_code == 200
    # The other account's code is untouched and still works for that account only.
    second_code = _code_in(smtp.sent[1])
    assert client.post("/api/v1/auth/verify-email", json={"email": first, "code": second_code}).status_code == 400
    assert client.post("/api/v1/auth/verify-email", json={"email": second, "code": second_code}).status_code == 200


def test_signup_reports_when_the_code_was_not_sent(client, monkeypatch, caplog):
    settings = get_settings()
    monkeypatch.setattr(settings, "app_env", "production")  # no outbox fallback outside development
    caplog.set_level(logging.DEBUG)
    response = signup(client)
    assert response.status_code == 201
    assert response.json()["code_sent"] is False
    assert "Resend" in response.json()["message"]
    assert "SMTP is not configured" in caplog.text
    resend = client.post("/api/v1/auth/verify-email/resend", json={"email": NEW_EMAIL})
    assert resend.status_code == 502
    assert "try again" in resend.json()["detail"]


def test_signup_says_code_sent_on_success(client):
    assert signup(client).json()["code_sent"] is True


# --- One Clicks Team thread per customer ---------------------------------------------------


def _headers(token):
    return {"Authorization": f"Bearer {token}"}


def test_customer_sees_one_stable_clicks_team_thread(client, db):
    from app.models import Conversation, ConversationMember

    token = _token(client)
    first = client.get("/api/v1/messages/conversations", headers=_headers(token)).json()
    # Give the demo customer a second, newer thread like the old "Chat with Clicksone".
    extra = Conversation(name="Chat with Clicksone", avatar_label="C")
    db.add(extra)
    db.flush()
    db.add(ConversationMember(conversation_id=extra.id, user_id=1))
    db.add(Message(conversation_id=extra.id, sender_id=1, body="older chat"))
    db.commit()

    listed = client.get("/api/v1/messages/conversations", headers=_headers(token)).json()
    assert len(listed) == 1
    row = listed[0]
    assert (row["name"], row["avatar_label"], row["kind"]) == ("Clicks Team", "C", "team")
    assert row["id"] == first[0]["id"]  # same id across refreshes

    detail = client.get(f"/api/v1/messages/conversations/{row['id']}", headers=_headers(token)).json()
    assert detail["name"] == "Clicks Team" and detail["kind"] == "team"
    assert [m["body"] for m in detail["messages"][:2]] == [
        "Welcome to the Clicksone project space.",
        "Your latest project update is ready to review.",
    ]
    # The hidden thread keeps its history.
    hidden = client.get(f"/api/v1/messages/conversations/{extra.id}", headers=_headers(token)).json()
    assert [m["body"] for m in hidden["messages"]] == ["older chat"]

    sent = _send(client, token, row["id"], "Hi there").json()
    messages = client.get(f"/api/v1/messages/conversations/{row['id']}", headers=_headers(token)).json()["messages"]
    assert [m["reply_to_id"] for m in messages if m["source"] == "assistant"] == [sent["id"]]


def test_new_customer_gets_their_own_clicks_team_thread(client, db):
    from app.models import ConversationMember

    signup(client)
    code = latest_mail(db, NEW_EMAIL, "verification code").local_token
    client.post("/api/v1/auth/verify-email", json={"email": NEW_EMAIL, "code": code})
    token = client.post("/api/v1/auth/login", json={"email": NEW_EMAIL, "password": NEW_PASSWORD}).json()[
        "access_token"
    ]
    first = client.get("/api/v1/messages/conversations", headers=_headers(token)).json()
    again = client.get("/api/v1/messages/conversations", headers=_headers(token)).json()
    assert len(first) == 1 and first[0]["name"] == "Clicks Team" and first[0]["id"] == again[0]["id"]
    members = db.scalars(
        select(ConversationMember.user_id).where(ConversationMember.conversation_id == first[0]["id"])
    ).all()
    new_user = db.scalar(select(User).where(User.email == NEW_EMAIL))
    assert members == [new_user.id]  # not joined into anyone else's thread
    sent = _send(client, token, first[0]["id"], "What services do you offer?").json()
    reply = db.scalar(select(Message).where(Message.reply_to_id == sent["id"]))
    assert reply.body == SERVICES_REPLY


def test_staff_still_see_their_own_list(client):
    token = _token(client, "other@clicksone.dev")
    listed = client.get("/api/v1/messages/conversations", headers=_headers(token)).json()
    assert listed and all(row["kind"] == "direct" for row in listed)
