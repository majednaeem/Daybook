"""Getting in: single-owner access key (the app uses this), plus classic sign-up / sign-in."""

import hmac
import logging
import secrets
import threading
import time

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.database import get_db
from app.deps import get_current_user
from app.models import User
from app.config import get_settings
from app.schemas import AuthResponse, LoginRequest, OwnerRequest, ProfileUpdate, RegisterRequest, UserOut
from app.security import create_access_token, hash_password, verify_password

router = APIRouter(prefix="/auth", tags=["auth"])
logger = logging.getLogger("daybook.auth")


def _auth_response(user: User) -> AuthResponse:
    return AuthResponse(access_token=create_access_token(user.id), user=UserOut.model_validate(user))


class _Lockout:
    """Slows down guessing: after 10 wrong keys in 15 minutes, refuse for 15 minutes."""

    WINDOW = 15 * 60
    LIMIT = 10

    def __init__(self) -> None:
        self._failures: list[float] = []
        self._lock = threading.Lock()

    def blocked(self) -> bool:
        with self._lock:
            now = time.monotonic()
            self._failures = [t for t in self._failures if now - t < self.WINDOW]
            return len(self._failures) >= self.LIMIT

    def failed(self) -> None:
        with self._lock:
            self._failures.append(time.monotonic())

    def reset(self) -> None:
        with self._lock:
            self._failures.clear()


owner_lockout = _Lockout()


@router.post("/owner", response_model=AuthResponse)
def owner(body: OwnerRequest, db: Session = Depends(get_db)) -> AuthResponse:
    """Single-owner mode: the right OWNER_KEY gets you in as the server's one user.
    The first time, that user is created. If an account already exists, the oldest one is used,
    so data made before this mode keeps working."""
    expected = get_settings().owner_key
    if not expected:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, "OWNER_KEY is not set on the server.")
    if owner_lockout.blocked():
        raise HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, "Too many wrong keys. Try again in 15 minutes.")
    # compare_digest takes the same time whether the first or the last letter is wrong.
    if not hmac.compare_digest(body.key.strip().encode(), expected.encode()):
        owner_lockout.failed()
        logger.warning("Wrong owner key")
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Wrong access key")
    owner_lockout.reset()

    user = db.scalar(select(User).order_by(User.created_at, User.id).limit(1))
    if user is None:
        user = User(
            name=(body.name or "").strip() or "Owner",
            email="owner@daybook.local",
            password_hash=hash_password(secrets.token_urlsafe(32)),  # nobody knows it: no password sign-in
            language=body.language,
        )
        db.add(user)
        db.commit()
        db.refresh(user)
        logger.info("Owner account created: %s", user.id)
    return _auth_response(user)


@router.post("/register", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
def register(body: RegisterRequest, db: Session = Depends(get_db)) -> AuthResponse:
    if get_settings().owner_key:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Sign-up is closed on this server.")
    email = body.email.lower()
    if db.scalar(select(User.id).where(User.email == email)) is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, "An account with this email already exists")

    user = User(
        name=body.name,
        email=email,
        password_hash=hash_password(body.password),
        language=body.language,
    )
    db.add(user)
    try:
        db.commit()
    except IntegrityError:  # two sign-ups with the same email at the same moment
        db.rollback()
        raise HTTPException(status.HTTP_409_CONFLICT, "An account with this email already exists")
    db.refresh(user)
    logger.info("New user registered: %s", user.id)
    return _auth_response(user)


@router.post("/login", response_model=AuthResponse)
def login(body: LoginRequest, db: Session = Depends(get_db)) -> AuthResponse:
    user = db.scalar(select(User).where(User.email == body.email.lower()))
    # Same message for "no such user" and "wrong password", so emails can't be probed.
    if user is None or not verify_password(body.password, user.password_hash):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Wrong email or password")
    return _auth_response(user)


@router.get("/me", response_model=UserOut)
def me(user: User = Depends(get_current_user)) -> User:
    return user


@router.patch("/me", response_model=UserOut)
def update_me(body: ProfileUpdate, user: User = Depends(get_current_user), db: Session = Depends(get_db)) -> User:
    """Change your name or language (the app's "Your name" setting)."""
    if body.name is not None:
        user.name = body.name
    if body.language is not None:
        user.language = body.language
    db.commit()
    db.refresh(user)
    return user
