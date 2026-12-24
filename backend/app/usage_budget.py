"""Process-local daily request guard; keep one API replica until shared metering exists."""
from datetime import datetime, timezone
from threading import Lock
from backend.app.config import settings

_lock = Lock()
_day = None
_count = 0

class AIBudgetExceeded(RuntimeError):
    pass

def reserve_ai_call() -> None:
    global _day, _count
    today = datetime.now(timezone.utc).date()
    with _lock:
        if _day != today:
            _day, _count = today, 0
        if settings.ai_daily_call_limit <= 0 or _count >= settings.ai_daily_call_limit:
            raise AIBudgetExceeded("Daily AI request allowance reached. Try again after the UTC day resets.")
        _count += 1
