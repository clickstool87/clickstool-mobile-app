"""Firebase Authentication on the server.

Firebase proves who a person is; FastAPI still decides what they may see. This module:

* verifies Firebase ID tokens (signature, audience, issuer, expiry);
* creates the Firebase account only after the email code (OTP) was checked, so an
  unverified email is never saved in Firebase;
* checks whether an account still exists, so an email whose Firebase account was
  deleted can sign up again;
* marks an account's email as verified in Firebase (accounts linked before this flow);
* makes password-reset links for Firebase-managed accounts (the API emails them).

Production uses Google's public keys and a service account. With
FIREBASE_AUTH_EMULATOR_HOST set (development only) it talks to the local
Firebase Auth Emulator, whose tokens are unsigned. Tokens and keys are never logged.
"""

from dataclasses import dataclass
import json
import logging
import time

import httpx
import jwt

from ..core.config import get_settings

logger = logging.getLogger("clicksone.firebase")

JWKS_URL = "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com"
TOKEN_SCOPE = "https://www.googleapis.com/auth/identitytoolkit https://www.googleapis.com/auth/cloud-platform"
_jwks_client: jwt.PyJWKClient | None = None
_access_token: tuple[str, float] | None = None


class FirebaseError(Exception):
    """A Firebase call failed or a token was not acceptable. The message holds no secrets."""


@dataclass(frozen=True)
class FirebaseIdentity:
    uid: str
    email: str
    email_verified: bool
    # How the person signed in to Firebase, e.g. "password" or "google.com".
    sign_in_provider: str = ""
    name: str = ""


def _emulator_host() -> str | None:
    settings = get_settings()
    host = settings.firebase_auth_emulator_host.strip()
    if not host:
        return None
    if settings.app_env != "development":
        raise FirebaseError("The Firebase Auth Emulator is only allowed in development")
    return host


def _api_base() -> str:
    host = _emulator_host()
    return f"http://{host}/identitytoolkit.googleapis.com" if host else "https://identitytoolkit.googleapis.com"


def verify_id_token(id_token: str) -> FirebaseIdentity:
    """Check a Firebase ID token and return who it belongs to."""
    settings = get_settings()
    if not settings.firebase_enabled:
        raise FirebaseError("Firebase is not configured on the server")
    project = settings.firebase_project_id
    try:
        if _emulator_host():
            # Emulator tokens are unsigned; audience, issuer and expiry are still checked.
            claims = jwt.decode(id_token, options={"verify_signature": False, "verify_exp": True})
            if claims.get("aud") != project or claims.get("iss") != f"https://securetoken.google.com/{project}":
                raise jwt.InvalidTokenError("wrong audience or issuer")
        else:
            global _jwks_client
            if _jwks_client is None:
                _jwks_client = jwt.PyJWKClient(JWKS_URL, cache_keys=True)
            key = _jwks_client.get_signing_key_from_jwt(id_token).key
            claims = jwt.decode(
                id_token,
                key,
                algorithms=["RS256"],
                audience=project,
                issuer=f"https://securetoken.google.com/{project}",
                options={"require": ["exp", "iat", "sub"]},
            )
    except (jwt.PyJWTError, httpx.HTTPError) as error:
        raise FirebaseError(f"Firebase token rejected: {type(error).__name__}") from None
    uid, email = claims.get("sub") or "", (claims.get("email") or "").lower()
    if not uid or not email:
        raise FirebaseError("Firebase token has no user or email")
    provider = (claims.get("firebase") or {}).get("sign_in_provider") or ""
    return FirebaseIdentity(
        uid=uid,
        email=email,
        email_verified=bool(claims.get("email_verified")),
        sign_in_provider=provider,
        name=(claims.get("name") or "").strip(),
    )


def _admin_headers() -> dict[str, str]:
    """Authorization for admin calls: a service-account OAuth token, or 'owner' on the emulator."""
    if _emulator_host():
        return {"Authorization": "Bearer owner"}
    global _access_token
    if _access_token and _access_token[1] - 60 > time.time():
        return {"Authorization": f"Bearer {_access_token[0]}"}
    path = get_settings().firebase_credentials_file
    if not path:
        raise FirebaseError("FIREBASE_CREDENTIALS_FILE is not set")
    try:
        with open(path, encoding="utf-8") as handle:
            account = json.load(handle)
        now = int(time.time())
        assertion = jwt.encode(
            {
                "iss": account["client_email"],
                "scope": TOKEN_SCOPE,
                "aud": account["token_uri"],
                "iat": now,
                "exp": now + 3600,
            },
            account["private_key"],
            algorithm="RS256",
        )
        response = httpx.post(
            account["token_uri"],
            data={"grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer", "assertion": assertion},
            timeout=10,
        )
        response.raise_for_status()
        body = response.json()
    except (OSError, KeyError, ValueError, jwt.PyJWTError, httpx.HTTPError) as error:
        raise FirebaseError(f"Firebase service account login failed: {type(error).__name__}") from None
    _access_token = (body["access_token"], time.time() + int(body.get("expires_in", 3600)))
    return {"Authorization": f"Bearer {_access_token[0]}"}


def mark_email_verified(uid: str) -> None:
    """Set emailVerified=true in Firebase after FastAPI has checked the OTP."""
    project = get_settings().firebase_project_id
    try:
        response = httpx.post(
            f"{_api_base()}/v1/projects/{project}/accounts:update",
            headers=_admin_headers(),
            json={"localId": uid, "emailVerified": True},
            timeout=10,
        )
        response.raise_for_status()
    except httpx.HTTPError as error:
        status = getattr(getattr(error, "response", None), "status_code", None)
        logger.warning("Firebase accounts:update failed: %s %s", type(error).__name__, status or "")
        raise FirebaseError("Could not update the Firebase account") from None


def send_password_reset_email(email: str) -> None:
    """Ask Firebase to email its own password-reset link to a Firebase-managed account."""
    settings = get_settings()
    if not settings.firebase_web_api_key:
        raise FirebaseError("FIREBASE_WEB_API_KEY is not set")
    try:
        response = httpx.post(
            f"{_api_base()}/v1/accounts:sendOobCode",
            params={"key": settings.firebase_web_api_key},
            json={"requestType": "PASSWORD_RESET", "email": email},
            timeout=10,
        )
        response.raise_for_status()
    except httpx.HTTPError as error:
        status = getattr(getattr(error, "response", None), "status_code", None)
        logger.warning("Firebase sendOobCode failed: %s %s", type(error).__name__, status or "")
        raise FirebaseError("Could not send the Firebase reset email") from None


def _admin_post(path: str, body: dict, action: str) -> dict:
    """POST an admin call for this project; returns the JSON body."""
    project = get_settings().firebase_project_id
    try:
        response = httpx.post(
            f"{_api_base()}/v1/projects/{project}/{path}",
            headers=_admin_headers(),
            json=body,
            timeout=10,
        )
        response.raise_for_status()
        return response.json() if response.content else {}
    except (httpx.HTTPError, ValueError) as error:
        status = getattr(getattr(error, "response", None), "status_code", None)
        logger.warning("Firebase %s failed: %s %s", action, type(error).__name__, status or "")
        raise FirebaseError(f"Could not {action} the Firebase account") from None


def account_exists(uid: str) -> bool:
    """True if the Firebase account is still there (it may have been deleted in the console)."""
    return bool(_admin_post("accounts:lookup", {"localId": [uid]}, "look up").get("users"))


def uid_for_email(email: str) -> str | None:
    """The Firebase account that uses this email, if any."""
    users = _admin_post("accounts:lookup", {"email": [email]}, "look up").get("users") or []
    return users[0].get("localId") if users else None


def create_verified_account(email: str, password: str, name: str) -> str:
    """Create a Firebase account whose email is already verified (the OTP was checked). Returns its uid."""
    body = {"email": email, "password": password, "emailVerified": True, "displayName": name}
    uid = _admin_post("accounts", body, "create").get("localId")
    if not uid:
        raise FirebaseError("Firebase did not return the new account")
    return uid


def password_reset_link(email: str) -> str:
    """A Firebase password-reset link for this account, made with the service account.

    Firebase sends no email for this: the API emails the link itself over SMTP,
    because Firebase's own sender (noreply@<project>.firebaseapp.com) often
    never reaches Yahoo or Outlook inboxes.
    """
    body = {"requestType": "PASSWORD_RESET", "email": email, "returnOobLink": True}
    link = _admin_post("accounts:sendOobCode", body, "make a reset link for").get("oobLink")
    if not link:
        raise FirebaseError("Firebase did not return a reset link")
    return link


def delete_account(uid: str) -> None:
    _admin_post("accounts:delete", {"localId": uid}, "delete")
