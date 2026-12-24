from backend.app.fundamentals import normalise_fundamentals, FundamentalsUnavailable


def test_normalise_fundamentals_keeps_provider_metrics_and_metadata():
    payload = {
        "meta": {"symbol": "AAPL", "name": "Apple", "currency": "USD", "exchange": "NASDAQ"},
        "statistics": {
            "valuations_metrics": {"market_capitalization": 1000, "trailing_pe": 20, "forward_pe": 18},
            "financials": {
                "gross_margin": 0.45,
                "operating_margin": 0.3,
                "income_statement": {"revenue_ttm": 500, "quarterly_revenue_growth": 0.1},
                "balance_sheet": {"total_cash_mrq": 20},
                "cash_flow": {"operating_cash_flow_ttm": 40},
            },
            "stock_statistics": {"avg_90_volume": 1000000},
            "stock_price_summary": {"beta": 1.1, "fifty_two_week_low": 90, "fifty_two_week_high": 120},
            "dividends_and_splits": {"forward_annual_dividend_yield": 0.01},
        },
    }
    result = normalise_fundamentals(payload, "AAPL")
    assert result["provider"] == "Twelve Data"
    assert result["company"] == "Apple"
    assert result["valuations"]["trailing_pe"] == 20
    assert result["profitability"]["gross_margin"] == 0.45
    assert result["growth"]["revenue_ttm"] == 500
    assert result["trading"]["beta"] == 1.1
    assert result["status"] == "provider_data"


def test_normalise_fundamentals_fails_closed_on_missing_statistics():
    try:
        normalise_fundamentals({"code": 404, "message": "Symbol not found"}, "MISSING")
        assert False, "Expected provider error"
    except FundamentalsUnavailable as exc:
        assert "Symbol not found" in str(exc)
