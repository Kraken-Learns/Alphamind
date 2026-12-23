from fastapi.testclient import TestClient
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
