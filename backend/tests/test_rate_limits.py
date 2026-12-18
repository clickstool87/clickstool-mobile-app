"""Request limits on the sign-in endpoints, the production secret check and
the SQLite settings."""

import pytest
from pydantic import ValidationError
from sqlalchemy import text

from app.core.config import DEFAULT_JWT_SECRET, Settings
from app.db import engine

LOGIN = "/api/v1/auth/login"
DEMO = {"email": "demo@clicksone.dev", "password": "Clicksone!123"}


def test_wrong_passwords_pause_the_account_even_for_the_right_one(client):
    for _ in range(5):
        wrong = client.post(LOGIN, json={**DEMO, "password": "Wrong!Pass1"})
        assert wrong.status_code == 401
    blocked = client.post(LOGIN, json=DEMO)
    assert blocked.status_code == 429
    assert "Too many attempts" in blocked.json()["detail"]
    assert int(blocked.headers["Retry-After"]) > 0


def test_a_right_password_clears_earlier_mistakes(client):
    for _ in range(4):
        assert client.post(LOGIN, json={**DEMO, "password": "Wrong!Pass1"}).status_code == 401
    assert client.post(LOGIN, json=DEMO).status_code == 200
    # The count starts again, so four more mistakes are still allowed.
    for _ in range(4):
        assert client.post(LOGIN, json={**DEMO, "password": "Wrong!Pass1"}).status_code == 401
    assert client.post(LOGIN, json=DEMO).status_code == 200


def test_one_address_can_only_try_so_many_logins_a_minute(client):
    codes = [
        client.post(LOGIN, json={"email": f"user{i}@example.com", "password": "Wrong!Pass1"}).status_code
        for i in range(11)
    ]
    assert codes[:10] == [401] * 10
    assert codes[10] == 429


def test_reset_emails_to_one_address_are_limited(client):
    url = "/api/v1/auth/password-reset/request"
    codes = [client.post(url, json={"email": "demo@clicksone.dev"}).status_code for _ in range(4)]
    assert codes == [200, 200, 200, 429]


def test_sign_ups_from_one_address_are_limited(client):
    codes = [
        client.post(
            "/api/v1/auth/signup",
            json={"name": "Test User", "email": f"new{i}@example.com", "password": "Strong!Pass123"},
        ).status_code
        for i in range(11)
    ]
    assert all(code == 201 for code in codes[:10]), codes
    assert codes[10] == 429


def test_code_resends_are_limited_per_email(client, monkeypatch):
    from app.core import config

    # No 60 s wait between resends here, so only the hourly cap applies.
    monkeypatch.setattr(config.get_settings(), "email_code_resend_seconds", 0)
    client.post(
        "/api/v1/auth/signup",
        json={"name": "Test User", "email": "resend@example.com", "password": "Strong!Pass123"},
    )
    url = "/api/v1/auth/verify-email/resend"
    codes = [client.post(url, json={"email": "resend@example.com"}).status_code for _ in range(6)]
    assert codes == [200] * 5 + [429]


def test_limits_can_be_switched_off(client, monkeypatch):
    from app.core import config

    monkeypatch.setattr(config.get_settings(), "rate_limit_enabled", False)
    for _ in range(8):
        assert client.post(LOGIN, json={**DEMO, "password": "Wrong!Pass1"}).status_code == 401
    assert client.post(LOGIN, json=DEMO).status_code == 200


@pytest.mark.parametrize("key", [DEFAULT_JWT_SECRET, "short-secret"])
def test_production_refuses_a_weak_secret(key):
    with pytest.raises(ValidationError, match="JWT_SECRET_KEY"):
        Settings(app_env="production", jwt_secret_key=key, _env_file=None)


def test_production_accepts_a_strong_secret():
    settings = Settings(app_env="production", jwt_secret_key="x" * 48, _env_file=None)
    assert settings.app_env == "production"


def test_development_still_runs_with_the_default_secret():
    settings = Settings(app_env="development", jwt_secret_key=DEFAULT_JWT_SECRET, _env_file=None)
    assert settings.jwt_secret_key == DEFAULT_JWT_SECRET


def test_sqlite_waits_for_locks_and_allows_reads_during_writes():
    with engine.connect() as connection:
        assert connection.execute(text("PRAGMA journal_mode")).scalar().lower() == "wal"
        assert connection.execute(text("PRAGMA busy_timeout")).scalar() == 15000
