from fastapi import APIRouter, Depends

from .deps import get_current_user
from ..models import User
from ..schemas.profile import ProfileResponse

router = APIRouter(prefix="/profile", tags=["profile"])


@router.get("/me", response_model=ProfileResponse)
def get_profile(user: User = Depends(get_current_user)) -> ProfileResponse:
    return ProfileResponse(
        id=user.id,
        email=user.email,
        name=user.name,
        location=user.location,
        services=user.services,
    )
