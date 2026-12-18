"""Application settings, read from environment variables or the .env file."""

from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict

DEV_JWT_SECRET = "dev-only-secret-change-me-before-deploying"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "Nbot AI API"
    app_version: str = "1.0.0"
    app_env: str = "development"
    log_level: str = "INFO"
    cors_origins: str = ""

    database_url: str = "postgresql+psycopg://nbot:nbot@localhost:5432/nbot"

    jwt_secret: str = DEV_JWT_SECRET
    jwt_algorithm: str = "HS256"
    jwt_expire_minutes: int = 60 * 24 * 7  # 7 days

    # AI assistant. Empty key = the assistant is switched off (the rest of the app still works).
    anthropic_api_key: str = ""
    assistant_model: str = "claude-opus-5-5"

    @property
    def cors_origin_regex(self) -> str | None:
        """In development, allow the Flutter web dev server (localhost on any port)."""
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


@lru_cache
def get_settings() -> Settings:
    return Settings()
