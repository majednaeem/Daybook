"""Chat with the AI assistant. Needs ANTHROPIC_API_KEY in backend/.env."""

from fastapi import APIRouter, Depends, HTTPException, Response, status
from pydantic import BaseModel, Field
from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app.assistant import HISTORY_MESSAGES, LLM, run_chat
from app.config import get_settings
from app.database import get_db
from app.deps import get_current_user
from app.models import ChatMessage, User

router = APIRouter(prefix="/assistant", tags=["assistant"])


class ChatIn(BaseModel):
    message: str = Field(min_length=1, max_length=2000)


class ChatOut(BaseModel):
    reply: str
    proposals: list[dict]


class HistoryItem(BaseModel):
    role: str
    content: str


def get_llm() -> LLM:
    """The real Claude client. Tests replace this with a fake."""
    settings = get_settings()
    if not settings.anthropic_api_key:
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE,
            "AI assistant is not set up. Add ANTHROPIC_API_KEY to backend/.env and restart the server.",
        )
    import anthropic  # imported here so the rest of the app works without it

    return anthropic.Anthropic(api_key=settings.anthropic_api_key, timeout=120.0).beta.messages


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
    llm: LLM = Depends(get_llm),
):
    earlier = [{"role": m.role, "content": m.content} for m in _recent(user, db, HISTORY_MESSAGES)]
    # The API wants the conversation to start with the person's message.
    while earlier and earlier[0]["role"] != "user":
        earlier.pop(0)

    import anthropic

    try:
        result = run_chat(llm, get_settings().assistant_model, user, db, earlier, body.message.strip())
    except anthropic.AuthenticationError as e:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, "The ANTHROPIC_API_KEY is not valid.") from e
    except anthropic.APIConnectionError as e:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, "Could not reach the AI service.") from e
    except anthropic.RateLimitError as e:
        raise HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, "The AI is busy. Try again in a minute.") from e
    except anthropic.APIStatusError as e:
        raise HTTPException(status.HTTP_502_BAD_GATEWAY, "The AI service returned an error.") from e

    reply = result.reply or "…"
    db.add(ChatMessage(user_id=user.id, role="user", content=body.message.strip()))
    db.flush()
    db.add(ChatMessage(user_id=user.id, role="assistant", content=reply))
    db.commit()
    return ChatOut(reply=reply, proposals=result.proposals)
