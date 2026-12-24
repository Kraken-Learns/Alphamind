"""Twelve Data company statistics adapter with a bounded cache.

Only provider-supplied fields are exposed. Missing fields remain null/absent;
this module never fabricates fundamentals or analyst consensus.
"""
from datetime import datetime, timezone
from time import monotonic
import re

import httpx

from backend.app.config import settings

BASE_URL = "https://api.twelvedata.com/statistics"
_TICKER_PATTERN = re.compile(r"^[A-Z][A-Z0-9.-]{0,14}$")
_CACHE_TTL_SECONDS = 900
_cache: dict[str, tuple[float, dict]] = {}


class FundamentalsUnavailable(RuntimeError):
    pass


def _select(source: dict, fields: tuple[str, ...]) -> dict:
    return {field: source[field] for field in fields if field in source and source[field] is not None}


def normalise_fundamentals(payload: dict, ticker: str) -> dict:
    """Return a small, stable, explicitly sourced fundamentals document."""
    if not isinstance(payload, dict) or not isinstance(payload.get("statistics"), dict):
        message = payload.get("message") if isinstance(payload, dict) else None
        raise FundamentalsUnavailable(str(message or "Provider returned no company statistics"))

    meta = payload.get("meta") or {}
    stats = payload["statistics"]
    valuation = stats.get("valuations_metrics") or {}
    financials = stats.get("financials") or {}
    income = financials.get("income_statement") or {}
    balance = financials.get("balance_sheet") or {}
    cash_flow = financials.get("cash_flow") or {}
    stock = stats.get("stock_statistics") or {}
    price = stats.get("stock_price_summary") or {}
    dividends = stats.get("dividends_and_splits") or {}

    return {
        "ticker": str(meta.get("symbol") or ticker).upper(),
        "company": meta.get("name"),
        "currency": meta.get("currency"),
        "exchange": meta.get("exchange"),
        "provider": "Twelve Data",
        "retrieved_at": datetime.now(timezone.utc).isoformat(),
        "valuations": _select(valuation, (
            "market_capitalization", "enterprise_value", "trailing_pe", "forward_pe",
            "peg_ratio", "price_to_sales_ttm", "price_to_book_mrq",
        )),
        "profitability": _select(financials, (
            "gross_margin", "operating_margin", "profit_margin",
            "return_on_assets_ttm", "return_on_equity_ttm",
        )),
        "growth": _select(income, (
            "revenue_ttm", "quarterly_revenue_growth",
            "quarterly_earnings_growth_yoy", "diluted_eps_ttm",
        )),
        "balance_sheet": _select(balance, (
            "total_cash_mrq", "total_debt_mrq", "current_ratio_mrq",
            "total_debt_to_equity_mrq",
        )),
        "cash_flow": _select(cash_flow, (
            "operating_cash_flow_ttm", "levered_free_cash_flow_ttm",
        )),
        "trading": {
            **_select(stock, (
                "avg_10_volume", "avg_90_volume", "short_ratio",
                "short_percent_of_shares_outstanding", "percent_held_by_institutions",
            )),
            **_select(price, (
                "fifty_two_week_low", "fifty_two_week_high",
                "fifty_two_week_change", "beta", "day_50_ma", "day_200_ma",
            )),
        },
        "dividends": _select(dividends, (
            "forward_annual_dividend_rate", "forward_annual_dividend_yield",
            "trailing_annual_dividend_yield", "payout_ratio",
            "dividend_frequency", "ex_dividend_date",
        )),
        "status": "provider_data",
        "limitations": [
            "Company statistics are provider-supplied and may be delayed or revised.",
            "Valuation ratios depend on provider methodology and reporting periods.",
            "This data is descriptive research, not a valuation conclusion or investment recommendation.",
        ],
    }


async def fetch_fundamentals(ticker: str) -> dict:
    symbol = ticker.strip().upper()
    if not _TICKER_PATTERN.fullmatch(symbol):
        raise ValueError("Ticker must be a valid US symbol containing 1–15 letters, digits, dots or hyphens.")
    if not settings.twelvedata_api_key:
        raise FundamentalsUnavailable("TWELVEDATA_API_KEY is not configured; company statistics are disabled.")

    now = monotonic()
    cached = _cache.get(symbol)
    if cached and cached[0] > now:
        return cached[1]

    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(BASE_URL, params={
                "symbol": symbol,
                "apikey": settings.twelvedata_api_key,
            })
            response.raise_for_status()
            payload = response.json()
    except (httpx.HTTPError, ValueError) as exc:
        raise FundamentalsUnavailable(f"Twelve Data statistics request failed: {type(exc).__name__}") from exc

    result = normalise_fundamentals(payload, symbol)
    _cache[symbol] = (now + _CACHE_TTL_SECONDS, result)
    if len(_cache) > 256:
        oldest = min(_cache, key=lambda key: _cache[key][0])
        _cache.pop(oldest, None)
    return result
