"""Firebase sign-in mapped to Clicksone users. Emulator-style tokens; no network."""

import time

import httpx
import jwt
import pytest
from sqlalchemy import select

from app.core.config import get_settings
from app.models import MailOutbox, User
from app.services import firebase

PROJECT = "demo-test"
EMAIL = "firebase.customer@example.com"
PASSWORD = "Firebase!234"


def id_token(uid="uid-1", email=EMAIL, verified=False, project=PROJECT, expires_in=3600, provider="password", name=None):
    now = int(time.time())
    return jwt.encode(
        {
            "firebase": {"sign_in_provider": provider},
            **({"name": name} if name else {}),
            "iss": f"https://securetoken.google.com/{project}",
            "aud": project,
            "sub": uid,
            "user_id": uid,
            "email": email,
            "email_verified": verified,
            "iat": now,
            "exp": now + expires_in,
        },
        None,
        algorithm="none",
    )


class FakeFirebaseApi:
    def __init__(self):
        self.calls = []
        self.fail = False

    def post(self, url, **kwargs):
        self.calls.append((url, kwargs.get("json"), kwargs.get("headers")))
        if self.fail:
            raise httpx.ConnectError("down")
        return httpx.Response(200, json={}, request=httpx.Request("POST", url))


@pytest.fixture
def fb(monkeypatch):
    settings = get_settings()
    monkeypatch.setattr(settings, "firebase_project_id", PROJECT)
    monkeypatch.setattr(settings, "firebase_auth_emulator_host", "127.0.0.1:9099")
    monkeypatch.setattr(settings, "firebase_web_api_key", "test-key")
    fake = FakeFirebaseApi()
    monkeypatch.setattr(firebase.httpx, "post", fake.post)
    return fake


def signup(client, token, email=EMAIL):
    return client.post(
        "/api/v1/auth/signup",
        json={"name": "Firebase Customer", "email": email, "password": PASSWORD, "firebase_id_token": token},
    )


def code_for(db, email=EMAIL):
    db.expire_all()
    return db.scalar(
        select(MailOutbox.local_token)
        .where(MailOutbox.recipient == email, MailOutbox.subject.contains("verification"))
        .order_by(MailOutbox.id.desc())
    )


def session(client, token):
    return client.post("/api/v1/auth/firebase/session", json={"id_token": token})


def test_full_firebase_flow_signup_otp_sync_and_session(client, db, fb):
    assert signup(client, id_token()).status_code == 201
    user = db.scalar(select(User).where(User.email == EMAIL))
    assert user.firebase_uid == "uid-1" and user.email_verification_pending

    # Before the OTP: no session, even with a token Firebase says is verified.
    assert session(client, id_token(verified=True)).status_code == 403

    code = code_for(db)
    assert client.post("/api/v1/auth/verify-email", json={"email": EMAIL, "code": code}).status_code == 200
    url, body, headers = fb.calls[-1]
    assert url.endswith(f"/projects/{PROJECT}/accounts:update")
    assert body == {"localId": "uid-1", "emailVerified": True}

    response = session(client, id_token(verified=True))
    assert response.status_code == 200
    access = response.json()["access_token"]
    profile = client.get("/api/v1/profile/me", headers={"Authorization": f"Bearer {access}"})
    assert profile.status_code == 200 and profile.json()["name"] == "Firebase Customer"


def test_firebase_managed_password_cannot_be_used_with_fastapi_login(client, db, fb):
    signup(client, id_token())
    client.post("/api/v1/auth/verify-email", json={"email": EMAIL, "code": code_for(db)})
    assert client.post("/api/v1/auth/login", json={"email": EMAIL, "password": PASSWORD}).status_code == 401


def test_session_maps_only_the_linked_uid(client, db, fb):
    signup(client, id_token())
    client.post("/api/v1/auth/verify-email", json={"email": EMAIL, "code": code_for(db)})
    # Another Firebase user with the same email is not this Clicksone user.
    assert session(client, id_token(uid="someone-else", verified=True)).status_code == 403
    # A Firebase account using an existing FastAPI user's email is not linked to it.
    assert session(client, id_token(uid="x", email="demo@clicksone.dev", verified=True)).status_code == 403


def test_bad_tokens_are_rejected(client, fb):
    assert session(client, id_token(project="other-project", verified=True)).status_code == 401
    assert session(client, id_token(verified=True, expires_in=-60)).status_code == 401
    assert session(client, "not-a-token-at-all-xxxxxxxx").status_code == 401


def test_signup_token_must_match_the_email(client, fb):
    response = signup(client, id_token(email="other@example.com"))
    assert response.status_code == 400


def test_failed_firebase_sync_keeps_the_code_usable(client, db, fb):
    signup(client, id_token())
    code = code_for(db)
    fb.fail = True
    retry = client.post("/api/v1/auth/verify-email", json={"email": EMAIL, "code": code})
    assert retry.status_code == 502 and "Verify again" in retry.json()["detail"]
    fb.fail = False
    assert client.post("/api/v1/auth/verify-email", json={"email": EMAIL, "code": code}).status_code == 200


def test_reset_goes_to_firebase_for_firebase_accounts_and_smtp_for_others(client, db, fb):
    signup(client, id_token())
    before = db.scalar(select(MailOutbox.id).order_by(MailOutbox.id.desc()))
    firebase_reset = client.post("/api/v1/auth/password-reset/request", json={"email": EMAIL})
    url, body, _ = fb.calls[-1]
    assert url.endswith("/v1/accounts:sendOobCode") and body == {"requestType": "PASSWORD_RESET", "email": EMAIL}
    db.expire_all()
    assert db.scalar(select(MailOutbox.id).order_by(MailOutbox.id.desc())) == before  # no SMTP mail

    local_reset = client.post("/api/v1/auth/password-reset/request", json={"email": "demo@clicksone.dev"})
    assert firebase_reset.json() == local_reset.json()
    db.expire_all()
    assert db.scalar(
        select(MailOutbox.subject).where(MailOutbox.recipient == "demo@clicksone.dev").order_by(MailOutbox.id.desc())
    ) == "Clicksone password reset"


def test_existing_users_unaffected_when_firebase_is_on(client, fb):
    response = client.post("/api/v1/auth/login", json={"email": "demo@clicksone.dev", "password": "Clicksone!123"})
    assert response.status_code == 200


def test_emulator_is_refused_outside_development(client, fb, monkeypatch):
    monkeypatch.setattr(get_settings(), "app_env", "production")
    assert session(client, id_token(verified=True)).status_code == 401


def test_firebase_off_rejects_firebase_signup(client):
    assert signup(client, id_token()).status_code == 401


def test_first_google_sign_in_creates_a_verified_account(client, db, fb):
    token = id_token(uid="g-1", email="new.google@example.com", verified=True, provider="google.com", name="New Person")
    response = session(client, token)
    assert response.status_code == 200
    assert response.json()["user"]["name"] == "New Person"
    user = db.scalar(select(User).where(User.email == "new.google@example.com"))
    assert user.firebase_uid == "g-1" and not user.email_verification_pending
    # The next Google sign-in maps to the same account.
    assert session(client, token).json()["user"]["id"] == user.id


def test_google_sign_in_does_not_take_over_an_existing_email(client, fb):
    token = id_token(uid="g-2", email="demo@clicksone.dev", verified=True, provider="google.com")
    assert session(client, token).status_code == 409


def test_unverified_google_email_is_not_accepted(client, fb):
    token = id_token(uid="g-3", email="x@example.com", verified=False, provider="google.com")
    assert session(client, token).status_code == 403
