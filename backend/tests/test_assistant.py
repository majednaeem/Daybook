"""The assistant is tested with a fake Claude: no network, no API key, same code path."""

from functools import partial
from types import SimpleNamespace

import pytest

from app.config import get_settings
from app.main import app
from app.assistant_claude import run_chat_claude
from app.routers.assistant import get_engine
from tests.test_finance import add, auth, user  # noqa: F401


def text(t):
    return SimpleNamespace(type="text", text=t)


def tool(name, input, id="call_1"):
    return SimpleNamespace(type="tool_use", name=name, input=input, id=id)


def reply(*blocks, stop="end_turn"):
    return SimpleNamespace(content=list(blocks), stop_reason=stop)


class FakeClaude:
    """Gives back the prepared replies in order and remembers every request."""

    def __init__(self, *replies):
        self.replies = list(replies)
        self.requests = []

    def create(self, **kwargs):
        # copy messages: the real loop keeps appending to the same list
        self.requests.append({**kwargs, "messages": list(kwargs["messages"])})
        return self.replies.pop(0)


@pytest.fixture()
def fake(client):
    holder = {}

    def use(*replies):
        holder["llm"] = FakeClaude(*replies)
        app.dependency_overrides[get_engine] = lambda: partial(run_chat_claude, holder["llm"], "claude-opus-5-5")
        return holder["llm"]

    return use


def chat(client, token, message):
    return client.post("/api/v1/assistant/chat", headers=auth(token), json={"message": message})


@pytest.mark.parametrize(
    ("provider", "key_name"),
    [("gemini", "GEMINI_API_KEY"), ("auto", "GEMINI_API_KEY"), ("groq", "GROQ_API_KEY"), ("anthropic", "ANTHROPIC_API_KEY")],
)
def test_without_api_key_the_assistant_says_how_to_set_it_up(client, register, monkeypatch, provider, key_name):
    monkeypatch.setattr(get_settings(), "ai_provider", provider)
    monkeypatch.setattr(get_settings(), "gemini_api_key", "")
    monkeypatch.setattr(get_settings(), "anthropic_api_key", "")
    monkeypatch.setattr(get_settings(), "groq_api_key", "")
    token, _ = register()
    r = chat(client, token, "hi")
    assert r.status_code == 503
    assert key_name in r.json()["detail"]


def test_auto_is_the_default_provider():
    from app.config import Settings

    assert Settings().ai_provider == "auto"


def test_answers_with_numbers_from_the_tool(client, user, fake):  # noqa: F811
    token, cats = user
    add(client, token, type="expense", amount="450", category_id=cats["Food"])
    llm = fake(
        reply(tool("get_month_summary", {"month": None}), stop="tool_use"),
        reply(text("You spent ৳450 this month.")),
    )
    r = chat(client, token, "How much did I spend?")
    assert r.status_code == 200, r.text
    assert r.json() == {"reply": "You spent ৳450 this month.", "proposals": []}

    first = llm.requests[0]
    assert first["model"] == "claude-opus-5-5"
    assert first["thinking"] == {"type": "adaptive"}
    assert first["fallbacks"] == "default"
    assert all(t["strict"] for t in first["tools"])
    # The tool result sent back to Claude holds the real total from the database.
    result = llm.requests[1]["messages"][-1]["content"][0]
    assert result["is_error"] is False and '"expense": "450.00"' in result["content"]


def test_proposals_are_not_saved(client, user, fake):  # noqa: F811
    token, cats = user
    fake(
        reply(
            tool("propose_transaction", {"type": "expense", "amount": "120", "category_id": cats["Transport"],
                                         "date": None, "note": "rickshaw"}, id="a"),
            tool("propose_task", {"title": "Pay rent", "priority": "high", "due_date": "2026-12-31"}, id="b"),
            stop="tool_use",
        ),
        reply(text("Check the cards and tap Save.")),
    )
    r = chat(client, token, "add 120 rickshaw and remind me to pay rent")
    proposals = r.json()["proposals"]
    assert [p["kind"] for p in proposals] == ["transaction", "task"]
    assert proposals[0]["amount"] == "120.00" and proposals[0]["category_en"] == "Transport"
    assert proposals[1]["title"] == "Pay rent"
    # Nothing was written.
    assert client.get("/api/v1/transactions", headers=auth(token)).json() == []
    assert client.get("/api/v1/tasks", headers=auth(token)).json() == []


def test_bad_tool_input_goes_back_to_claude_as_an_error(client, user, fake):  # noqa: F811
    token, cats = user
    llm = fake(
        reply(tool("propose_transaction", {"type": "expense", "amount": "-5", "category_id": cats["Food"],
                                           "date": None, "note": None}), stop="tool_use"),
        reply(tool("get_month_summary", {"month": "December"}, id="c2"), stop="tool_use"),
        reply(text("Sorry, what amount?")),
    )
    r = chat(client, token, "add minus five")
    assert r.json()["proposals"] == []
    assert llm.requests[1]["messages"][-1]["content"][0]["is_error"] is True
    assert llm.requests[2]["messages"][-1]["content"][0]["is_error"] is True


def test_cannot_read_someone_elses_data(client, user, register, fake):  # noqa: F811
    token, cats = user
    add(client, token, type="expense", amount="999", category_id=cats["Food"])
    other, _ = register(email="other@example.com")
    llm = fake(reply(tool("list_transactions", {"month": None, "type": None}), stop="tool_use"), reply(text("None.")))
    chat(client, other, "show my spending")
    assert llm.requests[1]["messages"][-1]["content"][0]["content"] == "[]"


def test_refusal_and_history(client, register, fake):
    token, _ = register(language="bn")
    fake(reply(text("Hello!")), reply(stop="refusal"))
    assert chat(client, token, "hi").json()["reply"] == "Hello!"
    llm2 = fake(reply(stop="refusal"))
    r = chat(client, token, "something")
    assert "দুঃখিত" in r.json()["reply"]
    # The earlier turn is sent along so Claude remembers it.
    assert llm2.requests[0]["messages"][:2] == [
        {"role": "user", "content": "hi"},
        {"role": "assistant", "content": "Hello!"},
    ]
    h = client.get("/api/v1/assistant/history", headers=auth(token)).json()
    assert [m["role"] for m in h] == ["user", "assistant", "user", "assistant"]
    assert client.delete("/api/v1/assistant/history", headers=auth(token)).status_code == 204
    assert client.get("/api/v1/assistant/history", headers=auth(token)).json() == []
