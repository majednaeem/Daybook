"""Conversation loop for Groq (AI_PROVIDER=groq): free, and usually answers in 1-2 seconds.

Groq speaks the OpenAI chat format: we send the tools, it answers with tool_calls,
we run them (read-only, or a Save card) and send the results back as "tool" messages.
"""

import json
import logging
import time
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

logger = logging.getLogger("daybook.assistant")

# The app waits 120 seconds; stop well before that.
TIME_BUDGET_SECONDS = 60
MIN_CALL_SECONDS = 5

OPENAI_TOOLS = [
    {
        "type": "function",
        "function": {"name": t["name"], "description": t["description"], "parameters": t["input_schema"]},
    }
    for t in TOOLS
]


class GroqCompletions(Protocol):
    """groq.Groq().chat.completions (tests pass a fake with the same create())."""

    def create(self, **kwargs: Any) -> Any: ...


def _extra(model: str) -> dict:
    # The gpt-oss models think before answering; a short think is enough for bookkeeping.
    return {"reasoning_effort": "low"} if model.startswith("openai/gpt-oss") else {}


def run_chat_groq(
    completions: GroqCompletions,
    model: str,
    user: User,
    db: Session,
    history: list[dict],
    message: str,
    time_budget: float = TIME_BUDGET_SECONDS,
) -> AssistantResult:
    """Sends the chat to Groq and runs the tools it asks for until it gives a final answer."""
    import groq

    messages: list[dict] = [{"role": "system", "content": f"{SYSTEM_PROMPT}\n\n{context_line(user)}"}]
    messages += [{"role": m["role"], "content": m["content"]} for m in history]
    messages.append({"role": "user", "content": message})
    box = ToolBox(user, db)
    deadline = time.monotonic() + time_budget
    retried_bad_tool_call = False

    rounds = 0
    while rounds < MAX_TOOL_ROUNDS:
        remaining = deadline - time.monotonic()
        if remaining < MIN_CALL_SECONDS:
            return AssistantResult(reply=canned(user, "slow"), proposals=box.proposals)
        started = time.monotonic()
        try:
            response = completions.create(
                model=model,
                messages=messages,
                tools=OPENAI_TOOLS,
                tool_choice="auto",
                max_completion_tokens=2048,
                timeout=remaining,
                **_extra(model),
            )
        except groq.RateLimitError as e:
            raise AssistantError(429, "Free AI limit reached for now. Try again in a minute.") from e
        except groq.AuthenticationError as e:
            raise AssistantError(503, "The GROQ_API_KEY is not valid.") from e
        except groq.NotFoundError as e:
            raise AssistantError(503, f"The AI model '{model}' was not found. Check GROQ_MODEL.") from e
        except groq.BadRequestError as e:
            # The model sometimes writes a broken tool call. Asking once more usually fixes it.
            if "tool_use_failed" in str(e) and not retried_bad_tool_call:
                logger.warning("Groq wrote a broken tool call; asking again")
                retried_bad_tool_call = True
                continue
            logger.warning("Groq rejected the request: %s", str(e)[:300])
            raise AssistantError(502, "The AI service returned an error.") from e
        except groq.APITimeoutError:
            logger.warning("Groq did not answer within the time budget")
            return AssistantResult(reply=canned(user, "slow"), proposals=box.proposals)
        except groq.APIStatusError as e:
            logger.warning("Groq error %s: %s", e.status_code, str(e)[:300])
            raise AssistantError(502, "The AI service returned an error.") from e
        except groq.APIConnectionError as e:
            raise AssistantError(503, "Could not reach the AI service.") from e
        logger.info("Groq answered in %.1fs", time.monotonic() - started)
        rounds += 1

        choice = response.choices[0]
        reply = choice.message
        calls = reply.tool_calls or []
        if choice.finish_reason == "length":
            return AssistantResult(reply=canned(user, "too_long"), proposals=box.proposals)
        if not calls:
            return AssistantResult(reply=(reply.content or "").strip(), proposals=box.proposals)

        messages.append(
            {
                "role": "assistant",
                "content": reply.content or "",
                "tool_calls": [
                    {"id": c.id, "type": "function", "function": {"name": c.function.name, "arguments": c.function.arguments}}
                    for c in calls
                ],
            }
        )
        for call in calls:
            try:
                args = json.loads(call.function.arguments or "{}")
                content, _ = run_tool(box, call.function.name, args if isinstance(args, dict) else {})
            except json.JSONDecodeError:
                content = "Error: the arguments were not valid JSON. Try again."
            messages.append(
                {
                    "role": "tool",
                    "tool_call_id": call.id,
                    "name": call.function.name,
                    "content": content,
                }
            )

    return AssistantResult(reply=canned(user, "gave_up"), proposals=box.proposals)
