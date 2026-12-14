from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_env: str = "development"
    database_url: str = "sqlite:///./clicksone.db"
    jwt_secret_key: str = "local-development-only-change-me"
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

    # Firebase Authentication. Empty FIREBASE_PROJECT_ID = Firebase off (FastAPI-only auth).
    firebase_project_id: str = ""
    # Web API key: used to ask Firebase to send its password-reset email.
    firebase_web_api_key: str = ""
    # Service account JSON file, for server-side updates (mark email verified).
    firebase_credentials_file: str = ""
    # host:port of the local Firebase Auth Emulator. Development only.
    firebase_auth_emulator_host: str = ""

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
