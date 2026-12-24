import pytest
from backend.app.scanner import DEFAULT_US_UNIVERSE, normalise_tickers, rank_scan_results


def test_default_universe_is_bounded_us_equity_list():
    assert len(DEFAULT_US_UNIVERSE) <= 10
    assert all(symbol.isupper() and "." not in symbol for symbol in DEFAULT_US_UNIVERSE)


def test_normalise_tickers_uppercases_deduplicates_and_trims():
    assert normalise_tickers(" aapl,MSFT,AAPL,,nvda ") == ["AAPL", "MSFT", "NVDA"]


def test_normalise_tickers_rejects_invalid_and_too_many():
    with pytest.raises(ValueError):
        normalise_tickers("AAPL, BAD SYMBOL")
    with pytest.raises(ValueError):
        normalise_tickers(",".join(f"T{i}" for i in range(11)))


def test_rank_scan_results_puts_strongest_directional_first():
    rows = [{"ticker": "NEUTRAL", "score": 51}, {"ticker": "BULL", "score": 75}, {"ticker": "BEAR", "score": 20}]
    ranked = rank_scan_results(rows)
    assert [row["ticker"] for row in ranked] == ["BEAR", "BULL", "NEUTRAL"]
    assert [row["rank"] for row in ranked] == [1, 2, 3]
