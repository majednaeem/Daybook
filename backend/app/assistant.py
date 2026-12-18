"""The AI assistant: answers questions about the user's own tasks and money.

This file holds what every AI provider shares (tools, rules, the code that runs a tool).
The conversation loops live in assistant_claude.py (Anthropic) and assistant_gemini.py (Google).

How it stays safe:
- Claude can only READ the user's data, through the tools below. Every tool reads with the
  signed-in user's id, so it can never see another person's data.
- Claude can never WRITE anything. The two "propose_" tools only build a suggestion. The app
  shows it as a card and saves it only when the user taps "Save" (through the normal endpoints).
- Every number comes from the database through a tool. The system prompt forbids guessing.
"""

import json
import logging
from datetime import date
from decimal import Decimal
from typing import Any, Literal

from fastapi import HTTPException
from pydantic import BaseModel, Field, ValidationError
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.models import Category, Task, User
from app.months import parse_month
from app.routers.budgets import list_budgets
from app.routers.transactions import compute_summary, compute_trend, list_transactions, usable_category
from app.schemas import TaskCreate, TransactionCreate

logger = logging.getLogger("daybook.assistant")

MAX_TOOL_ROUNDS = 8  # stop a runaway loop
HISTORY_MESSAGES = 20  # earlier messages sent along, so Claude remembers the chat


# ---------- Tools (what Claude may call) ----------

_MONTH = {"type": ["string", "null"], "description": "Month like 2026-12. null means this month."}

TOOLS: list[dict] = [
    {
        "name": "get_month_summary",
        "description": "Total income, total expense, balance and expense per category for one month. "
        "Use this for any question about totals.",
        "input_schema": {
            "type": "object",
            "properties": {"month": _MONTH},
            "required": ["month"],
            "additionalProperties": False,
        },
    },
    {
        "name": "list_transactions",
        "description": "Every expense and income record in one month, newest first.",
        "input_schema": {
            "type": "object",
            "properties": {
                "month": _MONTH,
                "type": {"anyOf": [{"type": "string", "enum": ["expense", "income"]}, {"type": "null"}]},
            },
            "required": ["month", "type"],
            "additionalProperties": False,
        },
    },
    {
        "name": "get_spending_trend",
        "description": "Income and expense for each of the last N months (oldest first).",
        "input_schema": {
            "type": "object",
            "properties": {"months": {"type": "integer", "description": "1 to 12"}},
            "required": ["months"],
            "additionalProperties": False,
        },
    },
    {
        "name": "get_budgets",
        "description": "The user's budgets for one month, with the amount spent and remaining.",
        "input_schema": {
            "type": "object",
            "properties": {"month": _MONTH},
            "required": ["month"],
            "additionalProperties": False,
        },
    },
    {
        "name": "list_tasks",
        "description": "The user's tasks. status: open, done or all.",
        "input_schema": {
            "type": "object",
            "properties": {"status": {"type": "string", "enum": ["open", "done", "all"]}},
            "required": ["status"],
            "additionalProperties": False,
        },
    },
    {
        "name": "list_categories",
        "description": "Categories the user can pick, with their ids. Call this before propose_transaction.",
        "input_schema": {
            "type": "object",
            "properties": {"type": {"type": "string", "enum": ["expense", "income"]}},
            "required": ["type"],
            "additionalProperties": False,
        },
    },
    {
        "name": "propose_transaction",
        "description": "Suggest a new expense or income record. This does NOT save it: the app shows it to "
        "the user, who decides. Use it when the user asks you to add or record money.",
        "input_schema": {
            "type": "object",
            "properties": {
                "type": {"type": "string", "enum": ["expense", "income"]},
                "amount": {"type": "string", "description": "Exact amount the user said, like 250 or 99.50"},
                "category_id": {"type": "string", "description": "An id from list_categories"},
                "date": {"type": ["string", "null"], "description": "YYYY-MM-DD, null for today"},
                "note": {"type": ["string", "null"]},
            },
            "required": ["type", "amount", "category_id", "date", "note"],
            "additionalProperties": False,
        },
    },
    {
        "name": "propose_task",
        "description": "Suggest a new task. This does NOT save it: the app shows it to the user, who decides.",
        "input_schema": {
            "type": "object",
            "properties": {
                "title": {"type": "string"},
                "priority": {"type": "string", "enum": ["low", "medium", "high"]},
                "due_date": {"type": ["string", "null"], "description": "YYYY-MM-DD or null"},
                "due_time": {
                    "type": ["string", "null"],
                    "description": "HH:MM (24-hour) when the user gives a time, like 12:20 -> \"12:20\"; the phone reminds them then. Needs due_date. Else null.",
                },
            },
            "required": ["title", "priority", "due_date", "due_time"],
            "additionalProperties": False,
        },
    },
]

SYSTEM_PROMPT = """You are DayBook AI, a friendly assistant inside a personal task and money app.
You help one person with their own tasks, expenses, income and budgets. Amounts are in Bangladeshi taka (৳).

Rules you always follow:
- Every number you mention (amounts, totals, counts, dates of records) must come from a tool result in
  this conversation. Never guess, estimate or make up a figure. If the tools do not have it, say so.
- To answer questions about money or tasks, call the tools first, then answer.
- You cannot save, change or delete anything yourself. When the person asks to add an expense, income
  or task, call list_categories if you need a category id, then call propose_transaction or
  propose_task. Then tell them to check the card and tap Save. Never say it is already saved.
- If something is unclear (for example the amount), ask a short question instead of proposing.
- Keep answers short and practical. Plain text, no tables, no markdown headings.
- Reply in the person's language setting given below, unless they write in another language."""


# ---------- Tool inputs (checked before running, never trusted) ----------


class _MonthIn(BaseModel):
    month: str | None = None


class _TxListIn(_MonthIn):
    type: Literal["expense", "income"] | None = None


class _TrendIn(BaseModel):
    months: int = Field(ge=1, le=12)


class _TaskListIn(BaseModel):
    status: Literal["open", "done", "all"]


class _CategoryListIn(BaseModel):
    type: Literal["expense", "income"]


class ToolError(Exception):
    """A problem Claude can fix (bad input). Sent back to Claude as an error result."""


def _dump(value: Any) -> str:
    if isinstance(value, list):
        value = [v.model_dump(mode="json") if isinstance(v, BaseModel) else v for v in value]
    elif isinstance(value, BaseModel):
        value = value.model_dump(mode="json")
    return json.dumps(value, ensure_ascii=False, default=str)


def _month(text: str | None) -> str | None:
    try:
        parse_month(text)
    except HTTPException as e:
        raise ToolError(e.detail) from e
    return text


class ToolBox:
    """Runs one tool for one user. Collects the proposals Claude makes."""

    def __init__(self, user: User, db: Session):
        self.user = user
        self.db = db
        self.proposals: list[dict] = []

    def run(self, name: str, raw_input: Any) -> str:
        try:
            handler = getattr(self, f"_tool_{name}", None)
            if handler is None:
                raise ToolError(f"Unknown tool {name}")
            return handler(raw_input if isinstance(raw_input, dict) else {})
        except ValidationError as e:
            raise ToolError(f"Invalid input: {e.errors(include_url=False)}") from e
        except HTTPException as e:
            raise ToolError(str(e.detail)) from e

    def _tool_get_month_summary(self, raw: dict) -> str:
        args = _MonthIn.model_validate(raw)
        return _dump(compute_summary(self.user, self.db, parse_month(_month(args.month))))

    def _tool_list_transactions(self, raw: dict) -> str:
        args = _TxListIn.model_validate(raw)
        rows = list_transactions(month=_month(args.month), type=args.type, user=self.user, db=self.db)
        return _dump(rows)

    def _tool_get_spending_trend(self, raw: dict) -> str:
        args = _TrendIn.model_validate(raw)
        return _dump(compute_trend(self.user, self.db, args.months))

    def _tool_get_budgets(self, raw: dict) -> str:
        args = _MonthIn.model_validate(raw)
        return _dump(list_budgets(month=_month(args.month), user=self.user, db=self.db))

    def _tool_list_tasks(self, raw: dict) -> str:
        args = _TaskListIn.model_validate(raw)
        query = select(Task).where(Task.user_id == self.user.id)
        if args.status != "all":
            query = query.where(Task.is_done == (args.status == "done"))
        tasks = self.db.scalars(query.order_by(Task.is_done, Task.due_date)).all()
        return _dump(
            [
                {"title": t.title, "priority": t.priority, "due_date": t.due_date, "is_done": t.is_done}
                for t in tasks
            ]
        )

    def _tool_list_categories(self, raw: dict) -> str:
        args = _CategoryListIn.model_validate(raw)
        rows = self.db.scalars(
            select(Category).where(
                Category.type == args.type,
                or_(Category.user_id.is_(None), Category.user_id == self.user.id),
            )
        ).all()
        return _dump([{"id": str(c.id), "name_en": c.name_en, "name_bn": c.name_bn} for c in rows])

    def _tool_propose_transaction(self, raw: dict) -> str:
        body = TransactionCreate.model_validate(raw)  # same checks as the real endpoint
        category = usable_category(body.category_id, body.type, self.user, self.db)
        self.proposals.append(
            {
                "kind": "transaction",
                "type": body.type,
                "amount": str(body.amount.quantize(Decimal("0.01"))),
                "category_id": str(body.category_id),
                "category_en": category.name_en,
                "category_bn": category.name_bn,
                "date": (body.date or date.today()).isoformat(),
                "note": (body.note or "").strip() or None,
            }
        )
        return "Shown to the user as a card. It is NOT saved until they tap Save."

    def _tool_propose_task(self, raw: dict) -> str:
        body = TaskCreate.model_validate(raw)
        self.proposals.append(
            {
                "kind": "task",
                "title": body.title,
                "priority": body.priority,
                "due_date": body.due_date.isoformat() if body.due_date else None,
                "due_time": body.due_time.strftime("%H:%M") if body.due_time and body.due_date else None,
            }
        )
        return "Shown to the user as a card. It is NOT saved until they tap Save."


# ---------- Shared by both providers ----------


class AssistantResult(BaseModel):
    reply: str
    proposals: list[dict]


class AssistantError(Exception):
    """The AI service failed (bad key, rate limit, outage). The router turns it into an HTTP error."""

    def __init__(self, status: int, detail: str):
        super().__init__(detail)
        self.status = status
        self.detail = detail


def context_line(user: User) -> str:
    language = "Bengali (বাংলা)" if user.language == "bn" else "English"
    return f"Today is {date.today().isoformat()}. The person's name is {user.name}. Language setting: {language}."


def canned(user: User, kind: str) -> str:
    """Fixed messages for when the AI gives no usable answer."""
    bn = user.language == "bn"
    return {
        "refusal": "দুঃখিত, এই প্রশ্নে আমি সাহায্য করতে পারছি না।" if bn else "Sorry, I can't help with that request.",
        "too_long": "উত্তরটা অনেক লম্বা হয়ে গেছে। আবার ছোট করে জিজ্ঞেস করুন।" if bn
        else "The answer got too long. Please ask again more briefly.",
        "slow": "AI উত্তর দিতে অনেক সময় নিচ্ছে, তাই থামিয়ে দিয়েছি। আবার চেষ্টা করুন, বা একবারে একটা কাজ বলুন।" if bn
        else "The AI was taking too long, so I stopped. Please try again, or ask for one thing at a time.",
        "gave_up": "আমি উত্তরটা শেষ করতে পারিনি। আবার চেষ্টা করুন।" if bn else "I couldn't finish that answer. Please try again.",
    }[kind]


def run_tool(box: ToolBox, name: str, raw_input: Any) -> tuple[str, bool]:
    """Runs one tool. Returns (result text, is_error). Bad input goes back to the AI as an error."""
    try:
        content, is_error = box.run(name, raw_input), False
    except ToolError as e:
        content, is_error = f"Error: {e}", True
    logger.info("tool %s error=%s", name, is_error)
    return content, is_error
