import pytest
from backend.app.backtest import run_sma_backtest

def test_backtest_uses_forward_returns_and_returns_benchmark():
    bars = [{"close": 100 + i, "datetime": str(i)} for i in range(80)]
    result = run_sma_backtest(bars)
    assert result["observations"] == 30
    assert result["strategy"]["total_return_pct"] > 0
    assert "buy_and_hold_benchmark" in result
    assert result["cost_bps_per_position_change"] == 5.0

def test_backtest_rejects_insufficient_history():
    with pytest.raises(ValueError):
        run_sma_backtest([{"close": 100} for _ in range(51)])

def test_backtest_rejects_unreasonable_costs():
    with pytest.raises(ValueError):
        run_sma_backtest([{"close": 100 + i} for i in range(60)], 101)
