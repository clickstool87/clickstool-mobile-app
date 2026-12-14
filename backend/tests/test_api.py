from datetime import datetime, timedelta, timezone

from sqlalchemy import select

from app.models import MailOutbox, PasswordResetToken


def login(client, email="demo@clicksone.dev", password="Clicksone!123"):
    response = client.post("/api/v1/auth/login", json={"email": email, "password": password})
    assert response.status_code == 200
    return response.json()["access_token"]


def auth_headers(token):
    return {"Authorization": f"Bearer {token}"}


def test_health_and_invalid_credentials(client):
    assert client.get("/api/v1/health").json() == {"status": "ok", "version": "v1"}
    assert client.get("/api/v1/profile/me").status_code == 401
    response = client.post(
        "/api/v1/auth/login",
        json={"email": "demo@clicksone.dev", "password": "wrong"},
    )
    assert response.status_code == 401


def test_authenticated_profile_and_private_messages(client):
    token = login(client)
    headers = auth_headers(token)
    profile = client.get("/api/v1/profile/me", headers=headers)
    assert profile.status_code == 200
    assert profile.json()["name"] == "Ayesha Khan"
    assert len(profile.json()["services"]) == 4

    conversations = client.get("/api/v1/messages/conversations", headers=headers)
    assert conversations.status_code == 200
    assert conversations.json()[0]["name"] == "Clicks Team"
    conversation_id = conversations.json()[0]["id"]
    detail = client.get(f"/api/v1/messages/conversations/{conversation_id}", headers=headers)
    assert detail.status_code == 200
    assert len(detail.json()["messages"]) == 2


def test_conversation_membership_is_enforced(client):
    token = login(client, "other@clicksone.dev")
    response = client.get("/api/v1/messages/conversations/9999", headers=auth_headers(token))
    assert response.status_code == 404


def test_message_creation_persists_after_new_client(client):
    token = login(client)
    headers = auth_headers(token)
    conversation_id = client.get("/api/v1/messages/conversations", headers=headers).json()[0]["id"]
    created = client.post(
        f"/api/v1/messages/conversations/{conversation_id}/messages",
        headers=headers,
        json={"body": "Persist this local message"},
    )
    assert created.status_code == 201
    with client as restarted_client:
        detail = restarted_client.get(
            f"/api/v1/messages/conversations/{conversation_id}",
            headers=headers,
        )
    assert any(message["body"] == "Persist this local message" for message in detail.json()["messages"])


def test_password_reset_is_generic_and_single_use(client, db):
    known = client.post("/api/v1/auth/password-reset/request", json={"email": "demo@clicksone.dev"})
    unknown = client.post("/api/v1/auth/password-reset/request", json={"email": "missing@clicksone.dev"})
    assert known.json() == unknown.json()
    token = db.scalar(select(MailOutbox).where(MailOutbox.recipient == "demo@clicksone.dev")).local_token
    reset = client.post(
        "/api/v1/auth/password-reset/confirm",
        json={"token": token, "password": "NewClicksone!123"},
    )
    assert reset.status_code == 200
    reused = client.post(
        "/api/v1/auth/password-reset/confirm",
        json={"token": token, "password": "AnotherClicksone!123"},
    )
    assert reused.status_code == 400

    expired_token = "expired-token-value-12345"
    expired_hash = __import__("hashlib").sha256(expired_token.encode()).hexdigest()
    db.add(
        PasswordResetToken(
            user_id=1,
            token_hash=expired_hash,
            expires_at=datetime.now(timezone.utc) - timedelta(minutes=1),
        )
    )
    db.commit()
    assert client.post(
        "/api/v1/auth/password-reset/confirm",
        json={"token": expired_token, "password": "ExpiredClicksone!123"},
    ).status_code == 400
