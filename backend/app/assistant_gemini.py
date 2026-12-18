"""Conversation loop for Google Gemini. Used when AI_PROVIDER=gemini (the default, it has a free tier)."""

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

# Reasons Gemini stops without a usable answer because of its safety rules.
_BLOCKED = {"SAFETY", "PROHIBITED_CONTENT", "BLOCKLIST", "SPII", "RECITATION"}

# The app waits 120 seconds for an answer. Stop well before that, so the user gets a
# real reply (and any Save cards already prepared) instead of "can't reach the server".
TIME_BUDGET_SECONDS = 90
MIN_CALL_SECONDS = 10


class GeminiModels(Protocol):
    """The google-genai client's .models (tests pass a fake with the same generate_content())."""

    def generate_content(self, *, model: str, contents: Any, config: Any) -> Any: ...


def _config(user: User):
    from google.genai import types

    return types.GenerateContentConfig(
        system_instruction=f"{SYSTEM_PROMPT}\n\n{context_line(user)}",
        tools=[
            types.Tool(
                function_declarations=[
                    types.FunctionDeclaration(
                        name=t["name"], description=t["description"], parameters_json_schema=t["input_schema"]
                    )
                    for t in TOOLS
                ]
            )
        ],
        # We run the tools ourselves, so we can check every input and never let the AI save anything.
        automatic_function_calling=types.AutomaticFunctionCallingConfig(disable=True),
        # Short thinking: these are small bookkeeping questions, and long thinking made answers slow.
        thinking_config=types.ThinkingConfig(thinking_level=types.ThinkingLevel.LOW),
    )


def _is_timeout(error: Exception) -> bool:
    """The SDK's HTTP library (httpx, or its fork httpx2) raises its own TimeoutException."""
    return isinstance(error, TimeoutError) or any(c.__name__ == "TimeoutException" for c in type(error).__mro__)


def _finish_reason(candidate: Any) -> str:
    reason = getattr(candidate, "finish_reason", None)
    return getattr(reason, "name", str(reason or ""))


def run_chat_gemini(
    models: GeminiModels,
    model: str,
    user: User,
    db: Session,
    history: list[dict],
    message: str,
    time_budget: float = TIME_BUDGET_SECONDS,
) -> AssistantResult:
    """Sends the chat to Gemini and runs the tools it asks for until it gives a final answer."""
    from google.genai import errors, types

    contents: list[Any] = [
        types.Content(role="model" if m["role"] == "assistant" else "user", parts=[types.Part(text=m["content"])])
        for m in history
    ]
    contents.append(types.Content(role="user", parts=[types.Part(text=message)]))
    config = _config(user)
    box = ToolBox(user, db)
    deadline = time.monotonic() + time_budget

    for _ in range(MAX_TOOL_ROUNDS):
        remaining = deadline - time.monotonic()
        if remaining < MIN_CALL_SECONDS:
            return AssistantResult(reply=canned(user, "slow"), proposals=box.proposals)
        config.http_options = types.HttpOptions(timeout=int(remaining * 1000))  # milliseconds
        try:
            call_started = time.monotonic()
            try:
                response = models.generate_content(model=model, contents=contents, config=config)
            except errors.ClientError as e:
                # Some models don't take a thinking setting: try once more without it.
                if e.code == 400 and "think" in str(e).lower() and config.thinking_config is not None:
                    logger.warning("Model %s rejected the thinking setting; retrying without it", model)
                    config.thinking_config = None
                    response = models.generate_content(model=model, contents=contents, config=config)
                else:
                    raise
            logger.info("Gemini answered in %.1fs", time.monotonic() - call_started)
        except errors.ClientError as e:
            logger.warning("Gemini error %s: %s", e.code, str(e)[:300])
            if e.code == 429:
                raise AssistantError(429, "Free AI limit reached for now. Try again in a minute (or tomorrow).") from e
            if e.code in (400, 401, 403) and "key" in str(e).lower():
                raise AssistantError(503, "The GEMINI_API_KEY is not valid.") from e
            if e.code == 404:
                raise AssistantError(503, f"The AI model '{model}' was not found. Check GEMINI_MODEL.") from e
            raise AssistantError(502, "The AI service returned an error.") from e
        except errors.APIError as e:
            logger.warning("Gemini server error %s: %s", e.code, str(e)[:300])
            raise AssistantError(502, "The AI service returned an error.") from e
        except Exception as e:  # network problems and anything unexpected from the SDK
            if _is_timeout(e):
                logger.warning("Gemini did not answer within the time budget")
                return AssistantResult(reply=canned(user, "slow"), proposals=box.proposals)
            logger.exception("Gemini request failed")
            raise AssistantError(503, "Could not reach the AI service.") from e

        if not response.candidates:  # the question itself was blocked
            return AssistantResult(reply=canned(user, "refusal"), proposals=[])
        candidate = response.candidates[0]
        reason = _finish_reason(candidate)
        if reason in _BLOCKED:
            return AssistantResult(reply=canned(user, "refusal"), proposals=[])
        if reason == "MAX_TOKENS":
            # A cut-off answer may hold a half-written tool call: never run it.
            return AssistantResult(reply=(response.text or "").strip() or canned(user, "too_long"), proposals=[])

        calls = response.function_calls or []
        if not calls:
            return AssistantResult(reply=(response.text or "").strip(), proposals=box.proposals)

        # Send Gemini's own turn back unchanged (it carries hidden "thought signatures" Gemini needs).
        contents.append(candidate.content)
        parts = []
        for call in calls:
            content, is_error = run_tool(box, call.name, dict(call.args or {}))
            parts.append(
                types.Part.from_function_response(
                    name=call.name, response={"error": content} if is_error else {"result": content}, id=call.id
                )
            )
        contents.append(types.Content(role="tool", parts=parts))

    return AssistantResult(reply=canned(user, "gave_up"), proposals=box.proposals)
