import os
from pydantic_settings import BaseSettings, SettingsConfigDict

class Settings(BaseSettings):
    openai_api_key: str | None = None
    openai_model: str = "gpt-4.1-mini"
    twelvedata_api_key: str | None = None
    database_url: str = "postgresql+psycopg://alphamind:alphamind_dev@localhost:5432/alphamind"
    redis_url: str = "redis://localhost:6379/0"
    cors_origins: str = "http://localhost:5000,http://localhost:8000,http://localhost:3000"
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

settings = Settings()

# Pydantic reads .env for app settings; the Agents SDK reads the process environment.
if settings.openai_api_key:
    os.environ.setdefault("OPENAI_API_KEY", settings.openai_api_key)
