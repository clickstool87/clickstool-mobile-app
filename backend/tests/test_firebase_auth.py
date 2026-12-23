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
    """Stands in for the Firebase Auth REST API: keeps accounts by uid."""

    def __init__(self):
        self.calls = []
        self.fail = False
        self.accounts = {}  # uid -> email
        self.next_uid = 1
        self.reset_links = True  # False: the admin reset-link call fails

    def post(self, url, **kwargs):
        body = kwargs.get("json") or {}
        self.calls.append((url, body, kwargs.get("headers")))
        if self.fail:
            raise httpx.ConnectError("down")
        result = {}
        if url.endswith("/accounts:lookup"):
            found = [
                {"localId": uid, "email": email}
                for uid, email in self.accounts.items()
                if uid in body.get("localId", []) or email in body.get("email", [])
            ]
            result = {"users": found} if found else {}
        elif url.endswith("/accounts:sendOobCode") and body.get("returnOobLink"):
            if not self.reset_links:
                return httpx.Response(403, json={}, request=httpx.Request("POST", url))
            result = {"oobLink": f"https://{PROJECT}.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=abc"}
        elif url.endswith("/accounts:delete"):
            self.accounts.pop(body["localId"], None)
        elif url.endswith("/accounts"):
            uid = f"uid-{self.next_uid}"
            self.next_uid += 1
            self.accounts[uid] = body["email"]
            result = {"localId": uid}
        return httpx.Response(200, json=result, request=httpx.Request("POST", url))

    def created(self):
        return [body for url, body, _ in self.calls if url.endswith("/accounts")]


@pytest.fixture
def fb(monkeypatch):
    settings = get_settings()
    monkeypatch.setattr(settings, "firebase_project_id", PROJECT)
    monkeypatch.setattr(settings, "firebase_auth_emulator_host", "127.0.0.1:9099")
    monkeypatch.setattr(settings, "firebase_web_api_key", "test-key")
    fake = FakeFirebaseApi()
    monkeypatch.setattr(firebase.httpx, "post", fake.post)
    return fake


def signup(client, email=EMAIL, password=PASSWORD, name="Firebase Customer"):
    return client.post("/api/v1/auth/signup", json={"name": name, "email": email, "password": password})


def code_for(db, email=EMAIL):
    db.expire_all()
    return db.scalar(
        select(MailOutbox.local_token)
        .where(MailOutbox.recipient == email, MailOutbox.subject.contains("verification"))
        .order_by(MailOutbox.id.desc())
    )


def verify(client, db, email=EMAIL):
    return client.post("/api/v1/auth/verify-email", json={"email": email, "code": code_for(db, email)})


def login(client, email=EMAIL, password=PASSWORD):
    return client.post("/api/v1/auth/login", json={"email": email, "password": password})


def session(client, token):
    return client.post("/api/v1/auth/firebase/session", json={"id_token": token})


def user_for(db, email=EMAIL):
    db.expire_all()
    return db.scalar(select(User).where(User.email == email))


def test_unverified_signup_is_not_saved_in_firebase(client, db, fb):
    assert signup(client).status_code == 201
    user = user_for(db)
    assert user.email_verification_pending and user.firebase_uid is None
    assert fb.calls == [] and fb.accounts == {}
    # Not verified: no sign-in either way.
    assert login(client).status_code == 403
    assert fb.accounts == {}


def test_full_flow_signup_otp_then_first_sign_in_moves_the_account_to_firebase(client, db, fb):
    signup(client)
    assert verify(client, db).status_code == 200
    assert fb.accounts == {}  # still nothing in Firebase until the first sign-in

    response = login(client)
    assert response.status_code == 200 and response.json()["firebase"] is True
    assert fb.created() == [
        {"email": EMAIL, "password": PASSWORD, "emailVerified": True, "displayName": "Firebase Customer"}
    ]
    uid = user_for(db).firebase_uid
    assert fb.accounts == {uid: EMAIL}

    # From now on the app signs in with Firebase; FastAPI's own login is closed.
    assert login(client).status_code == 401
    firebase_login = session(client, id_token(uid=uid, verified=True))
    assert firebase_login.status_code == 200 and firebase_login.json()["firebase"] is True
    access = firebase_login.json()["access_token"]
    profile = client.get("/api/v1/profile/me", headers={"Authorization": f"Bearer {access}"})
    assert profile.status_code == 200 and profile.json()["name"] == "Firebase Customer"


def test_an_unverified_email_can_sign_up_again(client, db, fb):
    signup(client, password="Firebase!234")
    first_code = code_for(db)
    assert signup(client, password="Another!567", name="Second Try").status_code == 201
    assert verify(client, db).status_code == 200
    assert client.post("/api/v1/auth/verify-email", json={"email": EMAIL, "code": first_code}).status_code == 400
    assert login(client, password="Another!567").status_code == 200
    assert user_for(db).name == "Second Try"


def test_email_of_an_account_deleted_from_firebase_can_sign_up_again(client, db, fb):
    signup(client)
    verify(client, db)
    login(client)
    old = user_for(db)
    old_id = old.id
    assert signup(client).status_code == 409  # still in Firebase

    fb.accounts.clear()  # deleted in the Firebase console
    assert signup(client, password="Another!567").status_code == 201
    retired = db.get(User, old_id)
    db.refresh(retired)
    assert retired.email != EMAIL and retired.firebase_uid is None
    assert verify(client, db).status_code == 200
    assert login(client, password="Another!567").json()["firebase"] is True
    assert user_for(db).id != old_id


def test_a_left_over_firebase_account_is_replaced_on_first_sign_in(client, db, fb):
    fb.accounts["old-uid"] = EMAIL  # from an older signup, linked to nothing
    signup(client)
    verify(client, db)
    assert login(client).status_code == 200
    assert "old-uid" not in fb.accounts and user_for(db).firebase_uid in fb.accounts


def test_firebase_down_at_sign_in_still_signs_in_and_retries_later(client, db, fb):
    signup(client)
    verify(client, db)
    fb.fail = True
    response = login(client)
    assert response.status_code == 200 and response.json()["firebase"] is False
    assert user_for(db).firebase_uid is None
    fb.fail = False
    assert login(client).json()["firebase"] is True


def test_seeded_accounts_are_not_moved_to_firebase(client, fb):
    response = login(client, "demo@clicksone.dev", "Clicksone!123")
    assert response.status_code == 200 and response.json()["firebase"] is False
    assert fb.calls == []


def test_older_linked_accounts_are_marked_verified_in_firebase(client, db, fb):
    signup(client)
    user = user_for(db)
    user.firebase_uid = "legacy-uid"
    db.commit()
    code = code_for(db)
    fb.fail = True
    retry = client.post("/api/v1/auth/verify-email", json={"email": EMAIL, "code": code})
    assert retry.status_code == 502 and "Verify again" in retry.json()["detail"]
    fb.fail = False
    assert client.post("/api/v1/auth/verify-email", json={"email": EMAIL, "code": code}).status_code == 200
    url, body, _ = fb.calls[-1]
    assert url.endswith(f"/projects/{PROJECT}/accounts:update")
    assert body == {"localId": "legacy-uid", "emailVerified": True}


def test_session_maps_only_the_linked_uid(client, db, fb):
    signup(client)
    verify(client, db)
    login(client)
    assert session(client, id_token(uid="someone-else", verified=True)).status_code == 403


def test_bad_tokens_are_rejected(client, fb):
    assert session(client, id_token(project="other-project")).status_code == 401
    assert session(client, id_token(expires_in=-10)).status_code == 401


def last_mail(db, email=EMAIL):
    db.expire_all()
    return db.scalars(select(MailOutbox).where(MailOutbox.recipient == email).order_by(MailOutbox.id.desc())).first()


def test_reset_emails_a_firebase_link_over_smtp_for_firebase_accounts(client, db, fb):
    signup(client)
    verify(client, db)
    login(client)
    firebase_reset = client.post("/api/v1/auth/password-reset/request", json={"email": EMAIL})
    url, body, headers = fb.calls[-1]
    # Firebase only makes the link (service account); it sends no email itself.
    assert url.endswith(f"/projects/{PROJECT}/accounts:sendOobCode")
    assert body == {"requestType": "PASSWORD_RESET", "email": EMAIL, "returnOobLink": True}
    assert headers is not None
    mail = last_mail(db)
    assert mail.subject.startswith("Clicksone password reset (ref ")
    assert f"https://{PROJECT}.firebaseapp.com/__/auth/action?mode=resetPassword" in mail.body

    # Each reset carries its own reference, so mail apps don't thread them.
    first_subject = mail.subject
    client.post("/api/v1/auth/password-reset/request", json={"email": EMAIL})
    second = last_mail(db)
    assert second.id != mail.id and second.subject.startswith("Clicksone password reset (ref ")

    local_reset = client.post("/api/v1/auth/password-reset/request", json={"email": "demo@clicksone.dev"})
    assert firebase_reset.json() == local_reset.json()
    assert last_mail(db, "demo@clicksone.dev").subject == "Clicksone password reset"


def test_reset_falls_back_to_firebase_email_without_a_service_account(client, db, fb):
    signup(client)
    verify(client, db)
    login(client)
    fb.reset_links = False
    before = last_mail(db).id
    response = client.post("/api/v1/auth/password-reset/request", json={"email": EMAIL})
    assert response.status_code == 200
    url, body, _ = fb.calls[-1]
    assert url.endswith("/v1/accounts:sendOobCode") and body == {"requestType": "PASSWORD_RESET", "email": EMAIL}
    assert last_mail(db).id == before  # no SMTP mail


def test_emulator_is_refused_outside_development(client, fb, monkeypatch):
    monkeypatch.setattr(get_settings(), "app_env", "production")
    assert session(client, id_token(verified=True)).status_code == 401


def test_firebase_off_keeps_accounts_in_fastapi(client, db):
    signup(client)
    verify(client, db)
    response = login(client)
    assert response.status_code == 200 and response.json()["firebase"] is False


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


def test_google_sign_in_takes_an_unverified_signup(client, db, fb):
    signup(client)
    token = id_token(uid="g-4", email=EMAIL, verified=True, provider="google.com")
    assert session(client, token).status_code == 200
    assert user_for(db).firebase_uid == "g-4"


def test_unverified_google_email_is_not_accepted(client, fb):
    token = id_token(uid="g-3", email="x@example.com", verified=False, provider="google.com")
    assert session(client, token).status_code == 403
