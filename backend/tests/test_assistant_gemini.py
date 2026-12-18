"""The Gemini loop, tested with a fake Gemini: no network, no API key."""

from functools import partial
from types import SimpleNamespace

import pytest
from google.genai import errors

from app.assistant_gemini import run_chat_gemini
from app.main import app
from app.routers.assistant import get_engine
from tests.test_finance import add, auth, user  # noqa: F401


def call(name, args, id="c1"):
    return SimpleNamespace(name=name, args=args, id=id)


def answer(text=None, calls=None, finish="STOP", blocked=False):
    content = SimpleNamespace(role="model", parts=["(model turn)"])
    candidate = SimpleNamespace(finish_reason=SimpleNamespace(name=finish), content=content)
    return SimpleNamespace(candidates=[] if blocked else [candidate], function_calls=calls, text=text)


class FakeGemini:
    def __init__(self, *replies):
        self.replies = list(replies)
        self.requests = []

    def generate_content(self, *, model, contents, config):
        self.requests.append({"model": model, "contents": list(contents), "config": config})
        reply = self.replies.pop(0)
        if isinstance(reply, Exception):
            raise reply
        return reply


@pytest.fixture()
def gemini(client):
    def use(*replies):
        fake = FakeGemini(*replies)
        app.dependency_overrides[get_engine] = lambda: partial(run_chat_gemini, fake, "gemini-test")
        return fake

    return use


def chat(client, token, message):
    return client.post("/api/v1/assistant/chat", headers=auth(token), json={"message": message})


def test_answers_with_real_numbers(client, user, gemini):  # noqa: F811
    token, cats = user
    add(client, token, type="expense", amount="450", category_id=cats["Food"])
    fake = gemini(answer(calls=[call("get_month_summary", {"month": None})]), answer(text="You spent ৳450."))
    r = chat(client, token, "How much did I spend?")
    assert r.json() == {"reply": "You spent ৳450.", "proposals": []}

    first = fake.requests[0]
    assert first["model"] == "gemini-test"
    assert first["config"].automatic_function_calling.disable is True
    names = [f.name for f in first["config"].tools[0].function_declarations]
    assert "propose_transaction" in names and "get_month_summary" in names
    # Second request: user turn, Gemini's own turn sent back unchanged, then the tool result.
    second = fake.requests[1]["contents"]
    assert second[1].parts == ["(model turn)"]
    result = second[2].parts[0].function_response
    assert second[2].role == "tool" and result.name == "get_month_summary" and result.id == "c1"
    assert '"expense": "450.00"' in result.response["result"]


def test_proposal_is_not_saved_and_bad_input_is_an_error(client, user, gemini):  # noqa: F811
    token, cats = user
    fake = gemini(
        answer(calls=[call("propose_transaction", {"type": "expense", "amount": "-1", "category_id": cats["Food"],
                                                   "date": None, "note": None})]),
        answer(calls=[call("propose_task", {"title": "Pay rent", "priority": "high", "due_date": None}, id="c2")]),
        answer(text="Tap Save on the card."),
    )
    r = chat(client, token, "remind me to pay rent")
    assert [p["kind"] for p in r.json()["proposals"]] == ["task"]
    assert "error" in fake.requests[1]["contents"][-1].parts[0].function_response.response
    assert client.get("/api/v1/tasks", headers=auth(token)).json() == []


def test_history_is_sent_with_gemini_roles(client, register, gemini):
    token, _ = register()
    gemini(answer(text="Hello!"))
    chat(client, token, "hi")
    fake = gemini(answer(text="Again."))
    chat(client, token, "again")
    roles = [c.role for c in fake.requests[0]["contents"]]
    assert roles == ["user", "model", "user"]


@pytest.mark.parametrize("kwargs", [{"blocked": True}, {"finish": "SAFETY"}])
def test_blocked_answers_get_a_polite_reply(client, register, gemini, kwargs):
    token, _ = register(language="bn")
    gemini(answer(**kwargs))
    assert "দুঃখিত" in chat(client, token, "x").json()["reply"]


def test_free_limit_reached_is_a_429_with_a_clear_message(client, register, gemini):
    token, _ = register()
    gemini(errors.ClientError(429, {"error": {"message": "Resource exhausted", "status": "RESOURCE_EXHAUSTED"}}))
    r = chat(client, token, "hi")
    assert r.status_code == 429
    assert "limit" in r.json()["detail"]
    # Nothing is stored when the AI fails.
    assert client.get("/api/v1/assistant/history", headers=auth(token)).json() == []


def test_real_gemini_client_stays_open(monkeypatch):
    """Regression: the genai.Client used to be dropped right away, which closed its
    connection, so every chat failed with "Could not reach the AI service."."""
    import gc

    from app.config import get_settings
    from app.routers import assistant as router

    settings = get_settings()
    monkeypatch.setattr(settings, "ai_provider", "gemini")
    monkeypatch.setattr(settings, "gemini_api_key", "test-key")
    router._gemini_client.cache_clear()
    engine = get_engine()
    gc.collect()
    models = engine.args[0]
    assert models._api_client._httpx_client.is_closed is False
    router._gemini_client.cache_clear()


def test_pasted_key_is_stripped():
    from app.config import Settings

    assert Settings(gemini_api_key="  AQ.abc\n").gemini_api_key == "AQ.abc"


class TimeoutException(Exception):
    """Stands in for httpx's ReadTimeout (matched by class name, like httpx2's)."""


def test_two_things_in_one_message_give_two_save_cards(client, user, gemini):  # noqa: F811
    token, cats = user
    gemini(
        answer(calls=[
            call("propose_transaction", {"type": "expense", "amount": "200", "category_id": cats["Transport"],
                                         "date": None, "note": "CNG to Amberkhana"}),
            call("propose_task", {"title": "12:20 bus to class", "priority": "medium", "due_date": None}, id="c2"),
        ]),
        answer(text="Tap Save on both cards."),
    )
    r = chat(client, token, "add 200 taka cng and a task for the 12:20 bus")
    assert r.status_code == 200
    assert [p["kind"] for p in r.json()["proposals"]] == ["transaction", "task"]


def test_slow_ai_gives_a_reply_and_keeps_the_cards(client, user, gemini):  # noqa: F811
    token, cats = user
    gemini(
        answer(calls=[call("propose_task", {"title": "Bus", "priority": "medium", "due_date": None})]),
        TimeoutException("read timed out"),
    )
    r = chat(client, token, "add a task")
    assert r.status_code == 200
    assert "too long" in r.json()["reply"]
    assert [p["kind"] for p in r.json()["proposals"]] == ["task"]


def test_time_budget_stops_before_the_app_gives_up(client, register, gemini):
    token, _ = register()
    fake = FakeGemini(answer(text="never sent"))
    app.dependency_overrides[get_engine] = lambda: partial(run_chat_gemini, fake, "gemini-test", time_budget=0)
    r = chat(client, token, "hi")
    assert r.status_code == 200 and "too long" in r.json()["reply"]
    assert fake.requests == []


def test_model_without_thinking_setting_is_retried_without_it(client, register, gemini):
    token, _ = register()
    fake = gemini(
        errors.ClientError(400, {"error": {"message": "Thinking level is not supported for this model.",
                                           "status": "INVALID_ARGUMENT"}}),
        answer(text="Hi!"),
    )
    r = chat(client, token, "hello there")
    assert r.status_code == 200 and r.json()["reply"] == "Hi!"
    assert fake.requests[1]["config"].thinking_config is None


def test_unknown_model_says_which_setting_to_fix(client, register, gemini):
    token, _ = register()
    gemini(errors.ClientError(404, {"error": {"message": "models/x is not found", "status": "NOT_FOUND"}}))
    r = chat(client, token, "hello there")
    assert r.status_code == 503 and "GEMINI_MODEL" in r.json()["detail"]
