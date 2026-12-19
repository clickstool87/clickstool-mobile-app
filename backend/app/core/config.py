from functools import lru_cache

from pydantic import model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

DEFAULT_JWT_SECRET = "local-development-only-change-me"


class Settings(BaseSettings):
    app_env: str = "development"
    database_url: str = "sqlite:///./clicksone.db"
    jwt_secret_key: str = DEFAULT_JWT_SECRET
    access_token_expire_minutes: int = 60
    reset_token_expire_minutes: int = 15
    cors_origins: str = "http://localhost:3000,http://127.0.0.1:3000"
    # Links in emails open this app URL (Flutter web uses /#/ routes).
    frontend_base_url: str = "http://127.0.0.1:3000"
    # SMTP delivery. With MAIL_HOST empty, mail stays in the local mail_outbox table.
    mail_host: str = ""
    mail_port: int = 587
    mail_username: str = ""
    mail_password: str = ""
    mail_from: str = ""
    mail_use_tls: bool = True
    mail_timeout_seconds: float = 6.0
    email_code_expire_minutes: int = 10
    email_code_max_attempts: int = 5
    email_code_resend_seconds: int = 60

    # In-app purchases: the Authorization value RevenueCat sends to
    # /api/v1/payments/revenuecat. Empty = webhook off.
    revenuecat_webhook_secret: str = ""

    # Request limits (throttling). `*_per_ip` counts every request from one
    # address; `*_per_email` counts one account. Windows are in seconds.
    rate_limit_enabled: bool = True
    login_per_ip: int = 10
    login_ip_window_seconds: int = 60
    login_failures_per_email: int = 5
    login_failure_window_seconds: int = 900
    signup_per_ip: int = 10
    signup_window_seconds: int = 3600
    reset_per_email: int = 3
    reset_per_ip: int = 10
    reset_window_seconds: int = 3600
    resend_per_email: int = 5
    resend_window_seconds: int = 3600
    verify_per_ip: int = 20
    verify_window_seconds: int = 600
    session_per_ip: int = 30
    session_window_seconds: int = 60

    # Firebase Authentication. Empty FIREBASE_PROJECT_ID = Firebase off (FastAPI-only auth).
    firebase_project_id: str = ""
    # Web API key: used to ask Firebase to send its password-reset email.
    firebase_web_api_key: str = ""
    # Service account JSON file, for server-side updates (mark email verified).
    firebase_credentials_file: str = ""
    # host:port of the local Firebase Auth Emulator. Development only.
    firebase_auth_emulator_host: str = ""

    @model_validator(mode="after")
    def _require_strong_secret_outside_development(self) -> "Settings":
        """Outside development the server refuses to start with the default or a
        short JWT secret, since anyone could then forge sign-in tokens."""
        if self.app_env.strip().lower() not in {"development", "test"}:
            key = self.jwt_secret_key.strip()
            if key == DEFAULT_JWT_SECRET or len(key) < 32:
                raise ValueError(
                    "JWT_SECRET_KEY must be set to a random value of at least 32 characters "
                    f"when APP_ENV is '{self.app_env}'."
                )
        return self

    @property
    def firebase_enabled(self) -> bool:
        return bool(self.firebase_project_id.strip())

    @property
    def smtp_enabled(self) -> bool:
        return bool(self.mail_host.strip())

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    @property
    def cors_origin_list(self) -> list[str]:
        if self.cors_origins.strip() == "*":
            return ["*"]
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
