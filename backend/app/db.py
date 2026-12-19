from collections.abc import Generator

from sqlalchemy import create_engine, event
from sqlalchemy.orm import DeclarativeBase, Session, sessionmaker

from .core.config import get_settings


class Base(DeclarativeBase):
    pass


settings = get_settings()
is_sqlite = settings.database_url.startswith("sqlite")
# timeout: wait up to 15 s for a busy database instead of failing at once.
connect_args = {"check_same_thread": False, "timeout": 15} if is_sqlite else {}
engine = create_engine(settings.database_url, connect_args=connect_args, future=True)

if is_sqlite:

    @event.listens_for(engine, "connect")
    def _tune_sqlite(dbapi_connection, _record) -> None:
        """WAL lets reads run while a write is going on, so many sign-ins at once
        do not hit "database is locked". busy_timeout waits for a lock instead of
        failing. For real traffic use PostgreSQL by setting DATABASE_URL."""
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA journal_mode=WAL")
        cursor.execute("PRAGMA busy_timeout=15000")
        cursor.execute("PRAGMA synchronous=NORMAL")
        cursor.close()
SessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False, expire_on_commit=False)


def get_db() -> Generator[Session, None, None]:
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
