from datetime import date, timedelta


def auth(token):
    return {"Authorization": f"Bearer {token}"}


def test_create_and_list_tasks(client, register):
    token, _ = register()
    r = client.post("/api/v1/tasks", headers=auth(token), json={"title": "  Buy rice  ", "priority": "high"})
    assert r.status_code == 201
    task = r.json()
    assert task["title"] == "Buy rice"  # spaces trimmed
    assert task["priority"] == "high"
    assert task["is_done"] is False
    assert task["due_date"] is None

    tasks = client.get("/api/v1/tasks", headers=auth(token)).json()
    assert [t["title"] for t in tasks] == ["Buy rice"]


def test_default_priority_is_medium(client, register):
    token, _ = register()
    r = client.post("/api/v1/tasks", headers=auth(token), json={"title": "Call mother"})
    assert r.json()["priority"] == "medium"


def test_invalid_task_is_rejected(client, register):
    token, _ = register()
    for body in [{"title": ""}, {"title": "   "}, {"title": "x" * 201}, {"title": "A", "priority": "urgent"},
                 {"title": "A", "due_date": "not-a-date"}]:
        assert client.post("/api/v1/tasks", headers=auth(token), json=body).status_code == 422, body


def test_tasks_require_sign_in(client):
    assert client.get("/api/v1/tasks").status_code == 401
    assert client.post("/api/v1/tasks", json={"title": "x"}).status_code == 401


def test_order_open_first_then_due_date_then_priority(client, register):
    token, _ = register()
    today = date.today()

    def add(title, **extra):
        return client.post("/api/v1/tasks", headers=auth(token), json={"title": title, **extra}).json()

    add("no date, low", priority="low")
    add("tomorrow", due_date=str(today + timedelta(days=1)))
    add("today, low", due_date=str(today), priority="low")
    add("today, high", due_date=str(today), priority="high")
    finished = add("finished", due_date=str(today - timedelta(days=5)))
    client.patch(f"/api/v1/tasks/{finished['id']}", headers=auth(token), json={"is_done": True})

    titles = [t["title"] for t in client.get("/api/v1/tasks", headers=auth(token)).json()]
    assert titles == ["today, high", "today, low", "tomorrow", "no date, low", "finished"]

    open_titles = [t["title"] for t in client.get("/api/v1/tasks?done=false", headers=auth(token)).json()]
    assert "finished" not in open_titles
    done_titles = [t["title"] for t in client.get("/api/v1/tasks?done=true", headers=auth(token)).json()]
    assert done_titles == ["finished"]


def test_patch_changes_only_sent_fields(client, register):
    token, _ = register()
    task = client.post(
        "/api/v1/tasks", headers=auth(token), json={"title": "Pay bill", "priority": "high", "due_date": "2027-01-05"}
    ).json()

    r = client.patch(f"/api/v1/tasks/{task['id']}", headers=auth(token), json={"is_done": True})
    assert r.status_code == 200
    assert r.json()["is_done"] is True
    assert r.json()["title"] == "Pay bill"
    assert r.json()["due_date"] == "2027-01-05"

    # due_date can be removed with null; title cannot be null
    r = client.patch(f"/api/v1/tasks/{task['id']}", headers=auth(token), json={"due_date": None})
    assert r.json()["due_date"] is None
    assert client.patch(f"/api/v1/tasks/{task['id']}", headers=auth(token), json={"title": None}).status_code == 422


def test_delete_task(client, register):
    token, _ = register()
    task = client.post("/api/v1/tasks", headers=auth(token), json={"title": "Temp"}).json()
    assert client.delete(f"/api/v1/tasks/{task['id']}", headers=auth(token)).status_code == 204
    assert client.get("/api/v1/tasks", headers=auth(token)).json() == []
    assert client.delete(f"/api/v1/tasks/{task['id']}", headers=auth(token)).status_code == 404


def test_users_cannot_see_or_change_each_others_tasks(client, register):
    naeem, _ = register(email="naeem@example.com")
    other, _ = register(email="other@example.com")
    task = client.post("/api/v1/tasks", headers=auth(naeem), json={"title": "Private"}).json()

    assert client.get("/api/v1/tasks", headers=auth(other)).json() == []
    assert client.patch(f"/api/v1/tasks/{task['id']}", headers=auth(other), json={"is_done": True}).status_code == 404
    assert client.delete(f"/api/v1/tasks/{task['id']}", headers=auth(other)).status_code == 404
    # still there and unchanged for the owner
    mine = client.get("/api/v1/tasks", headers=auth(naeem)).json()
    assert mine[0]["is_done"] is False


def test_due_time_is_kept_with_a_date_and_dropped_without(client, register):
    token, _ = register()
    h = {"Authorization": f"Bearer {token}"}
    t = client.post("/api/v1/tasks", headers=h, json={"title": "Bus", "due_date": "2026-12-19", "due_time": "12:20"}).json()
    assert t["due_time"] == "12:20:00"
    no_day = client.post("/api/v1/tasks", headers=h, json={"title": "X", "due_time": "09:00"}).json()
    assert no_day["due_time"] is None
    cleared = client.patch(f"/api/v1/tasks/{t['id']}", headers=h, json={"due_date": None}).json()
    assert cleared["due_time"] is None


def test_change_my_name(client, register):
    token, _ = register()
    h = {"Authorization": f"Bearer {token}"}
    r = client.patch("/api/v1/auth/me", headers=h, json={"name": "  Naeem  "})
    assert r.status_code == 200 and r.json()["name"] == "Naeem"
    assert client.get("/api/v1/auth/me", headers=h).json()["name"] == "Naeem"
    assert client.patch("/api/v1/auth/me", headers=h, json={"name": " "}).status_code == 422
