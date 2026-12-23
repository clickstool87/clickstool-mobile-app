"""Deleting an account: Firestore data, the Firebase sign-in and the API's own
records go, and the same email can then sign up again."""

import httpx
import pytest
from sqlalchemy import select

from app.models import Conversation, ConversationMember, Message, User
from app.services import firestore_admin
from tests.test_firebase_auth import (  # noqa: F401  (fb is a fixture)
    EMAIL,
    PASSWORD,
    fb,
    id_token,
    login,
    session,
    signup,
    user_for,
    verify,
)


@pytest.fixture
def firestore_wipes(monkeypatch):
    wiped = []
    monkeypatch.setattr(firestore_admin, "delete_user_data", lambda uid: wiped.append(uid) or 1)
    return wiped


def _signed_in_firebase_customer(client, db, fb):
    signup(client)
    verify(client, db)
    login(client)  # moves the account to Firebase
    uid = user_for(db).firebase_uid
    token = session(client, id_token(uid=uid, verified=True)).json()["access_token"]
    return uid, {"Authorization": f"Bearer {token}"}


def test_delete_removes_firebase_and_lets_the_email_sign_up_again(client, db, fb, firestore_wipes):
    uid, auth = _signed_in_firebase_customer(client, db, fb)
    old_id = user_for(db).id

    response = client.delete("/api/v1/auth/account", headers=auth)
    assert response.status_code == 200
    assert firestore_wipes == [uid]
    assert fb.accounts == {}  # Firebase sign-in deleted

    db.expire_all()
    gone = db.get(User, old_id)
    assert gone.email != EMAIL and gone.firebase_uid is None and gone.name == "Deleted account"
    # The old token no longer opens anything.
    assert client.get("/api/v1/profile/me", headers=auth).status_code == 401

    # Same email, brand new account.
    assert signup(client, password="Another!567", name="Back Again").status_code == 201
    assert verify(client, db).status_code == 200
    again = login(client, password="Another!567")
    assert again.status_code == 200 and again.json()["firebase"] is True
    assert user_for(db).id != old_id and user_for(db).name == "Back Again"


def test_nothing_is_deleted_when_firebase_cannot_be_reached(client, db, fb, monkeypatch):
    uid, auth = _signed_in_firebase_customer(client, db, fb)

    def fail(_uid):
        raise firestore_admin.FirebaseError("down")

    monkeypatch.setattr(firestore_admin, "delete_user_data", fail)
    response = client.delete("/api/v1/auth/account", headers=auth)
    assert response.status_code == 503
    assert fb.accounts == {uid: EMAIL}
    assert user_for(db) is not None
    assert client.get("/api/v1/profile/me", headers=auth).status_code == 200


def test_an_api_only_account_is_deleted_with_its_chats(client, db):
    token = client.post(
        "/api/v1/auth/login", json={"email": "demo@clicksone.dev", "password": "Clicksone!123"}
    ).json()["access_token"]
    auth = {"Authorization": f"Bearer {token}"}
    user = user_for(db, "demo@clicksone.dev")
    chats = db.scalars(select(ConversationMember.conversation_id).where(ConversationMember.user_id == user.id)).all()
    assert chats

    assert client.delete("/api/v1/auth/account", headers=auth).status_code == 200
    db.expire_all()
    assert user_for(db, "demo@clicksone.dev") is None
    assert db.scalars(select(Message).where(Message.sender_id == user.id)).all() == []
    assert db.scalars(select(ConversationMember).where(ConversationMember.user_id == user.id)).all() == []
    assert all(db.get(Conversation, c) is None for c in chats)
    assert client.post(
        "/api/v1/auth/login", json={"email": "demo@clicksone.dev", "password": "Clicksone!123"}
    ).status_code == 401


def test_signed_out_people_cannot_delete(client):
    assert client.delete("/api/v1/auth/account").status_code == 401


class FakeFirestore:
    """Firestore REST with documents kept by name, for delete_user_data."""

    def __init__(self, base):
        self.base = base
        self.docs = {}  # name -> fields

    def add(self, path, **fields):
        self.docs[f"{self.base}/{path}"] = fields

    def _url_name(self, url):
        return url.split("/v1/", 1)[1]

    def post(self, url, **kwargs):
        if url.endswith(":runQuery"):
            where = kwargs["json"]["structuredQuery"]["where"]["fieldFilter"]
            collection = kwargs["json"]["structuredQuery"]["from"][0]["collectionId"]
            value = where["value"]["stringValue"]
            rows = [
                {"document": {"name": name}}
                for name, fields in self.docs.items()
                if name.startswith(f"{self.base}/{collection}/")
                and name.count("/") == f"{self.base}/{collection}/x".count("/")
                and fields.get(where["field"]["fieldPath"]) == value
            ]
            return httpx.Response(200, json=rows, request=httpx.Request("POST", url))
        if url.endswith(":listCollectionIds"):
            parent = self._url_name(url.removesuffix(":listCollectionIds"))
            depth = parent.count("/") + 1
            ids = sorted(
                {name.split("/")[depth] for name in self.docs if name.startswith(parent + "/") and name.count("/") > depth}
            )
            return httpx.Response(200, json={"collectionIds": ids}, request=httpx.Request("POST", url))
        raise AssertionError(url)

    def get(self, url, **kwargs):
        parent = self._url_name(url)
        depth = parent.count("/") + 1
        names = sorted({"/".join(name.split("/")[: depth + 1]) for name in self.docs if name.startswith(parent + "/")})
        return httpx.Response(200, json={"documents": [{"name": n} for n in names]}, request=httpx.Request("GET", url))

    def delete(self, url, **kwargs):
        self.docs.pop(self._url_name(url), None)
        return httpx.Response(200, json={}, request=httpx.Request("DELETE", url))


def test_firestore_data_of_the_customer_is_deleted_and_others_kept(monkeypatch):
    from app.core.config import get_settings
    from app.services import firebase

    monkeypatch.setattr(get_settings(), "firebase_project_id", "demo-test")
    monkeypatch.setattr(firebase, "_admin_headers", lambda: {})
    base = "projects/demo-test/databases/(default)/documents"
    fake = FakeFirestore(base)
    fake.add("users/u1", name="Ali")
    fake.add("users/u1/notifications/n1", title="Hi")
    fake.add("orders/o1", userId="u1")
    fake.add("orders/o2", userId="u2")
    fake.add("conversations/c1", userId="u1")
    fake.add("conversations/c1/messages/m1", text="hello")
    # Attachment parts only: their parent document does not exist itself.
    fake.add("conversations/c1/attachments/a1/parts/0", data="...")
    fake.add("conversations/c2", userId="u2")
    fake.add("users/u2", name="Sara")
    monkeypatch.setattr(firestore_admin.httpx, "post", fake.post)
    monkeypatch.setattr(firestore_admin.httpx, "get", fake.get)
    monkeypatch.setattr(firestore_admin.httpx, "delete", fake.delete)

    firestore_admin.delete_user_data("u1")

    assert sorted(fake.docs) == sorted(
        [f"{base}/orders/o2", f"{base}/conversations/c2", f"{base}/users/u2"]
    )
