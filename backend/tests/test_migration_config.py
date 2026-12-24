from pathlib import Path

from alembic.config import Config
from alembic.script import ScriptDirectory

from backend.app.accounts import Base


def test_alembic_configuration_loads_current_orm_metadata():
    config_path = Path(__file__).resolve().parents[1] / "alembic.ini"
    config = Config(str(config_path))
    scripts = ScriptDirectory.from_config(config)

    assert config.get_main_option("script_location").endswith("/backend/alembic")
    assert scripts.get_heads() == []
    assert {
        "users",
        "research_runs",
        "auth_login_attempts",
        "auth_sessions",
        "watchlist_items",
    }.issubset(Base.metadata.tables)
