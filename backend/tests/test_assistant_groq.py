"""The Groq loop, tested with a fake Groq: no network, no API key."""

import json
from functools import partial
from types import SimpleNamespace

import httpx
import pytest

import groq
from app.assistant import AssistantError, AssistantResult
from app.assistant_groq import run_chat_groq
from app.config import get_settings
from app.main import app
from app.routers import assistant as router
from app.routers.assistant import get_engine
from tests.test_finance import auth, user  # noqa: F401


def call(name, args, id="call_1"):
    return SimpleNamespace(id=id, type="function", function=SimpleNamespace(name=name, arguments=json.dumps(args)))


def answer(text=None, calls=None, finish="stop"):
    message = SimpleNamespace(content=text, tool_calls=calls)
    return SimpleNamespace(choices=[SimpleNamespace(message=message, finish_reason=finish)])


def status_error(cls, code, body="error"):
    request = httpx.Request("POST", "https://api.groq.com/openai/v1/chat/completions")
    return cls(body, response=httpx.Response(code, request=request), body=None)


class FakeGroq:
    def __init__(self, *replies):
        self.replies = list(replies)
        self.requests = []

    def create(self, **kwargs):
        self.requests.append({**kwargs, "messages": [dict(m) for m in kwargs["messages"]]})
        reply = self.replies.pop(0)
        if isinstance(reply, Exception):
            raise reply
        return reply


@pytest.fixture()
def use_groq(client):
    def use(*replies, model="openai/gpt-oss-120b"):
        fake = FakeGroq(*replies)
        app.dependency_overrides[get_engine] = lambda: partial(run_chat_groq, fake, model)
        return fake

    return use


def chat(client, token, message):
    return client.post("/api/v1/assistant/chat", headers=auth(token), json={"message": message})


def test_two_things_become_two_cards_and_nothing_is_saved(client, user, use_groq):  # noqa: F811
    token, cats = user
    fake = use_groq(
        answer(calls=[call("propose_transaction", {"type": "expense", "amount": "200", "category_id": cats["Transport"],
                                                   "date": None, "note": "CNG"})]),
        answer(calls=[call("propose_task", {"title": "Bus at 12:20", "priority": "medium", "due_date": None},
                           id="call_2")]),
        answer(text="Tap Save on both cards."),
    )
    r = chat(client, token, "add 200 taka cng and a task for the 12:20 bus")
    assert r.status_code == 200
    assert [p["kind"] for p in r.json()["proposals"]] == ["transaction", "task"]
    assert r.json()["reply"] == "Tap Save on both cards."
    # The tool result went back with the matching id, and the model thinks only a little.
    second = fake.requests[1]
    assert second["messages"][-1]["role"] == "tool" and second["messages"][-1]["tool_call_id"] == "call_1"
    assert second["reasoning_effort"] == "low"
    assert second["tools"][0]["type"] == "function"
    assert client.get("/api/v1/transactions?month=2026-12", headers=auth(token)).json() == []


def test_bad_tool_input_goes_back_as_an_error(client, user, use_groq):  # noqa: F811
    token, _ = user
    fake = use_groq(
        answer(calls=[call("propose_transaction", {"type": "expense", "amount": "-5"})]),
        answer(text="Sorry, what amount?"),
    )
    r = chat(client, token, "please add something for me")
    assert r.json()["proposals"] == []
    assert fake.requests[1]["messages"][-1]["content"].startswith("Error")


def test_llama_models_get_no_reasoning_setting(client, user, use_groq):  # noqa: F811
    token, _ = user
    fake = use_groq(answer(text="Hi"), model="llama-3.3-70b-versatile")
    chat(client, token, "hello there")
    assert "reasoning_effort" not in fake.requests[0]


def test_broken_tool_call_is_asked_again_once(client, user, use_groq):  # noqa: F811
    token, _ = user
    use_groq(status_error(groq.BadRequestError, 400, "tool_use_failed"), answer(text="Done"))
    assert chat(client, token, "hello there").json()["reply"] == "Done"


@pytest.mark.parametrize(
    ("error", "status", "words"),
    [
        (lambda: status_error(groq.RateLimitError, 429), 429, "limit"),
        (lambda: status_error(groq.AuthenticationError, 401), 503, "GROQ_API_KEY"),
        (lambda: status_error(groq.NotFoundError, 404), 503, "GROQ_MODEL"),
    ],
)
def test_errors_have_clear_messages(client, user, use_groq, error, status, words):  # noqa: F811
    token, _ = user
    use_groq(error())
    r = chat(client, token, "hello there")
    assert r.status_code == status and words in r.json()["detail"]


def test_slow_groq_gives_a_polite_reply(client, user, use_groq):  # noqa: F811
    token, _ = user
    use_groq(groq.APITimeoutError(httpx.Request("POST", "https://api.groq.com")))
    r = chat(client, token, "hello there")
    assert r.status_code == 200 and "long" in r.json()["reply"]


def test_groq_is_used_when_its_key_is_set_and_gemini_is_the_backup(monkeypatch):
    settings = get_settings()
    monkeypatch.setattr(settings, "ai_provider", "auto")
    monkeypatch.setattr(settings, "groq_api_key", "gsk-test")
    monkeypatch.setattr(settings, "gemini_api_key", "")
    router._groq_client.cache_clear()
    engine = get_engine()
    assert engine.func is run_chat_groq and engine.args[1] == settings.groq_model
    router._groq_client.cache_clear()


def test_backup_ai_answers_when_the_main_one_is_busy():
    def busy(*_):
        raise AssistantError(429, "limit")

    def backup(*_):
        return AssistantResult(reply="from backup", proposals=[])

    def broken_key(*_):
        raise AssistantError(400, "bad request")

    assert router._with_fallback(busy, backup)(None, None, [], "hi").reply == "from backup"
    with pytest.raises(AssistantError):
        router._with_fallback(broken_key, backup)(None, None, [], "hi")
