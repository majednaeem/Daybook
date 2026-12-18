from datetime import date

import pytest


def auth(token):
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture()
def user(client, register):
    """A signed-in user plus a lookup of built-in category ids by English name."""
    token, _ = register()
    cats = {c["name_en"]: c["id"] for c in client.get("/api/v1/categories", headers=auth(token)).json()}
    return token, cats


def add(client, token, **body):
    r = client.post("/api/v1/transactions", headers=auth(token), json=body)
    assert r.status_code == 201, r.text
    return r.json()


def test_create_expense_and_list_by_month(client, user):
    token, cats = user
    t = add(client, token, type="expense", amount="450", category_id=cats["Food"], date="2026-12-10", note=" lunch ")
    assert t["amount"] == "450.00"  # money comes back as an exact string
    assert t["category_en"] == "Food" and t["category_bn"] == "খাবার"
    assert t["note"] == "lunch"

    add(client, token, type="income", amount=50000, category_id=cats["Salary"], date="2026-11-30")

    dec = client.get("/api/v1/transactions?month=2026-12", headers=auth(token)).json()
    nov = client.get("/api/v1/transactions?month=2026-11", headers=auth(token)).json()
    assert [x["note"] for x in dec] == ["lunch"]
    assert [x["type"] for x in nov] == ["income"]


def test_date_defaults_to_today(client, user):
    token, cats = user
    t = add(client, token, type="expense", amount="20", category_id=cats["Transport"])
    assert t["date"] == str(date.today())


def test_invalid_money_is_rejected(client, user):
    token, cats = user
    bad = [
        {"type": "expense", "amount": "0", "category_id": cats["Food"]},
        {"type": "expense", "amount": "-5", "category_id": cats["Food"]},
        {"type": "expense", "amount": "10.555", "category_id": cats["Food"]},
        {"type": "expense", "amount": "abc", "category_id": cats["Food"]},
        {"type": "spend", "amount": "10", "category_id": cats["Food"]},
        {"type": "expense", "amount": "10", "category_id": cats["Salary"]},  # income category
        {"type": "expense", "amount": "10", "category_id": "00000000-0000-0000-0000-000000000000"},
    ]
    for body in bad:
        assert client.post("/api/v1/transactions", headers=auth(token), json=body).status_code == 422, body


def test_month_parameter_is_checked(client, user):
    token, _ = user
    assert client.get("/api/v1/transactions?month=2026-13", headers=auth(token)).status_code == 422
    assert client.get("/api/v1/transactions/summary?month=Dec", headers=auth(token)).status_code == 422


def test_summary_adds_up_exactly(client, user):
    token, cats = user
    add(client, token, type="income", amount="50000", category_id=cats["Salary"], date="2026-12-01")
    add(client, token, type="expense", amount="0.10", category_id=cats["Food"], date="2026-12-02")
    add(client, token, type="expense", amount="0.20", category_id=cats["Food"], date="2026-12-03")
    add(client, token, type="expense", amount="1200", category_id=cats["Transport"], date="2026-12-04")
    add(client, token, type="expense", amount="999", category_id=cats["Food"], date="2026-11-30")  # other month

    s = client.get("/api/v1/transactions/summary?month=2026-12", headers=auth(token)).json()
    assert s["month"] == "2026-12"
    assert s["income"] == "50000.00"
    assert s["expense"] == "1200.30"  # 0.10 + 0.20 is exact, no floating-point error
    assert s["balance"] == "48799.70"
    assert [(c["category_en"], c["total"]) for c in s["expense_by_category"]] == [
        ("Transport", "1200.00"),
        ("Food", "0.30"),
    ]


def test_empty_month_summary_is_zero(client, user):
    token, _ = user
    s = client.get("/api/v1/transactions/summary?month=2020-01", headers=auth(token)).json()
    assert (s["income"], s["expense"], s["balance"], s["expense_by_category"]) == ("0.00", "0.00", "0.00", [])


def test_update_and_delete(client, user):
    token, cats = user
    t = add(client, token, type="expense", amount="100", category_id=cats["Food"], date="2026-12-05")

    r = client.patch(f"/api/v1/transactions/{t['id']}", headers=auth(token), json={"amount": "150.5", "note": "dinner"})
    assert r.status_code == 200
    assert (r.json()["amount"], r.json()["note"], r.json()["category_en"]) == ("150.50", "dinner", "Food")

    # Changing type to income needs an income category
    assert client.patch(f"/api/v1/transactions/{t['id']}", headers=auth(token), json={"type": "income"}).status_code == 422
    r = client.patch(
        f"/api/v1/transactions/{t['id']}", headers=auth(token), json={"type": "income", "category_id": cats["Gift"]}
    )
    assert r.json()["type"] == "income"

    assert client.delete(f"/api/v1/transactions/{t['id']}", headers=auth(token)).status_code == 204
    assert client.get("/api/v1/transactions?month=2026-12", headers=auth(token)).json() == []


def test_users_cannot_touch_each_others_money(client, register):
    a, _ = register(email="a@example.com")
    b, _ = register(email="b@example.com")
    cats = {c["name_en"]: c["id"] for c in client.get("/api/v1/categories", headers=auth(a)).json()}
    t = add(client, a, type="expense", amount="10", category_id=cats["Food"], date="2026-12-01")

    assert client.get("/api/v1/transactions?month=2026-12", headers=auth(b)).json() == []
    assert client.get("/api/v1/transactions/summary?month=2026-12", headers=auth(b)).json()["expense"] == "0.00"
    assert client.patch(f"/api/v1/transactions/{t['id']}", headers=auth(b), json={"amount": "1"}).status_code == 404
    assert client.delete(f"/api/v1/transactions/{t['id']}", headers=auth(b)).status_code == 404


def test_budget_tracks_spending(client, user):
    token, cats = user
    r = client.put("/api/v1/budgets", headers=auth(token), json={"category_id": cats["Food"], "month": "2026-12", "amount": "5000"})
    assert r.status_code == 200
    budget = r.json()
    assert (budget["amount"], budget["spent"], budget["remaining"]) == ("5000.00", "0.00", "5000.00")

    add(client, token, type="expense", amount="3200", category_id=cats["Food"], date="2026-12-03")
    add(client, token, type="expense", amount="2000", category_id=cats["Food"], date="2026-12-09")
    add(client, token, type="expense", amount="700", category_id=cats["Transport"], date="2026-12-09")  # other category

    budgets = client.get("/api/v1/budgets?month=2026-12", headers=auth(token)).json()
    assert len(budgets) == 1
    assert (budgets[0]["spent"], budgets[0]["remaining"]) == ("5200.00", "-200.00")  # over by 200

    # Setting again changes the amount instead of creating a second budget
    client.put("/api/v1/budgets", headers=auth(token), json={"category_id": cats["Food"], "month": "2026-12", "amount": "6000"})
    budgets = client.get("/api/v1/budgets?month=2026-12", headers=auth(token)).json()
    assert len(budgets) == 1 and budgets[0]["remaining"] == "800.00"

    # Other months are separate
    assert client.get("/api/v1/budgets?month=2027-01", headers=auth(token)).json() == []

    assert client.delete(f"/api/v1/budgets/{budgets[0]['id']}", headers=auth(token)).status_code == 204
    assert client.get("/api/v1/budgets?month=2026-12", headers=auth(token)).json() == []


def test_budget_needs_expense_category_and_valid_month(client, user):
    token, cats = user
    put = lambda body: client.put("/api/v1/budgets", headers=auth(token), json=body).status_code  # noqa: E731
    assert put({"category_id": cats["Salary"], "month": "2026-12", "amount": "10"}) == 422
    assert put({"category_id": cats["Food"], "month": "2026-12-01", "amount": "10"}) == 422
    assert put({"category_id": cats["Food"], "month": "2026-12", "amount": "0"}) == 422
