"""Simple money messages are understood without the AI: instant, and they work with no API key."""

from datetime import date

import pytest

from app.config import get_settings
from app.quick_commands import quick_transaction
from tests.test_finance import auth


class _User:
    language = "bn"


@pytest.mark.parametrize(
    ("message", "kind", "amount", "category", "note"),
    [
        ("add 50 taka cng bara", "expense", "50.00", "Transport", "cng bara"),
        ("Add 120 tk rickshaw", "expense", "120.00", "Transport", "rickshaw"),
        ("৫০ টাকা রিকশা", "expense", "50.00", "Transport", "রিকশা"),
        ("lunch 1,250.5 taka", "expense", "1250.50", "Food", "lunch"),
        ("biddut bill 450 tk", "expense", "450.00", "Bills", "biddut bill"),
        ("basa vara 8000 taka", "expense", "8000.00", "Rent", "basa vara"),
        ("salary 20000 pelam", "income", "20000.00", "Salary", "salary"),
        ("add 300 taka", "expense", "300.00", "Other", None),
    ],
)
def test_simple_messages(db, message, kind, amount, category, note):
    p = quick_transaction(message, _User(), db, today=date(2026, 12, 18))
    assert p is not None
    assert (p["type"], p["amount"], p["category_en"], p["note"], p["date"]) == (
        kind,
        amount,
        category,
        note,
        "2026-12-18",
    )


def test_yesterday(db):
    p = quick_transaction("gotokal 80 tk cha nasta", _User(), db, today=date(2026, 12, 18))
    assert p["date"] == "2026-12-17" and p["category_en"] == "Food"


@pytest.mark.parametrize(
    "message",
    [
        "how much did I spend on food this month?",
        "koto khoroch holo 500 taka er moddhe",
        "add 200 taka cng and kalke 12:20 er bus task a add koro",
        "remind me to pay 500 taka rent",
        "50",  # too vague
        "add 50 and 60 taka",  # two amounts
        "hello",
    ],
)
def test_everything_else_goes_to_the_ai(db, message):
    assert quick_transaction(message, _User(), db) is None


def test_works_without_an_api_key_and_saves_nothing(client, register, monkeypatch):
    monkeypatch.setattr(get_settings(), "gemini_api_key", "")
    token, _ = register(language="bn")
    r = client.post("/api/v1/assistant/chat", headers=auth(token), json={"message": "add 50 taka cng bara"})
    assert r.status_code == 200
    body = r.json()
    assert body["proposals"][0]["category_en"] == "Transport"
    assert "সেভ" in body["reply"]
    assert client.get("/api/v1/transactions?month=2026-12", headers=auth(token)).json() == []

    # A real question still needs the key.
    r = client.post("/api/v1/assistant/chat", headers=auth(token), json={"message": "how much did I spend?"})
    assert r.status_code == 503
