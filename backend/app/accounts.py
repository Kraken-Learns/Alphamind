"""Database-backed account and personal watchlist API.

Set DATABASE_URL to a managed PostgreSQL connection string in production.
Authentication is disabled when DATABASE_URL or JWT_SECRET_KEY is absent.
"""
from __future__ import annotations

import hashlib
import ipaddress
import hmac
import re
import uuid
from datetime import datetime, timedelta, timezone
from typing import Generator

import jwt
from fastapi import APIRouter, Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, Field
from pwdlib import PasswordHash
from sqlalchemy import DateTime, ForeignKey, Integer, String, Text, UniqueConstraint, create_engine, delete, select
from sqlalchemy.orm import DeclarativeBase, Mapped, Session, mapped_column, sessionmaker
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert

from backend.app.config import settings

router = APIRouter(prefix="/api/v1", tags=["accounts"])
bearer = HTTPBearer(auto_error=False)
password_hash = PasswordHash.recommended()
TICKER_RE = re.compile(r"^[A-Z][A-Z0-9.-]{0,14}$")


class Base(DeclarativeBase):
    pass


class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    email: Mapped[str] = mapped_column(String(320), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(255))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc))


class ResearchRun(Base):
    __tablename__ = "research_runs"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    ticker: Mapped[str] = mapped_column(String(15), index=True)
    market: Mapped[str] = mapped_column(String(2), default="US")
    horizon: Mapped[str] = mapped_column(String(16))
    question: Mapped[str] = mapped_column(String(1000))
    depth: Mapped[str] = mapped_column(String(8))
    analysis: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc), index=True)



class AuthLoginAttempt(Base):
    """Shared authentication rate-limit counter; keys are HMACs, never raw identifiers."""
    __tablename__ = "auth_login_attempts"
    __table_args__ = (UniqueConstraint("bucket_key", "window_start", name="uq_auth_login_window"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    bucket_key: Mapped[str] = mapped_column(String(64), nullable=False)
    window_start: Mapped[int] = mapped_column(Integer, nullable=False)
    attempts: Mapped[int] = mapped_column(Integer, nullable=False, default=0)


class AuthSession(Base):
    """Server-side access-session record enabling immediate logout/revocation."""
    __tablename__ = "auth_sessions"

    jti: Mapped[str] = mapped_column(String(36), primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, index=True)
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class WatchlistItem(Base):
    __tablename__ = "watchlist_items"
    __table_args__ = (UniqueConstraint("user_id", "ticker", name="uq_watchlist_user_ticker"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    ticker: Mapped[str] = mapped_column(String(15))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc))


_engine = None
_SessionLocal = None


def _database():
    global _engine, _SessionLocal
    if not settings.database_url:
        raise HTTPException(status_code=503, detail="Accounts require DATABASE_URL. Configure a managed PostgreSQL database.")
    if _engine is None:
        url = settings.database_url
        if url.startswith("postgresql://"):
            url = url.replace("postgresql://", "postgresql+psycopg://", 1)
        options = {"pool_pre_ping": True}
        if url.startswith("sqlite"):
            options["connect_args"] = {"check_same_thread": False}
        _engine = create_engine(url, **options)
        _SessionLocal = sessionmaker(bind=_engine, autoflush=False, autocommit=False)
    return _engine, _SessionLocal


def initialize_database() -> None:
    if settings.database_url:
        engine, _ = _database()
        Base.metadata.create_all(bind=engine)


def get_db() -> Generator[Session, None, None]:
    _, factory = _database()
    db = factory()
    try:
        yield db
    finally:
        db.close()


def _require_auth_config() -> str:
    if not settings.jwt_secret_key or len(settings.jwt_secret_key) < 32:
        raise HTTPException(status_code=503, detail="Authentication is not configured. Set a random JWT_SECRET_KEY of at least 32 characters.")
    return settings.jwt_secret_key


class RegisterRequest(BaseModel):
    email: str = Field(min_length=5, max_length=320)
    password: str = Field(min_length=10, max_length=128)


class LoginRequest(BaseModel):
    email: str = Field(min_length=5, max_length=320)
    password: str = Field(min_length=1, max_length=128)


class UserResponse(BaseModel):
    id: int
    email: str


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_in: int
    user: UserResponse


class WatchlistResponse(BaseModel):
    ticker: str
    created_at: datetime


class SessionResponse(BaseModel):
    session_id: str
    expires_at: datetime
    current: bool


def _normalise_email(email: str) -> str:
    value = email.strip().lower()
    if not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", value):
        raise HTTPException(status_code=422, detail="Enter a valid email address.")
    return value



def _registration_client_ip(request: Request) -> str | None:
    """Resolve a client IP without trusting forwarding headers by default.

    X-Forwarded-For is considered only when the immediate ASGI peer belongs
    to an explicitly configured trusted proxy network. Walk the chain from
    right to left and stop at the first untrusted hop, preventing a client-
    supplied leftmost address from overriding the address seen by the proxy.
    Malformed peer/header/configuration falls back to the peer address.
    """
    if request.client is None or not request.client.host:
        return None
    peer_host = request.client.host
    try:
        peer = ipaddress.ip_address(peer_host)
    except ValueError:
        # Non-IP ASGI peers (for example Starlette's local "testclient") are
        # never trusted proxies, but remain a valid peer-only rate-limit key.
        return peer_host

    configured = [item.strip() for item in settings.trusted_proxy_cidrs.split(",") if item.strip()]
    try:
        trusted_networks = [ipaddress.ip_network(item, strict=False) for item in configured]
    except ValueError:
        return str(peer)

    def is_trusted(address):
        return any(address.version == network.version and address in network for network in trusted_networks)

    if not is_trusted(peer):
        return str(peer)

    forwarded = request.headers.get("x-forwarded-for")
    if not forwarded:
        return str(peer)
    try:
        hops = [ipaddress.ip_address(item.strip()) for item in forwarded.split(",")]
    except ValueError:
        return str(peer)
    if not hops:
        return str(peer)

    client = peer
    for hop in reversed(hops):
        if not is_trusted(client):
            break
        client = hop
    return str(client)


TOKEN_ISSUER = "alphamind"
TOKEN_AUDIENCE = "alphamind-api"


def _issue_token(user: User, db: Session) -> TokenResponse:
    secret = _require_auth_config()
    now = datetime.now(timezone.utc)
    expires = now + timedelta(minutes=settings.jwt_access_token_expire_minutes)
    session_id = str(uuid.uuid4())
    db.add(AuthSession(jti=session_id, user_id=user.id, expires_at=expires))
    db.commit()
    token = jwt.encode({
        "sub": str(user.id), "iat": now, "exp": expires, "iss": TOKEN_ISSUER,
        "aud": TOKEN_AUDIENCE, "typ": "access", "jti": session_id,
    }, secret, algorithm="HS256")
    return TokenResponse(
        access_token=token,
        expires_in=settings.jwt_access_token_expire_minutes * 60,
        user=UserResponse(id=user.id, email=user.email),
    )


def _decode_access_token(raw_token: str) -> dict:
    return jwt.decode(
        raw_token, _require_auth_config(), algorithms=["HS256"],
        issuer=TOKEN_ISSUER, audience=TOKEN_AUDIENCE,
        options={"require": ["sub", "iat", "exp", "iss", "aud", "typ", "jti"]},
    )


def _session_is_active(session: AuthSession | None, user_id: int, now: datetime) -> bool:
    if session is None or session.user_id != user_id or session.revoked_at is not None:
        return False
    expires_at = session.expires_at
    if expires_at.tzinfo is None:
        expires_at = expires_at.replace(tzinfo=timezone.utc)
    return expires_at > now


def current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
    db: Session = Depends(get_db),
) -> User:
    _require_auth_config()
    if credentials is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Bearer token required.")
    try:
        payload = _decode_access_token(credentials.credentials)
        if payload["typ"] != "access":
            raise jwt.InvalidTokenError("Wrong token type")
        user_id = int(payload["sub"])
        session = db.get(AuthSession, payload["jti"])
        now = datetime.now(timezone.utc)
        if not _session_is_active(session, user_id, now):
            raise jwt.InvalidTokenError("Inactive session")
    except (jwt.InvalidTokenError, KeyError, TypeError, ValueError):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired access token.")
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Account no longer exists.")
    return user


@router.post("/auth/register", response_model=TokenResponse, status_code=201)
def register(
    payload: RegisterRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    _require_auth_config()
    client_ip = _registration_client_ip(request)
    if client_ip is None:
        raise HTTPException(status_code=503, detail="Registration rate limiting is unavailable.")
    _consume_fixed_window_attempt(
        db,
        namespace="register-ip",
        identifier=client_ip,
        max_attempts=settings.auth_register_max_attempts,
        window_seconds=settings.auth_register_window_seconds,
        detail="Too many registration attempts. Try again after the rate limit window resets.",
    )
    email = _normalise_email(payload.email)
    if db.scalar(select(User).where(User.email == email)):
        raise HTTPException(status_code=409, detail="An account with this email already exists.")
    user = User(email=email, password_hash=password_hash.hash(payload.password))
    db.add(user)
    try:
        db.commit()
    except Exception:
        db.rollback()
        raise HTTPException(status_code=409, detail="Unable to create account; the email may already be registered.")
    db.refresh(user)
    return _issue_token(user, db)


def _rate_limit_bucket_key(namespace: str, identifier: str) -> str:
    """Return a keyed digest so raw account identifiers and IPs are never stored."""
    secret = _require_auth_config()
    value = f"{namespace}:{identifier}"
    return hmac.new(secret.encode("utf-8"), value.encode("utf-8"), hashlib.sha256).hexdigest()


def _consume_fixed_window_attempt(
    db: Session,
    *,
    namespace: str,
    identifier: str,
    max_attempts: int,
    window_seconds: int,
    detail: str,
) -> None:
    """Atomically consume a shared fixed-window budget across API replicas."""
    window_seconds = max(1, window_seconds)
    now = datetime.now(timezone.utc).timestamp()
    # Store epoch-aligned seconds, not a window ordinal: login and registration
    # use different window lengths but share this table.
    window_start = int(now // window_seconds) * window_seconds
    window_end = window_start + window_seconds
    bucket_key = _rate_limit_bucket_key(namespace, identifier)
    table = AuthLoginAttempt.__table__
    values = {"bucket_key": bucket_key, "window_start": window_start, "attempts": 1}
    dialect = db.get_bind().dialect.name
    retention_seconds = 2 * max(
        1,
        settings.auth_login_window_seconds,
        settings.auth_register_window_seconds,
    )
    db.execute(
        delete(AuthLoginAttempt).where(
            AuthLoginAttempt.window_start < int(now) - retention_seconds
        )
    )
    if dialect == "postgresql":
        statement = pg_insert(table).values(**values)
    elif dialect == "sqlite":
        statement = sqlite_insert(table).values(**values)
    else:
        raise HTTPException(status_code=503, detail="Request rate limiting is unavailable for this database.")
    statement = statement.on_conflict_do_update(
        index_elements=[table.c.bucket_key, table.c.window_start],
        set_={"attempts": table.c.attempts + 1},
    ).returning(table.c.attempts)
    attempts = db.execute(statement).scalar_one()
    db.commit()
    if attempts > max_attempts:
        retry_after = max(1, int(window_end - now))
        raise HTTPException(
            status_code=429,
            detail=detail,
            headers={"Retry-After": str(retry_after)},
        )


def _consume_login_attempt(db: Session, email: str) -> None:
    """Atomically record a failed login per normalized account identifier."""
    _consume_fixed_window_attempt(
        db,
        namespace="login",
        identifier=email,
        max_attempts=settings.auth_login_max_attempts,
        window_seconds=settings.auth_login_window_seconds,
        detail="Too many login attempts. Try again after the rate limit window resets.",
    )


def _clear_login_attempts(db: Session, email: str) -> None:
    db.execute(delete(AuthLoginAttempt).where(AuthLoginAttempt.bucket_key == _rate_limit_bucket_key("login", email)))
    db.commit()


@router.post("/auth/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    _require_auth_config()
    email = _normalise_email(payload.email)
    user = db.scalar(select(User).where(User.email == email))
    if user is None or not password_hash.verify(payload.password, user.password_hash):
        _consume_login_attempt(db, email)
        raise HTTPException(status_code=401, detail="Email or password is incorrect.")
    _clear_login_attempts(db, email)
    return _issue_token(user, db)


@router.get("/auth/me", response_model=UserResponse)
def me(user: User = Depends(current_user)):
    return UserResponse(id=user.id, email=user.email)


@router.post("/auth/logout", status_code=204)
def logout(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
    db: Session = Depends(get_db),
):
    if credentials is None:
        raise HTTPException(status_code=401, detail="Bearer token required.")
    try:
        payload = _decode_access_token(credentials.credentials)
        if payload["typ"] != "access":
            raise jwt.InvalidTokenError("Wrong token type")
        session = db.get(AuthSession, payload["jti"])
        if session is None or session.user_id != int(payload["sub"]):
            raise jwt.InvalidTokenError("Unknown session")
    except (jwt.InvalidTokenError, KeyError, TypeError, ValueError):
        raise HTTPException(status_code=401, detail="Invalid or expired access token.")
    if session.revoked_at is None:
        session.revoked_at = datetime.now(timezone.utc)
        db.commit()
    return None


@router.get("/auth/sessions", response_model=list[SessionResponse])
def list_auth_sessions(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    # current_user has already validated the bearer token and its active session.
    payload = _decode_access_token(credentials.credentials)
    now = datetime.now(timezone.utc)
    sessions = db.scalars(
        select(AuthSession)
        .where(
            AuthSession.user_id == user.id,
            AuthSession.revoked_at.is_(None),
            AuthSession.expires_at > now,
        )
        .order_by(AuthSession.expires_at.desc())
    ).all()
    return [
        SessionResponse(
            session_id=item.jti,
            expires_at=item.expires_at,
            current=item.jti == payload["jti"],
        )
        for item in sessions
    ]


@router.delete("/auth/sessions/{session_id}", status_code=204)
def revoke_auth_session(
    session_id: str,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    # Return the same response for unknown and other users\' sessions to avoid
    # exposing whether another account has a particular session identifier.
    session = db.scalar(
        select(AuthSession).where(
            AuthSession.jti == session_id,
            AuthSession.user_id == user.id,
        )
    )
    if session is not None and session.revoked_at is None:
        session.revoked_at = datetime.now(timezone.utc)
        db.commit()
    return None


@router.get("/watchlist", response_model=list[WatchlistResponse])
def get_watchlist(user: User = Depends(current_user), db: Session = Depends(get_db)):
    rows = db.scalars(select(WatchlistItem).where(WatchlistItem.user_id == user.id).order_by(WatchlistItem.ticker)).all()
    return [WatchlistResponse(ticker=row.ticker, created_at=row.created_at) for row in rows]


@router.post("/watchlist/{ticker}", response_model=WatchlistResponse, status_code=201)
def add_watchlist_item(ticker: str, user: User = Depends(current_user), db: Session = Depends(get_db)):
    symbol = ticker.strip().upper()
    if not TICKER_RE.fullmatch(symbol):
        raise HTTPException(status_code=422, detail="Invalid US ticker symbol.")
    existing = db.scalar(select(WatchlistItem).where(WatchlistItem.user_id == user.id, WatchlistItem.ticker == symbol))
    if existing:
        return WatchlistResponse(ticker=existing.ticker, created_at=existing.created_at)
    item = WatchlistItem(user_id=user.id, ticker=symbol)
    db.add(item)
    db.commit()
    db.refresh(item)
    return WatchlistResponse(ticker=item.ticker, created_at=item.created_at)


@router.delete("/watchlist/{ticker}", status_code=204)
def remove_watchlist_item(ticker: str, user: User = Depends(current_user), db: Session = Depends(get_db)):
    symbol = ticker.strip().upper()
    item = db.scalar(select(WatchlistItem).where(WatchlistItem.user_id == user.id, WatchlistItem.ticker == symbol))
    if item is not None:
        db.delete(item)
        db.commit()
    return None


# Research history is optional for anonymous research requests. Authenticated
# runs are retained per user, with a bounded history to prevent unbounded growth.
def get_optional_db() -> Generator[Session | None, None, None]:
    if not settings.database_url:
        yield None
        return
    yield from get_db()


def optional_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
    db: Session | None = Depends(get_optional_db),
) -> User | None:
    if credentials is None:
        return None
    _require_auth_config()
    if db is None:
        raise HTTPException(status_code=503, detail="Authenticated research history requires DATABASE_URL.")
    try:
        payload = _decode_access_token(credentials.credentials)
        if payload["typ"] != "access":
            raise jwt.InvalidTokenError("Wrong token type")
        user_id = int(payload["sub"])
        session = db.get(AuthSession, payload["jti"])
        now = datetime.now(timezone.utc)
        if not _session_is_active(session, user_id, now):
            raise jwt.InvalidTokenError("Inactive session")
    except (jwt.InvalidTokenError, KeyError, TypeError, ValueError):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired access token.")
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Account no longer exists.")
    return user


def save_research_run(
    db: Session, user: User, *, ticker: str, market: str, horizon: str,
    question: str, depth: str, analysis: str,
) -> ResearchRun:
    record = ResearchRun(
        user_id=user.id, ticker=ticker, market=market, horizon=horizon,
        question=question, depth=depth, analysis=analysis,
    )
    db.add(record)
    db.commit()
    db.refresh(record)
    # Keep the most recent 100 runs for each account.
    old_ids = db.scalars(
        select(ResearchRun.id)
        .where(ResearchRun.user_id == user.id)
        .order_by(ResearchRun.created_at.desc(), ResearchRun.id.desc())
        .offset(100)
    ).all()
    if old_ids:
        db.execute(delete(ResearchRun).where(ResearchRun.id.in_(old_ids)))
        db.commit()
    return record


@router.get("/research/history")
def get_research_history(
    limit: int = 50,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    if limit < 1 or limit > 100:
        raise HTTPException(status_code=422, detail="History limit must be between 1 and 100.")
    rows = db.scalars(
        select(ResearchRun)
        .where(ResearchRun.user_id == user.id)
        .order_by(ResearchRun.created_at.desc(), ResearchRun.id.desc())
        .limit(limit)
    ).all()
    return [{
        "id": row.id, "ticker": row.ticker, "market": row.market,
        "horizon": row.horizon, "question": row.question, "depth": row.depth,
        "analysis": row.analysis, "created_at": row.created_at,
    } for row in rows]


@router.delete("/research/history/{run_id}", status_code=204)
def delete_research_history_item(
    run_id: int,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    row = db.scalar(select(ResearchRun).where(ResearchRun.id == run_id, ResearchRun.user_id == user.id))
    if row is not None:
        db.delete(row)
        db.commit()
    return None
