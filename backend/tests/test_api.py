from fastapi.testclient import TestClient
from backend.app.config import settings
from backend.app.main import app
from backend.app.usage_budget import reserve_ai_call, AIBudgetExceeded

client = TestClient(app)

def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"

def test_demo_signals_are_labelled():
    response = client.get("/api/v1/signals")
    assert response.status_code == 200
    body = response.json()
    assert body["mode"] == "demo"
    assert all(item["status"] == "DEMO" for item in body["signals"])

def test_research_validates_market():
    response = client.post("/api/v1/research", json={"ticker": "AAPL", "market": "EU", "horizon": "swing"})
    assert response.status_code == 422

def test_research_defaults_to_lean_depth():
    from backend.app.schemas import ResearchRequest
    assert ResearchRequest(ticker="AAPL", market="US", horizon="swing").depth == "lean"

def test_deep_depth_is_explicit():
    from backend.app.schemas import ResearchRequest
    assert ResearchRequest(ticker="AAPL", market="US", horizon="swing", depth="deep").depth == "deep"

def test_live_analysis_fails_closed_without_provider_key(monkeypatch):
    monkeypatch.setattr(settings, "twelvedata_api_key", None)
    response = client.get("/api/v1/market/AAPL/analysis?market=US&horizon=swing")
    assert response.status_code == 503
    assert "not configured" in response.json()["detail"]

def test_live_analysis_endpoint_uses_supplied_provider_bars(monkeypatch):
    import backend.app.main as main
    bars = [{"datetime": str(i), "open": 100+i, "high": 102+i, "low": 99+i, "close": 100+i, "volume": 1000} for i in range(60)]
    async def fake_fetch(ticker, market, horizon):
        return {"ticker": ticker, "market": market, "provider": "fixture", "interval": "1day", "retrieved_at": "2026-01-01T00:00:00+00:00", "latest_bar_at": "59", "bars": bars}
    monkeypatch.setattr(main, "fetch_bars", fake_fetch)
    response = client.get("/api/v1/market/TEST/analysis?market=US&horizon=swing")
    assert response.status_code == 200
    assert response.json()["direction"] == "bullish"
    assert response.json()["data"]["provider"] == "fixture"

def test_backtest_endpoint_returns_benchmark(monkeypatch):
    import backend.app.main as main
    bars = [{"datetime": str(i), "open": 100+i, "high": 102+i, "low": 99+i, "close": 100+i, "volume": 1000} for i in range(80)]
    async def fake_fetch(ticker, market, horizon):
        return {"ticker": ticker, "market": market, "provider": "fixture", "interval": "1day", "retrieved_at": "2026-01-01T00:00:00+00:00", "latest_bar_at": "79", "bars": bars}
    monkeypatch.setattr(main, "fetch_bars", fake_fetch)
    response = client.get("/api/v1/market/TEST/backtest?market=US&horizon=swing")
    assert response.status_code == 200
    assert response.json()["status"] == "historical_simulation_only"
    assert response.json()["observations"] == 30
    assert "buy_and_hold_benchmark" in response.json()

def test_engineering_review_fails_closed_without_openai_key(monkeypatch):
    monkeypatch.setattr(settings, "openai_api_key", None)
    response = client.post("/api/v1/engineering/review", json={"area": "dashboard", "context": "Review dashboard performance and accessibility issues."})
    assert response.status_code == 503
    assert "OPENAI_API_KEY" in response.json()["detail"]

def test_ai_daily_budget_limit(monkeypatch):
    import backend.app.usage_budget as budget
    monkeypatch.setattr(settings, "ai_daily_call_limit", 1)
    monkeypatch.setattr(budget, "_day", None)
    monkeypatch.setattr(budget, "_count", 0)
    reserve_ai_call()
    try:
        reserve_ai_call()
        assert False, "Expected daily cap"
    except AIBudgetExceeded:
        pass


def test_invalid_tickers_are_rejected_before_provider_access(monkeypatch):
    monkeypatch.setattr(settings, "twelvedata_api_key", None)
    analysis = client.get("/api/v1/market/BAD%21/analysis?market=US&horizon=swing")
    backtest = client.get("/api/v1/market/BAD%21/backtest?market=US&horizon=swing")
    assert analysis.status_code == 422
    assert backtest.status_code == 422
    assert "valid US symbol" in analysis.json()["detail"]


def test_fundamentals_endpoint_uses_provider_result(monkeypatch):
    import backend.app.main as main

    async def fake_fundamentals(ticker):
        return {"ticker": ticker, "provider": "Twelve Data", "status": "provider_data"}

    monkeypatch.setattr(main, "fetch_fundamentals", fake_fundamentals)
    response = client.get("/api/v1/market/AAPL/fundamentals")
    assert response.status_code == 200
    assert response.json()["ticker"] == "AAPL"
    assert response.json()["provider"] == "Twelve Data"


def test_fundamentals_endpoint_rejects_invalid_ticker(monkeypatch):
    import backend.app.main as main

    async def fake_fundamentals(ticker):
        raise ValueError("Ticker must be a valid US symbol")

    monkeypatch.setattr(main, "fetch_fundamentals", fake_fundamentals)
    response = client.get("/api/v1/market/BAD%21/fundamentals")
    assert response.status_code == 422
