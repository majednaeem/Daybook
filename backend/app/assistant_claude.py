"""Conversation loop for Claude (Anthropic). Used when AI_PROVIDER=anthropic."""

from typing import Any, Protocol

from sqlalchemy.orm import Session

from app.assistant import (
    MAX_TOOL_ROUNDS,
    SYSTEM_PROMPT,
    TOOLS,
    AssistantError,
    AssistantResult,
    ToolBox,
    canned,
    context_line,
    run_tool,
)
from app.models import User

# strict: Claude's tool inputs always match the schema exactly.
TOOLS_STRICT = [{**t, "strict": True} for t in TOOLS]


class ClaudeMessages(Protocol):
    """The Anthropic client's beta.messages (tests pass a fake with the same create())."""

    def create(self, **kwargs: Any) -> Any: ...


def _text_of(response: Any) -> str:
    return "\n".join(b.text for b in response.content if getattr(b, "type", None) == "text").strip()


def run_chat_claude(
    llm: ClaudeMessages, model: str, user: User, db: Session, history: list[dict], message: str
) -> AssistantResult:
    """Sends the chat to Claude and runs the tools it asks for until it gives a final answer."""
    import anthropic

    system = [{"type": "text", "text": SYSTEM_PROMPT}, {"type": "text", "text": context_line(user)}]
    messages: list[dict] = [*history, {"role": "user", "content": message}]
    box = ToolBox(user, db)

    for _ in range(MAX_TOOL_ROUNDS):
        try:
            response = llm.create(
                model=model,
                max_tokens=8000,
                betas=["server-side-fallback-2026-07-01"],
                fallbacks="default",  # if this model declines, the API retries on a suitable other model
                thinking={"type": "adaptive"},
                output_config={"effort": "medium"},
                system=system,
                tools=TOOLS_STRICT,
                messages=messages,
            )
        except anthropic.AuthenticationError as e:
            raise AssistantError(503, "The ANTHROPIC_API_KEY is not valid.") from e
        except anthropic.APIConnectionError as e:
            raise AssistantError(503, "Could not reach the AI service.") from e
        except anthropic.RateLimitError as e:
            raise AssistantError(429, "The AI is busy. Try again in a minute.") from e
        except anthropic.APIStatusError as e:
            raise AssistantError(502, "The AI service returned an error.") from e

        if response.stop_reason == "refusal":
            return AssistantResult(reply=canned(user, "refusal"), proposals=[])
        if response.stop_reason == "max_tokens":
            # A cut-off answer may hold a half-written tool call: never run it.
            return AssistantResult(reply=_text_of(response) or canned(user, "too_long"), proposals=[])

        tool_calls = [b for b in response.content if getattr(b, "type", None) == "tool_use"]
        if response.stop_reason != "tool_use" or not tool_calls:
            return AssistantResult(reply=_text_of(response), proposals=box.proposals)

        messages.append({"role": "assistant", "content": response.content})
        results = []
        for call in tool_calls:
            content, is_error = run_tool(box, call.name, call.input)
            results.append({"type": "tool_result", "tool_use_id": call.id, "content": content, "is_error": is_error})
        messages.append({"role": "user", "content": results})

    return AssistantResult(reply=canned(user, "gave_up"), proposals=box.proposals)
