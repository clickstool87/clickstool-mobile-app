"""Minimal Firestore admin calls over REST, with the same service-account
token the Firebase helpers use. Admin calls bypass the security rules, which
is how the backend (and only the backend) marks an order as paid."""

from datetime import datetime, timezone

import httpx

from ..core.config import get_settings
from . import firebase
from .firebase import FirebaseError

FIRESTORE = "https://firestore.googleapis.com/v1"


def _documents() -> str:
    project = get_settings().firebase_project_id
    if not project:
        raise FirebaseError("FIREBASE_PROJECT_ID is not set")
    return f"{FIRESTORE}/projects/{project}/databases/(default)/documents"


def _plain(fields: dict) -> dict:
    """Firestore REST values ({"stringValue": "x"}) to plain Python values."""
    out = {}
    for key, value in fields.items():
        if "stringValue" in value:
            out[key] = value["stringValue"]
        elif "integerValue" in value:
            out[key] = int(value["integerValue"])
        elif "doubleValue" in value:
            out[key] = value["doubleValue"]
        elif "booleanValue" in value:
            out[key] = value["booleanValue"]
        elif "timestampValue" in value:
            out[key] = value["timestampValue"]
    return out


def find_order_by_transaction(transaction_id: str) -> tuple[str, dict] | None:
    """The order (document name, fields) saved with this store transaction id."""
    query = {
        "structuredQuery": {
            "from": [{"collectionId": "orders"}],
            "where": {
                "fieldFilter": {
                    "field": {"fieldPath": "paymentTransactionId"},
                    "op": "EQUAL",
                    "value": {"stringValue": transaction_id},
                }
            },
            "limit": 1,
        }
    }
    try:
        response = httpx.post(
            f"{_documents()}:runQuery",
            json=query,
            headers=firebase._admin_headers(),
            timeout=10,
        )
        response.raise_for_status()
    except httpx.HTTPError as error:
        raise FirebaseError(f"Firestore query failed: {type(error).__name__}") from None
    for row in response.json():
        document = row.get("document")
        if document:
            return document["name"], _plain(document.get("fields", {}))
    return None


def set_payment_status(document_name: str, status: str, environment: str) -> None:
    """Set paymentStatus (paid / refunded) on an order document."""
    now = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
    fields = {
        "paymentStatus": {"stringValue": status},
        "paymentEnvironment": {"stringValue": environment},
        "paymentUpdatedAt": {"timestampValue": now},
        "updatedAt": {"timestampValue": now},
    }
    mask = "&".join(f"updateMask.fieldPaths={name}" for name in fields)
    try:
        response = httpx.patch(
            f"{FIRESTORE}/{document_name}?{mask}",
            json={"fields": fields},
            headers=firebase._admin_headers(),
            timeout=10,
        )
        response.raise_for_status()
    except httpx.HTTPError as error:
        raise FirebaseError(f"Firestore update failed: {type(error).__name__}") from None


def set_team_member(uid: str, *, email: str, name: str, role: str, active: bool) -> None:
    """Turn CSR dashboard access on (or off) for a Firebase account: the
    `team/{uid}` document the security rules check."""
    now = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
    fields = {
        "email": {"stringValue": email},
        "name": {"stringValue": name},
        "role": {"stringValue": role},
        "active": {"booleanValue": active},
        "updatedAt": {"timestampValue": now},
    }
    try:
        response = httpx.patch(
            f"{_documents()}/team/{uid}",
            json={"fields": fields},
            headers=firebase._admin_headers(),
            timeout=10,
        )
        response.raise_for_status()
    except httpx.HTTPError as error:
        raise FirebaseError(f"Firestore update failed: {type(error).__name__}") from None


def set_team_active(uid: str, active: bool) -> None:
    """Switch an existing team member's access on or off, keeping the rest."""
    now = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
    fields = {"active": {"booleanValue": active}, "updatedAt": {"timestampValue": now}}
    mask = "&".join(f"updateMask.fieldPaths={name}" for name in fields)
    try:
        response = httpx.patch(
            f"{_documents()}/team/{uid}?{mask}",
            json={"fields": fields},
            headers=firebase._admin_headers(),
            timeout=10,
        )
        response.raise_for_status()
    except httpx.HTTPError as error:
        raise FirebaseError(f"Firestore update failed: {type(error).__name__}") from None


def remove_team_member(uid: str) -> None:
    """Take CSR dashboard access away completely."""
    try:
        response = httpx.delete(
            f"{_documents()}/team/{uid}", headers=firebase._admin_headers(), timeout=10
        )
        response.raise_for_status()
    except httpx.HTTPError as error:
        raise FirebaseError(f"Firestore delete failed: {type(error).__name__}") from None


def invite_team_member(email: str, *, name: str, role: str, invited_by: str) -> None:
    """Add an email as a CSR or admin before they have an account: the
    `teamInvites/{email}` document the dashboard turns into access the first
    time they sign in with that (verified) email."""
    now = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
    fields = {
        "email": {"stringValue": email},
        "name": {"stringValue": name},
        "role": {"stringValue": role},
        "active": {"booleanValue": True},
        "invitedBy": {"stringValue": invited_by},
        "createdAt": {"timestampValue": now},
    }
    try:
        response = httpx.patch(
            f"{_documents()}/teamInvites/{email}",
            json={"fields": fields},
            headers=firebase._admin_headers(),
            timeout=10,
        )
        response.raise_for_status()
    except httpx.HTTPError as error:
        raise FirebaseError(f"Firestore update failed: {type(error).__name__}") from None


def _base_name() -> str:
    """"projects/<p>/databases/(default)/documents", the root of every document name."""
    return _documents().removeprefix(f"{FIRESTORE}/")


def _check(response: httpx.Response, *, missing_ok: bool = False) -> None:
    if missing_ok and response.status_code == 404:
        return
    response.raise_for_status()


def _names_where(collection: str, field: str, value: str) -> list[str]:
    """Names of the documents in [collection] whose [field] equals [value]."""
    query = {
        "structuredQuery": {
            "from": [{"collectionId": collection}],
            "where": {
                "fieldFilter": {
                    "field": {"fieldPath": field},
                    "op": "EQUAL",
                    "value": {"stringValue": value},
                }
            },
            "select": {"fields": [{"fieldPath": "__name__"}]},
        }
    }
    response = httpx.post(f"{_documents()}:runQuery", json=query, headers=firebase._admin_headers(), timeout=20)
    _check(response)
    return [row["document"]["name"] for row in response.json() if "document" in row]


def _delete_tree(name: str) -> None:
    """Delete a document and everything under it (Firestore keeps subcollections
    when a document is deleted, so they are deleted first). Documents that only
    exist as a parent of a subcollection are found with showMissing."""
    headers = firebase._admin_headers()
    url = f"{FIRESTORE}/{name}"
    response = httpx.post(f"{url}:listCollectionIds", json={"pageSize": 100}, headers=headers, timeout=20)
    _check(response, missing_ok=True)
    collections = response.json().get("collectionIds", []) if response.status_code != 404 else []
    for collection in collections:
        page = None
        while True:
            params = {"pageSize": 300, "showMissing": "true", "mask.fieldPaths": "__name__"}
            if page:
                params["pageToken"] = page
            listed = httpx.get(f"{url}/{collection}", params=params, headers=headers, timeout=20)
            _check(listed)
            body = listed.json()
            for document in body.get("documents", []):
                _delete_tree(document["name"])
            page = body.get("nextPageToken")
            if not page:
                break
    _check(httpx.delete(url, headers=headers, timeout=20), missing_ok=True)


def delete_user_data(uid: str) -> int:
    """Delete everything in Firestore that belongs to this customer: their
    profile and notifications, orders, chats (messages and attachments) and any
    team access. Returns how many top-level documents were removed."""
    try:
        base = _base_name()
        roots = [f"{base}/users/{uid}", f"{base}/team/{uid}"]
        roots += _names_where("orders", "userId", uid)
        roots += _names_where("conversations", "userId", uid)
        for name in roots:
            _delete_tree(name)
        return len(roots)
    except (httpx.HTTPError, ValueError, KeyError) as error:
        raise FirebaseError(f"Firestore delete failed: {type(error).__name__}") from None
