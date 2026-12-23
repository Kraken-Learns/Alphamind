from backend.app.indicators import analyse_bars

def test_indicator_analysis_is_reproducible_and_not_probability():
    bars = [{"datetime": f"2026-01-{i+1:02d}", "open": 100+i, "high": 102+i, "low": 99+i, "close": 100+i, "volume": 1000} for i in range(60)]
    result = analyse_bars({"ticker": "TEST", "market": "US", "provider": "fixture", "interval": "1day", "retrieved_at": "2026-01-01T00:00:00+00:00", "latest_bar_at": bars[-1]["datetime"], "bars": bars}, "swing")
    assert result["direction"] == "bullish"
    assert result["score_type"] == "heuristic_alignment_not_probability"
    assert result["data"]["bars_count"] == 60
    assert result["status"] == "research_only"

def test_neutral_when_flat():
    bars = [{"datetime": str(i), "open": 100, "high": 101, "low": 99, "close": 100, "volume": 1000} for i in range(60)]
    result = analyse_bars({"ticker": "FLAT", "market": "US", "provider": "fixture", "interval": "1day", "retrieved_at": "now", "latest_bar_at": "59", "bars": bars}, "swing")
    assert result["direction"] == "neutral"
    assert result["score"] == 50
