"""RevenueCat webhook: only RevenueCat (with the secret) can mark an order paid."""

import pytest

from app.api import payments
from app.core.config import get_settings

URL = "/api/v1/payments/revenuecat"
ORDER = ("projects/p/databases/(default)/documents/orders/o1", {
    "userId": "uid-1",
    "paymentProductId": "branding_identity_business",
    "paymentStatus": "verifying",
})


def event(kind="NON_RENEWING_PURCHASE", **changes):
    body = {
        "type": kind,
        "app_user_id": "uid-1",
        "product_id": "branding_identity_business",
        "transaction_id": "GPA.1234",
        "environment": "SANDBOX",
    }
    body.update(changes)
    return {"event": body}


@pytest.fixture
def store(monkeypatch):
    monkeypatch.setattr(get_settings(), "revenuecat_webhook_secret", "hook-secret")
    calls = {"updated": []}
    found = {"order": ORDER}

    def find(transaction_id):
        calls["looked_up"] = transaction_id
        return found["order"]

    monkeypatch.setattr(payments.firestore_admin, "find_order_by_transaction", find)
    monkeypatch.setattr(
        payments.firestore_admin,
        "set_payment_status",
        lambda name, status, env: calls["updated"].append((name, status, env)),
    )
    return calls, found


AUTH = {"Authorization": "Bearer hook-secret"}


def test_off_without_a_secret(client):
    assert client.post(URL, json=event(), headers=AUTH).status_code == 404


def test_wrong_secret_is_refused(client, store):
    calls, _ = store
    response = client.post(URL, json=event(), headers={"Authorization": "Bearer nope"})
    assert response.status_code == 401
    assert calls["updated"] == []


def test_a_confirmed_purchase_marks_the_order_paid(client, store):
    calls, _ = store
    response = client.post(URL, json=event(), headers=AUTH)
    assert response.status_code == 200
    assert calls["looked_up"] == "GPA.1234"
    assert calls["updated"] == [(ORDER[0], "paid", "SANDBOX")]


def test_a_refund_marks_the_order_refunded(client, store):
    calls, _ = store
    assert client.post(URL, json=event("CANCELLATION"), headers=AUTH).json() == {"status": "refunded"}
    assert calls["updated"][0][1] == "refunded"


def test_other_events_are_ignored(client, store):
    calls, _ = store
    assert client.post(URL, json=event("TEST"), headers=AUTH).json() == {"status": "ignored"}
    assert calls["updated"] == []


def test_an_order_not_saved_yet_asks_for_a_retry(client, store):
    calls, found = store
    found["order"] = None
    assert client.post(URL, json=event(), headers=AUTH).status_code == 503
    assert calls["updated"] == []


@pytest.mark.parametrize("change", [{"app_user_id": "someone-else"}, {"product_id": "other_product"}])
def test_a_purchase_for_another_user_or_product_is_refused(client, store, change):
    calls, _ = store
    assert client.post(URL, json=event(**change), headers=AUTH).status_code == 409
    assert calls["updated"] == []
