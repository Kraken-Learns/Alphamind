from datetime import datetime, timezone
import httpx
from backend.app.config import settings

BASE_URL = "https://api.twelvedata.com/time_series"

class MarketDataUnavailable(RuntimeError):
    pass

async def fetch_bars(ticker: str, market: str, horizon: str) -> dict:
    """Fetch licensed-provider OHLCV data. Never silently substitutes synthetic data."""
    if not settings.twelvedata_api_key:
        raise MarketDataUnavailable("TWELVEDATA_API_KEY is not configured; live analysis is disabled.")
    interval = "5min" if horizon == "intraday" else "1day"
    symbol = ticker.upper()
    params = {
        "symbol": symbol,
        "interval": interval,
        "outputsize": 100,
        "apikey": settings.twelvedata_api_key,
        "format": "JSON",
        "timezone": "UTC",
    }
    if market == "UK":
        params["exchange"] = "LSE"
    async with httpx.AsyncClient(timeout=20.0) as client:
        response = await client.get(BASE_URL, params=params)
        response.raise_for_status()
        payload = response.json()
    if "values" not in payload:
        message = payload.get("message") or payload.get("code") or "Provider returned no OHLCV values"
        raise MarketDataUnavailable(str(message))
    bars = []
    for item in reversed(payload["values"]):
        try:
            bars.append({
                "datetime": item["datetime"],
                "open": float(item["open"]),
                "high": float(item["high"]),
                "low": float(item["low"]),
                "close": float(item["close"]),
                "volume": float(item.get("volume") or 0),
            })
        except (KeyError, TypeError, ValueError):
            continue
    if len(bars) < 20:
        raise MarketDataUnavailable(f"Insufficient valid bars from provider ({len(bars)} received; 20 required).")
    return {
        "provider": "Twelve Data",
        "interval": interval,
        "market": market,
        "ticker": ticker.upper(),
        "retrieved_at": datetime.now(timezone.utc).isoformat(),
        "latest_bar_at": bars[-1]["datetime"],
        "bars": bars,
    }
