"""Database-backed account and personal watchlist API.

Set DATABASE_URL to a managed PostgreSQL connection string in production.
Authentication is disabled when DATABASE_URL or JWT_SECRET_KEY is absent.
"""
from __future__ import annotations

import re
from datetime import datetime, timedelta, timezone
from typing import Generator

import jwt
from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, Field
from pwdlib import PasswordHash
from sqlalchemy import DateTime, ForeignKey, Integer, String, UniqueConstraint, create_engine, select
from sqlalchemy.orm import DeclarativeBase, Mapped, Session, mapped_column, sessionmaker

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


def _normalise_email(email: str) -> str:
    value = email.strip().lower()
    if not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", value):
        raise HTTPException(status_code=422, detail="Enter a valid email address.")
    return value


def _issue_token(user: User) -> TokenResponse:
    secret = _require_auth_config()
    expires = datetime.now(timezone.utc) + timedelta(minutes=settings.jwt_access_token_expire_minutes)
    token = jwt.encode({"sub": str(user.id), "exp": expires}, secret, algorithm="HS256")
    return TokenResponse(
        access_token=token,
        expires_in=settings.jwt_access_token_expire_minutes * 60,
        user=UserResponse(id=user.id, email=user.email),
    )


def current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
    db: Session = Depends(get_db),
) -> User:
    secret = _require_auth_config()
    if credentials is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Bearer token required.")
    try:
        payload = jwt.decode(credentials.credentials, secret, algorithms=["HS256"])
        user_id = int(payload["sub"])
    except (jwt.InvalidTokenError, KeyError, TypeError, ValueError):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired access token.")
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Account no longer exists.")
    return user


@router.post("/auth/register", response_model=TokenResponse, status_code=201)
def register(payload: RegisterRequest, db: Session = Depends(get_db)):
    _require_auth_config()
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
    return _issue_token(user)


@router.post("/auth/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    _require_auth_config()
    email = _normalise_email(payload.email)
    user = db.scalar(select(User).where(User.email == email))
    if user is None or not password_hash.verify(payload.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Email or password is incorrect.")
    return _issue_token(user)


@router.get("/auth/me", response_model=UserResponse)
def me(user: User = Depends(current_user)):
    return UserResponse(id=user.id, email=user.email)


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
