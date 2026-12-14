import re

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator


def validate_password_policy(value: str) -> str:
    missing: list[str] = []
    if len(value) < 8:
        missing.append('at least 8 characters')
    if not re.search(r'[a-z]', value):
        missing.append('one lowercase letter')
    if not re.search(r'[A-Z]', value):
        missing.append('one uppercase letter')
    if not re.search(r'\d', value):
        missing.append('one digit')
    if not re.search(r'[^A-Za-z0-9]', value):
        missing.append('one special character')
    if missing:
        raise ValueError(f"Password needs {', '.join(missing)}")
    return value


class UserSummary(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    email: EmailStr
    name: str


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1)


class SignupRequest(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    # Present when the app created the account in Firebase first; links the two.
    firebase_id_token: str | None = Field(default=None, max_length=8192)

    @field_validator('password')
    @classmethod
    def password_policy(cls, value: str) -> str:
        return validate_password_policy(value)


class SignupResponse(BaseModel):
    message: str
    user: UserSummary
    verification_required: bool = False
    # False when the code email could not be delivered; the app then offers Resend right away.
    code_sent: bool = True


class EmailVerificationRequest(BaseModel):
    email: EmailStr
    code: str = Field(pattern=r'^\d{6}$')


class EmailVerificationResend(BaseModel):
    email: EmailStr


class FirebaseSessionRequest(BaseModel):
    id_token: str = Field(min_length=20, max_length=8192)


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_in: int
    user: UserSummary


class PasswordResetRequest(BaseModel):
    email: EmailStr


class PasswordResetResponse(BaseModel):
    message: str


class PasswordResetConfirm(BaseModel):
    token: str = Field(min_length=16)
    password: str = Field(min_length=8)

    @field_validator('password')
    @classmethod
    def password_policy(cls, value: str) -> str:
        return validate_password_policy(value)
