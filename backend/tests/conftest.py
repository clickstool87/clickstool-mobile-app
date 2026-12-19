import os
from pathlib import Path

TEST_DB = Path(__file__).parent / "test_clicksone.db"
os.environ["DATABASE_URL"] = f"sqlite:///{TEST_DB.as_posix()}"
os.environ["JWT_SECRET_KEY"] = "test-secret-with-at-least-32-bytes"
os.environ["APP_ENV"] = "development"
# Tests always use the local mail_outbox transport, even if backend/.env has real SMTP settings.
os.environ["MAIL_HOST"] = ""
os.environ["FRONTEND_BASE_URL"] = "http://127.0.0.1:3000"
# Firebase stays off unless a test turns it on, whatever backend/.env says.
for _name in ("FIREBASE_PROJECT_ID", "FIREBASE_WEB_API_KEY", "FIREBASE_CREDENTIALS_FILE", "FIREBASE_AUTH_EMULATOR_HOST"):
    os.environ[_name] = ""

import pytest
from fastapi.testclient import TestClient

from app.core.rate_limit import limiter
from app.db import Base, SessionLocal, engine
from app.main import app
from app.seed import seed


@pytest.fixture(autouse=True)
def reset_database():
    limiter.reset()
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)
    seed()
    yield
    Base.metadata.drop_all(bind=engine)


@pytest.fixture
def client():
    with TestClient(app) as test_client:
        yield test_client


@pytest.fixture
def db():
    with SessionLocal() as session:
        yield session
