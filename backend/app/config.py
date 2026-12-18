"""Application settings, read from environment variables or the .env file."""

from functools import lru_cache

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

DEV_JWT_SECRET = "dev-only-secret-change-me-before-deploying"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "Nbot AI API"
    app_version: str = "1.0.0"
    app_env: str = "development"
    log_level: str = "INFO"
    cors_origins: str = ""
    # Extra web origins allowed as a regular expression. Empty = only localhost in development.
    cors_origin_regex_extra: str = ""

    database_url: str = "postgresql+psycopg://nbot:nbot@localhost:5432/nbot"

    jwt_secret: str = DEV_JWT_SECRET
    jwt_algorithm: str = "HS256"
    jwt_expire_minutes: int = 60 * 24 * 7  # 7 days

    # Single-owner mode: the secret the app sends once to get in (no sign-up, no password).
    # When set, sign-up is closed, so nobody else can create an account on your server.
    owner_key: str = ""

    # AI assistant. Empty key = the assistant is switched off (the rest of the app still works).
    # gemini: Google's Gemini, has a free tier. anthropic: Claude, paid.
    # "auto": Groq when GROQ_API_KEY is set (fastest), otherwise Gemini. Or "groq", "gemini", "anthropic".
    ai_provider: str = "auto"
    groq_api_key: str = ""
    groq_model: str = "openai/gpt-oss-120b"
    gemini_api_key: str = ""
    gemini_model: str = "gemini-3.6-flash"
    anthropic_api_key: str = ""
    assistant_model: str = "claude-opus-5-5"

    @field_validator("gemini_api_key", "anthropic_api_key", "owner_key", "gemini_model", "groq_api_key", "groq_model", "ai_provider")
    @classmethod
    def strip_pasted_value(cls, value: str) -> str:
        """A value pasted into the Render dashboard can carry a space or newline; strip it."""
        return value.strip()

    @field_validator("database_url")
    @classmethod
    def use_psycopg_driver(cls, url: str) -> str:
        """Neon and Render give 'postgresql://...' or 'postgres://...'. SQLAlchemy needs the driver name."""
        for prefix in ("postgres://", "postgresql://"):
            if url.startswith(prefix):
                return "postgresql+psycopg://" + url[len(prefix):]
        return url

    @property
    def cors_origin_regex(self) -> str | None:
        """In development, allow the Flutter web dev server (localhost on any port).
        In production, only what CORS_ORIGIN_REGEX_EXTRA allows."""
        if self.cors_origin_regex_extra:
            return self.cors_origin_regex_extra
        if self.app_env == "development":
            return r"http://(localhost|127\.0\.0\.1)(:\d+)?"
        return None

    @property
    def cors_origin_list(self) -> list[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    def check_production_safety(self) -> None:
        """Refuse to start in production with the development secret."""
        if self.app_env == "production" and self.jwt_secret == DEV_JWT_SECRET:
            raise RuntimeError("Set JWT_SECRET to a long random value before running in production.")
        if self.owner_key and len(self.owner_key) < 12:
            raise RuntimeError("OWNER_KEY is too short. Use at least 12 characters (longer is safer).")


@lru_cache
def get_settings() -> Settings:
    return Settings()
