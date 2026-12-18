import pytest

from app.config import get_settings
from app.routers.auth import owner_lockout

KEY = "correct-horse-battery-staple"


@pytest.fixture()
def owner_mode(monkeypatch):
    monkeypatch.setattr(get_settings(), "owner_key", KEY)
    owner_lockout.reset()
    yield
    owner_lockout.reset()


def enter(client, key=KEY, **extra):
    return client.post("/api/v1/auth/owner", json={"key": key, **extra})


def test_owner_key_creates_the_owner_once(client, owner_mode):
    r = enter(client, name="Naeem", language="bn")
    assert r.status_code == 200, r.text
    first = r.json()["user"]
    assert first["name"] == "Naeem" and first["language"] == "bn"
    again = enter(client, name="Someone else").json()["user"]
    assert again["id"] == first["id"]  # same single user
    token = r.json()["access_token"]
    assert client.get("/api/v1/auth/me", headers={"Authorization": f"Bearer {token}"}).status_code == 200


def test_existing_account_becomes_the_owner(client, register, monkeypatch):
    _, made = register(name="Old account")
    monkeypatch.setattr(get_settings(), "owner_key", KEY)
    owner_lockout.reset()
    assert enter(client).json()["user"]["id"] == made["user"]["id"]


def test_wrong_key_and_lockout(client, owner_mode):
    for _ in range(10):
        assert enter(client, key="wrong-key-123").status_code == 401
    # Locked now, even with the right key.
    assert enter(client).status_code == 429


def test_signup_is_closed_in_owner_mode(client, owner_mode):
    r = client.post(
        "/api/v1/auth/register",
        json={"name": "X", "email": "x@example.com", "password": "secret123", "language": "en"},
    )
    assert r.status_code == 403


def test_owner_mode_off_says_so(client):
    assert enter(client).status_code == 503
