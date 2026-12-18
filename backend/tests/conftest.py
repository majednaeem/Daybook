"""Test setup: a fresh database for every test.

By default tests use an in-memory SQLite database, so they need nothing installed.
Set TEST_DATABASE_URL to run them against a real (empty, throwaway) PostgreSQL database.
"""

import os

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, insert
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import models
from app.database import Base, get_db
from app.main import app
from app.seed import built_in_category_rows

TEST_DATABASE_URL = os.getenv("TEST_DATABASE_URL", "sqlite+pysqlite:///:memory:")

if TEST_DATABASE_URL.startswith("sqlite"):
    engine = create_engine(
        TEST_DATABASE_URL, connect_args={"check_same_thread": False}, poolclass=StaticPool
    )
else:
    engine = create_engine(TEST_DATABASE_URL)

TestingSession = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)


@pytest.fixture()
def db():
    Base.metadata.drop_all(engine)
    Base.metadata.create_all(engine)
    with engine.begin() as conn:
        conn.execute(insert(models.Category), built_in_category_rows())
    session = TestingSession()
    try:
        yield session
    finally:
        session.close()


@pytest.fixture()
def client(db):
    def _get_db():
        yield db

    app.dependency_overrides[get_db] = _get_db
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()


@pytest.fixture()
def register(client):
    """Registers a user and returns (token, response json)."""

    def _register(email="naeem@example.com", password="secret123", name="Naeem", language="en"):
        r = client.post(
            "/api/v1/auth/register",
            json={"name": name, "email": email, "password": password, "language": language},
        )
        assert r.status_code == 201, r.text
        return r.json()["access_token"], r.json()

    return _register
