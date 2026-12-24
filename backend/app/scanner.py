import re
from typing import Iterable

DEFAULT_US_UNIVERSE = [
    "AAPL", "MSFT", "NVDA", "AMZN", "GOOGL",
    "META", "TSLA", "AVGO", "JPM", "LLY",
]
MAX_SCAN_TICKERS = 10
_TICKER_PATTERN = re.compile(r"^[A-Z][A-Z0-9.-]{0,14}$")


def normalise_tickers(raw: str | Iterable[str], limit: int = MAX_SCAN_TICKERS) -> list[str]:
    """Validate, uppercase, de-duplicate and bound a comma-separated ticker list."""
    values = raw.split(",") if isinstance(raw, str) else list(raw)
    result: list[str] = []
    for value in values:
        ticker = str(value).strip().upper()
        if not ticker:
            continue
        if not _TICKER_PATTERN.fullmatch(ticker):
            raise ValueError(f"Invalid ticker symbol: {ticker[:20]}")
        if ticker not in result:
            result.append(ticker)
        if len(result) > limit:
            raise ValueError(f"A scan is limited to {limit} unique tickers.")
    if not result:
        raise ValueError("Provide at least one ticker symbol.")
    return result


def rank_scan_results(results: list[dict]) -> list[dict]:
    """Rank by distance from neutral; score remains a heuristic, not a probability."""
    ranked = sorted(
        results,
        key=lambda item: abs(float(item["score"]) - 50.0),
        reverse=True,
    )
    return [{**item, "rank": index + 1} for index, item in enumerate(ranked)]
