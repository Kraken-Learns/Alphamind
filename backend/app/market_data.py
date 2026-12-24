from datetime import datetime, timezone
from time import monotonic
import re
import httpx
from backend.app.config import settings

BASE_URL = "https://api.twelvedata.com/time_series"
_TICKER_PATTERN = re.compile(r"^[A-Z][A-Z0-9.-]{0,14}$")
_VALID_HORIZONS = {"intraday", "swing"}
_cache: dict[tuple[str, str, str], tuple[float, dict]] = {}

class MarketDataUnavailable(RuntimeError):
    pass

async def fetch_bars(ticker: str, market: str, horizon: str) -> dict:
    """Fetch US-equity OHLCV; bounded in-process TTL cache; never substitutes synthetic data."""
    symbol = ticker.strip().upper()
    if not _TICKER_PATTERN.fullmatch(symbol):
        raise ValueError("Ticker must be a valid US symbol containing 1–15 letters, digits, dots or hyphens.")
    if market != "US":
        raise MarketDataUnavailable("AlphaMind currently supports US equities only.")
    if horizon not in _VALID_HORIZONS:
        raise ValueError("Horizon must be either 'intraday' or 'swing'.")
    if not settings.twelvedata_api_key:
        raise MarketDataUnavailable("TWELVEDATA_API_KEY is not configured; live analysis is disabled.")
    key = (symbol, market, horizon)
    now = monotonic()
    cached = _cache.get(key)
    if cached and cached[0] > now:
        return cached[1]
    interval = "5min" if horizon == "intraday" else "1day"
    params = {"symbol": symbol, "interval": interval, "outputsize": 100, "apikey": settings.twelvedata_api_key, "format": "JSON", "timezone": "UTC"}
    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(BASE_URL, params=params)
            response.raise_for_status()
            payload = response.json()
    except (httpx.HTTPError, ValueError) as exc:
        raise MarketDataUnavailable(f"Twelve Data request failed: {type(exc).__name__}") from exc
    if "values" not in payload:
        raise MarketDataUnavailable(str(payload.get("message") or payload.get("code") or "Provider returned no OHLCV values"))
    bars = []
    for item in reversed(payload["values"]):
        try:
            bars.append({"datetime": item["datetime"], "open": float(item["open"]), "high": float(item["high"]), "low": float(item["low"]), "close": float(item["close"]), "volume": float(item.get("volume") or 0)})
        except (KeyError, TypeError, ValueError):
            continue
    if len(bars) < 20:
        raise MarketDataUnavailable(f"Insufficient valid bars from provider ({len(bars)} received; 20 required).")
    result = {"provider": "Twelve Data", "interval": interval, "market": market, "ticker": symbol, "retrieved_at": datetime.now(timezone.utc).isoformat(), "latest_bar_at": bars[-1]["datetime"], "bars": bars}
    ttl = settings.market_data_cache_ttl_intraday if horizon == "intraday" else settings.market_data_cache_ttl_swing
    _cache[key] = (now + max(0, ttl), result)
    if len(_cache) > max(1, settings.market_data_cache_max_entries):
        oldest = min(_cache, key=lambda item: _cache[item][0])
        _cache.pop(oldest, None)
    return result
