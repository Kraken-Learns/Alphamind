import pytest
from pydantic import ValidationError

from backend.app.portfolio_risk import PortfolioPosition, calculate_portfolio_risk


def position(ticker, value, **kwargs):
    return PortfolioPosition(ticker=ticker, market_value=value, **kwargs)


def test_risk_snapshot_calculates_weights_and_hhi_deterministically():
    result = calculate_portfolio_risk([
        position("aapl", 600, sector="Technology"),
        position("MSFT", 300, sector="Technology"),
        position("UL", 100, sector="Consumer Staples"),
    ])
    assert result["total_market_value"] == 1000
    assert [item["ticker"] for item in result["positions"]] == ["AAPL", "MSFT", "UL"]
    assert [item["weight_pct"] for item in result["positions"]] == [60.0, 30.0, 10.0]
    assert result["concentration"]["hhi"] == 0.46
    assert result["concentration"]["effective_number_of_positions"] == 2.17
    assert result["concentration"]["sectors"][0]["name"] == "Technology"
    assert result["concentration"]["currencies"] == [{"name": "USD", "market_value": 1000.0, "weight_pct": 100.0}]
    assert result["warnings"][0]["code"] == "SINGLE_POSITION_CONCENTRATION"
    assert result["valuation_basis"] == "user_supplied_market_values"


def test_risk_snapshot_handles_one_position_and_missing_classification():
    result = calculate_portfolio_risk([position("CASH", 250, asset_type="cash")])
    assert result["concentration"]["hhi"] == 1.0
    assert result["concentration"]["effective_number_of_positions"] == 1.0
    assert result["concentration"]["sectors"][0]["name"] == "Unclassified"


def test_risk_snapshot_rejects_duplicate_tickers():
    with pytest.raises(ValueError, match="only once"):
        calculate_portfolio_risk([position("AAPL", 10), position("aapl", 20)])


def test_position_rejects_non_positive_or_non_finite_values():
    with pytest.raises(ValidationError):
        position("AAPL", 0)
    with pytest.raises(ValidationError):
        position("AAPL", float("nan"))


def test_position_rejects_unsupported_currency_and_ticker():
    with pytest.raises(ValidationError):
        position("AAPL", 10, currency="JPY")
    with pytest.raises(ValidationError):
        position("AAPL;DROP", 10)


def test_risk_snapshot_warns_on_sector_concentration():
    result = calculate_portfolio_risk([
        position("A", 45, sector="Technology"),
        position("B", 35, sector="Technology"),
        position("C", 20, sector="Healthcare"),
    ])
    assert any(warning["code"] == "SECTOR_CONCENTRATION" for warning in result["warnings"])


def test_portfolio_risk_snapshot_endpoint_is_available_and_stateless():
    from fastapi.testclient import TestClient
    from backend.app.main import app

    client = TestClient(app)
    response = client.post("/api/v1/portfolio/risk-snapshot", json={
        "positions": [
            {"ticker": "AAPL", "market_value": 700, "currency": "USD", "sector": "Technology"},
            {"ticker": "MSFT", "market_value": 300, "currency": "USD", "sector": "Technology"},
        ]
    })
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "calculated"
    assert body["concentration"]["largest_position_weight_pct"] == 70.0
    assert "not persisted" in body["limitations"][-1]


def test_portfolio_risk_snapshot_endpoint_rejects_duplicate_positions():
    from fastapi.testclient import TestClient
    from backend.app.main import app

    client = TestClient(app)
    response = client.post("/api/v1/portfolio/risk-snapshot", json={
        "positions": [
            {"ticker": "AAPL", "market_value": 70},
            {"ticker": "aapl", "market_value": 30},
        ]
    })
    assert response.status_code == 422


def test_risk_snapshot_rejects_mixed_currencies_without_fx_conversion():
    with pytest.raises(ValueError, match="same currency"):
        calculate_portfolio_risk([
            position("AAPL", 100, currency="USD"),
            position("VOD", 100, currency="GBP"),
        ])


def test_risk_snapshot_uses_unrounded_values_for_concentration_math():
    result = calculate_portfolio_risk([
        position("A", 0.004),
        position("B", 0.006),
    ])
    assert result["concentration"]["hhi"] == 0.52
    assert result["concentration"]["effective_number_of_positions"] == 1.92
