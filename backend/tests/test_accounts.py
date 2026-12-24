from fastapi.testclient import TestClient

from backend.app import accounts
from backend.app.config import settings
from backend.app.main import app

client = TestClient(app)


def test_register_login_and_private_watchlist(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "database_url", f"sqlite:///{tmp_path / 'accounts.db'}")
    monkeypatch.setattr(settings, "jwt_secret_key", "test-only-secret-that-is-longer-than-thirty-two-characters")
    accounts._engine = None
    accounts._SessionLocal = None
    accounts.initialize_database()

    registered = client.post("/api/v1/auth/register", json={
        "email": "Trader@Example.com",
        "password": "a-very-long-test-password",
    })
    assert registered.status_code == 201
    token = registered.json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}

    duplicate = client.post("/api/v1/auth/register", json={
        "email": "trader@example.com",
        "password": "a-very-long-test-password",
    })
    assert duplicate.status_code == 409

    added = client.post("/api/v1/watchlist/aapl", headers=headers)
    assert added.status_code == 201
    assert added.json()["ticker"] == "AAPL"

    listing = client.get("/api/v1/watchlist", headers=headers)
    assert listing.status_code == 200
    assert [item["ticker"] for item in listing.json()] == ["AAPL"]

    login = client.post("/api/v1/auth/login", json={
        "email": "trader@example.com",
        "password": "a-very-long-test-password",
    })
    assert login.status_code == 200

    removed = client.delete("/api/v1/watchlist/AAPL", headers=headers)
    assert removed.status_code == 204
    assert client.get("/api/v1/watchlist", headers=headers).json() == []


def test_watchlist_requires_auth(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "database_url", f"sqlite:///{tmp_path / 'auth-required.db'}")
    monkeypatch.setattr(settings, "jwt_secret_key", "test-only-secret-that-is-longer-than-thirty-two-characters")
    accounts._engine = None
    accounts._SessionLocal = None
    accounts.initialize_database()
    response = client.get("/api/v1/watchlist")
    assert response.status_code == 401


def test_auth_fails_closed_without_database(monkeypatch):
    monkeypatch.setattr(settings, "database_url", None)
    accounts._engine = None
    accounts._SessionLocal = None
    response = client.post("/api/v1/auth/register", json={
        "email": "person@example.com",
        "password": "a-very-long-test-password",
    })
    assert response.status_code == 503
