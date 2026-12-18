"""Chat with the AI assistant. Needs GEMINI_API_KEY (free) or ANTHROPIC_API_KEY in the server settings."""

import logging
import time
from functools import lru_cache, partial
from typing import Protocol

from fastapi import APIRouter, Depends, HTTPException, Response, status
from pydantic import BaseModel, Field
from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app.assistant import HISTORY_MESSAGES, AssistantError, AssistantResult
from app.assistant_claude import run_chat_claude
from app.assistant_gemini import run_chat_gemini
from app.config import get_settings
from app.database import get_db
from app.deps import get_current_user
from app.models import ChatMessage, User
from app.quick_commands import quick_reply, quick_transaction

logger = logging.getLogger("nbot.assistant")

router = APIRouter(prefix="/assistant", tags=["assistant"])


class ChatIn(BaseModel):
    message: str = Field(min_length=1, max_length=2000)


class ChatOut(BaseModel):
    reply: str
    proposals: list[dict]


class HistoryItem(BaseModel):
    role: str
    content: str


class Engine(Protocol):
    def __call__(self, user: User, db: Session, history: list[dict], message: str) -> AssistantResult: ...


def _not_set_up(key_name: str) -> Engine:
    """Simple money messages still work without a key; everything else explains what is missing."""

    def engine(user: User, db: Session, history: list[dict], message: str) -> AssistantResult:
        raise AssistantError(
            status.HTTP_503_SERVICE_UNAVAILABLE,
            f"AI assistant is not set up. Add {key_name} to the server settings and restart it.",
        )

    return engine


def get_engine() -> Engine:
    """Picks the AI provider from AI_PROVIDER. Tests replace this with a fake."""
    settings = get_settings()
    if settings.ai_provider == "anthropic":
        if not settings.anthropic_api_key:
            return _not_set_up("ANTHROPIC_API_KEY")
        import anthropic  # imported here so the rest of the app works without it

        client = anthropic.Anthropic(api_key=settings.anthropic_api_key, timeout=120.0)
        return partial(run_chat_claude, client.beta.messages, settings.assistant_model)

    if not settings.gemini_api_key:
        return _not_set_up("GEMINI_API_KEY")
    return partial(run_chat_gemini, _gemini_client(settings.gemini_api_key).models, settings.gemini_model)


@lru_cache(maxsize=1)
def _gemini_client(api_key: str):
    """One Gemini client for the whole server.

    It must stay referenced: when a genai.Client is garbage-collected it closes its
    connection, and the next request fails with "client has been closed".
    """
    from google import genai

    return genai.Client(api_key=api_key)


def _recent(user: User, db: Session, limit: int) -> list[ChatMessage]:
    rows = db.scalars(
        select(ChatMessage)
        .where(ChatMessage.user_id == user.id)
        .order_by(ChatMessage.created_at.desc(), ChatMessage.id.desc())
        .limit(limit)
    ).all()
    return list(reversed(rows))


@router.get("/history", response_model=list[HistoryItem])
def history(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return [HistoryItem(role=m.role, content=m.content) for m in _recent(user, db, 100)]


@router.delete("/history", status_code=status.HTTP_204_NO_CONTENT)
def clear_history(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    db.execute(delete(ChatMessage).where(ChatMessage.user_id == user.id))
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/chat", response_model=ChatOut)
def chat(
    body: ChatIn,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    engine: Engine = Depends(get_engine),
):
    earlier = [{"role": m.role, "content": m.content} for m in _recent(user, db, HISTORY_MESSAGES)]
    # The API wants the conversation to start with the person's message.
    while earlier and earlier[0]["role"] != "user":
        earlier.pop(0)

    started = time.monotonic()
    quick = quick_transaction(body.message, user, db)
    if quick is not None:
        # A simple "add 50 taka cng" needs no AI: answer at once.
        result = AssistantResult(reply=quick_reply(quick, user), proposals=[quick])
        source = "quick"
    else:
        try:
            result = engine(user, db, earlier, body.message.strip())
        except AssistantError as e:
            logger.warning("AI chat failed after %.1fs: %s %s", time.monotonic() - started, e.status, e.detail)
            raise HTTPException(e.status, e.detail) from e
        source = "ai"
    logger.info("Chat answered by %s in %.1fs", source, time.monotonic() - started)

    reply = result.reply or "…"
    db.add(ChatMessage(user_id=user.id, role="user", content=body.message.strip()))
    db.flush()
    db.add(ChatMessage(user_id=user.id, role="assistant", content=reply))
    db.commit()
    return ChatOut(reply=reply, proposals=result.proposals)
