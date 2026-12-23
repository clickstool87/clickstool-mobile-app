from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.security import decode_access_token
from ..db import get_db
from ..models import User

bearer_scheme = HTTPBearer(auto_error=False)

# Emails of deleted or replaced accounts: deleted-<id>@accounts.clicksone.invalid
RETIRED_EMAIL_DOMAIN = "@accounts.clicksone.invalid"


def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    db: Session = Depends(get_db),
) -> User:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Authentication required")
    try:
        subject = decode_access_token(credentials.credentials)
        user = db.scalar(select(User).where(User.id == int(subject)))
    except Exception:
        user = None
    # A deleted (or replaced) account keeps an empty placeholder row; its old
    # tokens must not open it.
    if user is None or user.email.endswith(RETIRED_EMAIL_DOMAIN):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired token")
    return user
