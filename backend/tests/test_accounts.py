import hashlib
from datetime import datetime, timedelta, timezone

from sqlalchemy import select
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


def test_authenticated_research_is_saved_privately_and_can_be_deleted(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "database_url", f"sqlite:///{tmp_path / 'research-history.db'}")
    monkeypatch.setattr(settings, "jwt_secret_key", "test-only-secret-that-is-longer-than-thirty-two-characters")
    accounts._engine = None
    accounts._SessionLocal = None
    accounts.initialize_database()

    registered = client.post("/api/v1/auth/register", json={
        "email": "researcher@example.com",
        "password": "a-very-long-test-password",
    })
    assert registered.status_code == 201
    headers = {"Authorization": f"Bearer {registered.json()['access_token']}"}

    async def fake_research(ticker, market, horizon, question, depth):
        return "Evidence summary: fixture data only."

    import backend.app.main as main
    monkeypatch.setattr(main, "run_market_research", fake_research)
    result = client.post("/api/v1/research", headers=headers, json={
        "ticker": "AAPL", "market": "US", "horizon": "swing",
        "question": "What changed?", "depth": "lean",
    })
    assert result.status_code == 200

    history = client.get("/api/v1/research/history", headers=headers)
    assert history.status_code == 200
    assert len(history.json()) == 1
    saved = history.json()[0]
    assert saved["ticker"] == "AAPL"
    assert saved["analysis"] == "Evidence summary: fixture data only."

    deleted = client.delete(f"/api/v1/research/history/{saved['id']}", headers=headers)
    assert deleted.status_code == 204
    assert client.get("/api/v1/research/history", headers=headers).json() == []


def test_research_history_requires_auth(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "database_url", f"sqlite:///{tmp_path / 'research-auth.db'}")
    monkeypatch.setattr(settings, "jwt_secret_key", "test-only-secret-that-is-longer-than-thirty-two-characters")
    accounts._engine = None
    accounts._SessionLocal = None
    accounts.initialize_database()
    assert client.get("/api/v1/research/history").status_code == 401



def test_login_is_rate_limited_across_requests(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "database_url", f"sqlite:///{tmp_path / 'login-rate-limit.db'}")
    monkeypatch.setattr(settings, "jwt_secret_key", "test-only-secret-that-is-longer-than-thirty-two-characters")
    monkeypatch.setattr(settings, "auth_login_max_attempts", 5)
    monkeypatch.setattr(settings, "auth_login_window_seconds", 900)
    accounts._engine = None
    accounts._SessionLocal = None
    accounts.initialize_database()

    registered = client.post("/api/v1/auth/register", json={
        "email": "rate-limited@example.com",
        "password": "a-very-long-test-password",
    })
    assert registered.status_code == 201

    for _ in range(5):
        response = client.post("/api/v1/auth/login", json={
            "email": "rate-limited@example.com",
            "password": "incorrect-password",
        })
        assert response.status_code == 401

    blocked = client.post("/api/v1/auth/login", json={
        "email": "rate-limited@example.com",
        "password": "incorrect-password",
    })
    assert blocked.status_code == 429
    assert int(blocked.headers["retry-after"]) > 0

    other = client.post("/api/v1/auth/login", json={
        "email": "another-account@example.com",
        "password": "incorrect-password",
    })
    assert other.status_code == 401


def test_successful_login_clears_failed_attempt_budget(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "database_url", f"sqlite:///{tmp_path / 'login-reset.db'}")
    monkeypatch.setattr(settings, "jwt_secret_key", "test-only-secret-that-is-longer-than-thirty-two-characters")
    monkeypatch.setattr(settings, "auth_login_max_attempts", 5)
    monkeypatch.setattr(settings, "auth_login_window_seconds", 900)
    accounts._engine = None
    accounts._SessionLocal = None
    accounts.initialize_database()

    payload = {"email": "reset-budget@example.com", "password": "a-very-long-test-password"}
    assert client.post("/api/v1/auth/register", json=payload).status_code == 201
    for _ in range(4):
        assert client.post("/api/v1/auth/login", json={**payload, "password": "wrong-password"}).status_code == 401
    assert client.post("/api/v1/auth/login", json=payload).status_code == 200
    for _ in range(5):
        assert client.post("/api/v1/auth/login", json={**payload, "password": "wrong-password"}).status_code == 401



def test_logout_revokes_access_token_immediately(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "database_url", f"sqlite:///{tmp_path / 'session-revocation.db'}")
    monkeypatch.setattr(settings, "jwt_secret_key", "test-only-secret-that-is-longer-than-thirty-two-characters")
    accounts._engine = None
    accounts._SessionLocal = None
    accounts.initialize_database()

    registered = client.post("/api/v1/auth/register", json={
        "email": "session@example.com",
        "password": "a-very-long-test-password",
    })
    assert registered.status_code == 201
    headers = {"Authorization": f"Bearer {registered.json()['access_token']}"}
    assert client.get("/api/v1/auth/me", headers=headers).status_code == 200

    logged_out = client.post("/api/v1/auth/logout", headers=headers)
    assert logged_out.status_code == 204
    assert client.get("/api/v1/auth/me", headers=headers).status_code == 401
    research = client.post("/api/v1/research", headers=headers, json={
        "ticker": "AAPL", "market": "US", "horizon": "swing",
        "question": "Should revoked sessions be rejected?", "depth": "lean",
    })
    assert research.status_code == 401



def test_account_sessions_can_be_listed_and_revoked_without_cross_account_access(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "database_url", f"sqlite:///{tmp_path / 'session-management.db'}")
    monkeypatch.setattr(settings, "jwt_secret_key", "test-only-secret-that-is-longer-than-thirty-two-characters")
    accounts._engine = None
    accounts._SessionLocal = None
    accounts.initialize_database()

    first = client.post("/api/v1/auth/register", json={
        "email": "sessions-one@example.com", "password": "a-very-long-test-password",
    })
    second = client.post("/api/v1/auth/register", json={
        "email": "sessions-two@example.com", "password": "a-very-long-test-password",
    })
    assert first.status_code == second.status_code == 201
    first_headers = {"Authorization": f"Bearer {first.json()['access_token']}"}
    second_headers = {"Authorization": f"Bearer {second.json()['access_token']}"}

    # A second login creates another independent session for the first account.
    another_login = client.post("/api/v1/auth/login", json={
        "email": "sessions-one@example.com", "password": "a-very-long-test-password",
    })
    assert another_login.status_code == 200
    another_headers = {"Authorization": f"Bearer {another_login.json()['access_token']}"}

    listed = client.get("/api/v1/auth/sessions", headers=first_headers)
    assert listed.status_code == 200
    assert len(listed.json()) == 2
    current = next(item for item in listed.json() if item["current"])
    other = next(item for item in listed.json() if not item["current"])
    assert current["session_id"]
    assert current["expires_at"]

    # An account cannot revoke another account's session, and the response
    # does not disclose whether the supplied session ID exists.
    second_sessions = client.get("/api/v1/auth/sessions", headers=second_headers)
    assert second_sessions.status_code == 200
    foreign_session_id = second_sessions.json()[0]["session_id"]
    assert client.delete(
        f"/api/v1/auth/sessions/{foreign_session_id}", headers=first_headers,
    ).status_code == 204
    assert client.get("/api/v1/auth/me", headers=second_headers).status_code == 200

    revoked = client.delete(f"/api/v1/auth/sessions/{other['session_id']}", headers=first_headers)
    assert revoked.status_code == 204
    assert client.get("/api/v1/auth/me", headers=another_headers).status_code == 401
    assert client.get("/api/v1/auth/me", headers=first_headers).status_code == 200


def test_registration_is_rate_limited_by_peer_ip_and_ignores_forwarded_headers(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "database_url", f"sqlite:///{tmp_path / 'registration-rate-limit.db'}")
    monkeypatch.setattr(settings, "jwt_secret_key", "test-only-secret-that-is-longer-than-thirty-two-characters")
    monkeypatch.setattr(settings, "auth_register_max_attempts", 2)
    monkeypatch.setattr(settings, "auth_register_window_seconds", 3600)
    accounts._engine = None
    accounts._SessionLocal = None
    accounts.initialize_database()
    registration_client = TestClient(app, client=("203.0.113.10", 12345))

    for email in ("first@example.com", "second@example.com"):
        response = registration_client.post("/api/v1/auth/register", json={
            "email": email,
            "password": "a-very-long-test-password",
        })
        assert response.status_code == 201

    # Registration and login use independent buckets in the shared counter table.
    login = client.post("/api/v1/auth/login", json={
        "email": "unknown@example.com",
        "password": "incorrect-password",
    })
    assert login.status_code == 401

    # A caller cannot evade the registration budget by supplying an untrusted
    # X-Forwarded-For value; only the ASGI peer address is used.
    blocked = registration_client.post(
        "/api/v1/auth/register",
        headers={"X-Forwarded-For": "198.51.100.42"},
        json={"email": "third@example.com", "password": "a-very-long-test-password"},
    )
    _, factory = accounts._database()
    with factory() as db:
        buckets = db.query(accounts.AuthLoginAttempt).all()
        registration_buckets = [
            item for item in buckets
            if item.bucket_key != accounts._rate_limit_bucket_key("login", "unknown@example.com")
        ]
    assert blocked.status_code == 429, (
        f"expected registration throttling; got {blocked.status_code}; "
        f"registration buckets={[(item.bucket_key, item.attempts, item.window_start) for item in registration_buckets]}"
    )
    assert int(blocked.headers["retry-after"]) > 0
    assert len(registration_buckets) == 1
    assert registration_buckets[0].attempts == 3


def test_registration_ip_ignores_forwarding_from_untrusted_peer(monkeypatch):
    from starlette.requests import Request

    monkeypatch.setattr(settings, "trusted_proxy_cidrs", "10.0.0.0/8")
    request = Request({
        "type": "http",
        "method": "POST",
        "path": "/api/v1/auth/register",
        "headers": [(b"x-forwarded-for", b"198.51.100.99")],
        "client": ("203.0.113.10", 12345),
        "server": ("testserver", 80),
    })
    assert accounts._registration_client_ip(request) == "203.0.113.10"


def test_registration_ip_uses_forwarded_chain_only_from_trusted_proxy(monkeypatch):
    from starlette.requests import Request

    monkeypatch.setattr(settings, "trusted_proxy_cidrs", "10.0.0.0/8,192.0.2.0/24")
    request = Request({
        "type": "http",
        "method": "POST",
        "path": "/api/v1/auth/register",
        "headers": [(b"x-forwarded-for", b"198.51.100.7, 192.0.2.8")],
        "client": ("10.0.0.5", 12345),
        "server": ("testserver", 80),
    })
    assert accounts._registration_client_ip(request) == "198.51.100.7"


def test_registration_ip_walks_past_trusted_proxy_hops(monkeypatch):
    from starlette.requests import Request

    monkeypatch.setattr(settings, "trusted_proxy_cidrs", "10.0.0.0/8")
    request = Request({
        "type": "http",
        "method": "POST",
        "path": "/api/v1/auth/register",
        "headers": [(b"x-forwarded-for", b"198.51.100.7, 10.0.0.4")],
        "client": ("10.0.0.5", 12345),
        "server": ("testserver", 80),
    })
    assert accounts._registration_client_ip(request) == "198.51.100.7"


def test_registration_ip_falls_back_to_peer_for_malformed_forwarded_chain(monkeypatch):
    from starlette.requests import Request

    monkeypatch.setattr(settings, "trusted_proxy_cidrs", "10.0.0.0/8")
    request = Request({
        "type": "http",
        "method": "POST",
        "path": "/api/v1/auth/register",
        "headers": [(b"x-forwarded-for", b"198.51.100.7, not-an-ip")],
        "client": ("10.0.0.5", 12345),
        "server": ("testserver", 80),
    })
    assert accounts._registration_client_ip(request) == "10.0.0.5"


def test_registration_ip_fails_closed_on_invalid_proxy_configuration(monkeypatch):
    from starlette.requests import Request

    monkeypatch.setattr(settings, "trusted_proxy_cidrs", "not-a-network")
    request = Request({
        "type": "http",
        "method": "POST",
        "path": "/api/v1/auth/register",
        "headers": [(b"x-forwarded-for", b"198.51.100.7")],
        "client": ("10.0.0.5", 12345),
        "server": ("testserver", 80),
    })
    assert accounts._registration_client_ip(request) == "10.0.0.5"


def test_email_verification_tokens_are_hashed_single_use_and_gate_login(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "database_url", f"sqlite:///{tmp_path / 'email-verification.db'}")
    monkeypatch.setattr(settings, "jwt_secret_key", "test-only-secret-that-is-longer-than-thirty-two-characters")
    monkeypatch.setattr(settings, "auth_require_verified_email", True)
    monkeypatch.setattr(settings, "smtp_host", "smtp.example.test")
    monkeypatch.setattr(settings, "smtp_from_email", "security@example.test")
    accounts._engine = None
    accounts._SessionLocal = None
    accounts.initialize_database()
    delivered = []
    monkeypatch.setattr(accounts, "_send_verification_email", lambda email, token: delivered.append((email, token)))

    payload = {"email": "verify@example.com", "password": "a-very-long-test-password"}
    registered = client.post("/api/v1/auth/register", json=payload)
    assert registered.status_code == 202
    assert "access_token" not in registered.json()
    assert delivered and delivered[0][0] == payload["email"]
    raw_token = delivered[0][1]

    assert client.post("/api/v1/auth/login", json=payload).status_code == 403
    _, factory = accounts._database()
    with factory() as db:
        stored = db.scalar(select(accounts.EmailVerificationToken))
        assert stored.token_hash != raw_token
        assert stored.token_hash == hashlib.sha256(raw_token.encode()).hexdigest()
        assert stored.used_at is None

    verified = client.post("/api/v1/auth/verify-email", json={"token": raw_token})
    assert verified.status_code == 200
    assert verified.json() == {"verified": True}
    assert client.post("/api/v1/auth/verify-email", json={"token": raw_token}).status_code == 400
    assert client.post("/api/v1/auth/login", json=payload).status_code == 200


def test_email_verification_resend_does_not_disclose_account_existence(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "database_url", f"sqlite:///{tmp_path / 'email-resend.db'}")
    monkeypatch.setattr(settings, "jwt_secret_key", "test-only-secret-that-is-longer-than-thirty-two-characters")
    monkeypatch.setattr(settings, "auth_require_verified_email", True)
    monkeypatch.setattr(settings, "smtp_host", "smtp.example.test")
    monkeypatch.setattr(settings, "smtp_from_email", "security@example.test")
    accounts._engine = None
    accounts._SessionLocal = None
    accounts.initialize_database()
    delivered = []
    monkeypatch.setattr(accounts, "_send_verification_email", lambda email, token: delivered.append(email))

    assert client.post("/api/v1/auth/register", json={
        "email": "resend@example.com", "password": "a-very-long-test-password",
    }).status_code == 202
    existing = client.post("/api/v1/auth/verification/resend", json={"email": "resend@example.com"})
    missing = client.post("/api/v1/auth/verification/resend", json={"email": "missing@example.com"})
    assert existing.status_code == missing.status_code == 202
    assert existing.json() == missing.json()
    assert delivered.count("resend@example.com") == 2


def test_email_verification_expired_token_is_rejected(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "database_url", f"sqlite:///{tmp_path / 'email-expired.db'}")
    monkeypatch.setattr(settings, "jwt_secret_key", "test-only-secret-that-is-longer-than-thirty-two-characters")
    monkeypatch.setattr(settings, "auth_require_verified_email", True)
    monkeypatch.setattr(settings, "smtp_host", "smtp.example.test")
    monkeypatch.setattr(settings, "smtp_from_email", "security@example.test")
    accounts._engine = None
    accounts._SessionLocal = None
    accounts.initialize_database()
    delivered = []
    monkeypatch.setattr(accounts, "_send_verification_email", lambda email, token: delivered.append(token))
    assert client.post("/api/v1/auth/register", json={
        "email": "expired@example.com", "password": "a-very-long-test-password",
    }).status_code == 202
    _, factory = accounts._database()
    with factory() as db:
        token = db.scalar(select(accounts.EmailVerificationToken))
        token.expires_at = datetime.now(timezone.utc) - timedelta(minutes=1)
        db.commit()
    assert client.post("/api/v1/auth/verify-email", json={"token": delivered[0]}).status_code == 400
