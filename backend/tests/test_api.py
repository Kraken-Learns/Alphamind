from fastapi.testclient import TestClient
from backend.app.config import settings
from backend.app.main import app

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

def test_live_analysis_fails_closed_without_provider_key(monkeypatch):
    monkeypatch.setattr(settings, "twelvedata_api_key", None)
    response = client.get("/api/v1/market/AAPL/analysis?market=US&horizon=swing")
    assert response.status_code == 503
    assert "not configured" in response.json()["detail"]
