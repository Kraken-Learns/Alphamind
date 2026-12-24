import os
from pydantic_settings import BaseSettings, SettingsConfigDict

class Settings(BaseSettings):
    openai_api_key: str | None = None
    openai_model: str = "gpt-4.1-mini"
    twelvedata_api_key: str | None = None
    database_url: str | None = None
    jwt_secret_key: str | None = None
    jwt_access_token_expire_minutes: int = 60
    auth_login_max_attempts: int = 5
    auth_login_window_seconds: int = 900
    auth_register_max_attempts: int = 5
    auth_register_window_seconds: int = 3600
    trusted_proxy_cidrs: str = ""
    cors_origins: str = "http://localhost:5000,http://localhost:8000,http://localhost:3000"
    market_data_cache_ttl_intraday: int = 60
    market_data_cache_ttl_swing: int = 900
    market_data_cache_max_entries: int = 256
    ai_daily_call_limit: int = 100
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

settings = Settings()
if settings.openai_api_key:
    os.environ.setdefault("OPENAI_API_KEY", settings.openai_api_key)
