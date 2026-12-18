from datetime import date

from app.months import month_text, parse_month, previous_month
from tests.test_finance import add, auth, user  # noqa: F401  (user is a fixture)


def test_trend_has_one_row_per_month_oldest_first(client, user):  # noqa: F811
    token, cats = user
    this = parse_month(None)
    last = previous_month(this)
    add(client, token, type="income", amount="1000", category_id=cats["Salary"], date=this.isoformat())
    add(client, token, type="expense", amount="0.10", category_id=cats["Food"], date=this.isoformat())
    add(client, token, type="expense", amount="0.20", category_id=cats["Food"], date=this.isoformat())
    add(client, token, type="expense", amount="300", category_id=cats["Food"], date=last.isoformat())

    r = client.get("/api/v1/transactions/trend?months=3", headers=auth(token))
    assert r.status_code == 200
    rows = r.json()
    assert [row["month"] for row in rows] == [
        month_text(previous_month(last)),
        month_text(last),
        month_text(this),
    ]
    assert rows[2] == {"month": month_text(this), "income": "1000.00", "expense": "0.30"}
    assert rows[1]["expense"] == "300.00" and rows[1]["income"] == "0.00"
    assert rows[0] == {"month": month_text(previous_month(last)), "income": "0.00", "expense": "0.00"}


def test_trend_limits_and_privacy(client, user, register):  # noqa: F811
    token, cats = user
    add(client, token, type="expense", amount="50", category_id=cats["Food"], date=date.today().isoformat())
    assert client.get("/api/v1/transactions/trend?months=0", headers=auth(token)).status_code == 422
    assert client.get("/api/v1/transactions/trend?months=25", headers=auth(token)).status_code == 422
    other, _ = register(email="other@example.com")
    rows = client.get("/api/v1/transactions/trend", headers=auth(other)).json()
    assert len(rows) == 6
    assert all(row["expense"] == "0.00" for row in rows)


def test_previous_month_wraps_the_year():
    assert previous_month(date(2026, 1, 1)) == date(2025, 12, 1)
