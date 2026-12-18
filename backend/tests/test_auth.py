from datetime import datetime, timedelta, timezone

import jwt

from app.config import get_settings


def auth(token):
    return {"Authorization": f"Bearer {token}"}


def test_register_returns_token_and_user(register):
    token, body = register(language="bn")
    assert token
    assert body["user"]["email"] == "naeem@example.com"
    assert body["user"]["language"] == "bn"
    assert "password" not in str(body)


def test_register_normalizes_email_and_rejects_duplicates(client, register):
    register(email="Naeem@Example.com")
    r = client.post(
        "/api/v1/auth/register",
        json={"name": "X", "email": "naeem@example.com", "password": "secret123"},
    )
    assert r.status_code == 409


def test_register_validates_input(client):
    cases = [
        {"name": "A", "email": "not-an-email", "password": "secret123"},
        {"name": "A", "email": "a@example.com", "password": "short"},
        {"name": "   ", "email": "a@example.com", "password": "secret123"},
        {"name": "A", "email": "a@example.com", "password": "secret123", "language": "fr"},
        {"name": "A", "email": "a@example.com", "password": "ক" * 30},  # 90 bytes, over bcrypt's limit
    ]
    for body in cases:
        assert client.post("/api/v1/auth/register", json=body).status_code == 422, body


def test_login_success_and_failure(client, register):
    register()
    ok = client.post("/api/v1/auth/login", json={"email": "NAEEM@example.com", "password": "secret123"})
    assert ok.status_code == 200
    assert ok.json()["access_token"]

    wrong_pw = client.post("/api/v1/auth/login", json={"email": "naeem@example.com", "password": "nope1234"})
    no_user = client.post("/api/v1/auth/login", json={"email": "who@example.com", "password": "secret123"})
    assert wrong_pw.status_code == no_user.status_code == 401
    assert wrong_pw.json() == no_user.json()


def test_me_requires_valid_token(client, register):
    token, _ = register()
    assert client.get("/api/v1/auth/me", headers=auth(token)).json()["name"] == "Naeem"
    assert client.get("/api/v1/auth/me").status_code == 401
    assert client.get("/api/v1/auth/me", headers=auth("garbage")).status_code == 401


def test_expired_token_is_rejected(client, register):
    _, body = register()
    settings = get_settings()
    past = datetime.now(timezone.utc) - timedelta(days=1)
    expired = jwt.encode(
        {"sub": body["user"]["id"], "iat": past, "exp": past + timedelta(minutes=1)},
        settings.jwt_secret,
        algorithm=settings.jwt_algorithm,
    )
    assert client.get("/api/v1/auth/me", headers=auth(expired)).status_code == 401


def test_categories_lists_built_ins_in_both_languages(client, register):
    token, _ = register()
    cats = client.get("/api/v1/categories", headers=auth(token)).json()
    assert len(cats) == 15
    food = next(c for c in cats if c["name_en"] == "Food")
    assert food["name_bn"] == "খাবার"
    assert food["is_built_in"] is True
    assert client.get("/api/v1/categories").status_code == 401
