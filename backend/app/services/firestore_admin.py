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
