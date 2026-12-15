from pydantic import BaseModel, ConfigDict, EmailStr


class ServiceResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    price: str
    status: str
    icon: str
    status_color: int


class ProfileResponse(BaseModel):
    id: int
    email: EmailStr
    name: str
    location: str
    services: list[ServiceResponse]
