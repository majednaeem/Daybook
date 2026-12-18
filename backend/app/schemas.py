"""Request and response shapes, with input validation."""

import uuid
from datetime import date, datetime, time
from datetime import date as date_type
from decimal import Decimal
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator


class RegisterRequest(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    email: EmailStr
    password: str = Field(min_length=8, max_length=64)
    language: Literal["en", "bn"] = "en"

    @field_validator("name")
    @classmethod
    def strip_name(cls, v: str) -> str:
        v = v.strip()
        if not v:
            raise ValueError("Name cannot be empty")
        return v

    @field_validator("password")
    @classmethod
    def password_fits_bcrypt(cls, v: str) -> str:
        # bcrypt only accepts up to 72 bytes; Bengali letters take 3 bytes each.
        if len(v.encode("utf-8")) > 72:
            raise ValueError("Password is too long")
        return v


class OwnerRequest(BaseModel):
    key: str = Field(min_length=1, max_length=200)
    name: str | None = Field(default=None, max_length=100)  # used only the very first time
    language: Literal["en", "bn"] = "bn"


class ProfileUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=100)
    language: Literal["en", "bn"] | None = None

    @field_validator("name")
    @classmethod
    def strip_name(cls, v: str | None) -> str | None:
        if v is None:
            return v
        v = v.strip()
        if not v:
            raise ValueError("Name cannot be empty")
        return v


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=128)


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str
    email: str
    language: str
    created_at: datetime


class AuthResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut


class CategoryOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name_en: str
    name_bn: str
    type: str
    is_built_in: bool


# ---------- Tasks ----------

Priority = Literal["low", "medium", "high"]


class TaskCreate(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    priority: Priority = "medium"
    due_date: date | None = None
    due_time: time | None = None  # reminder time on the phone, like 12:20

    @field_validator("title")
    @classmethod
    def strip_title(cls, v: str) -> str:
        v = v.strip()
        if not v:
            raise ValueError("Title cannot be empty")
        return v


class TaskUpdate(BaseModel):
    """Every field is optional: send only what changed (that's what PATCH means)."""

    title: str | None = Field(default=None, min_length=1, max_length=200)
    priority: Priority | None = None
    due_date: date | None = None
    due_time: time | None = None
    is_done: bool | None = None

    @field_validator("title")
    @classmethod
    def strip_title(cls, v: str | None) -> str | None:
        if v is None:
            return v
        v = v.strip()
        if not v:
            raise ValueError("Title cannot be empty")
        return v


class TaskOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    title: str
    priority: str
    due_date: date | None
    due_time: time | None
    is_done: bool
    created_at: datetime


# ---------- Money ----------

TransactionType = Literal["expense", "income"]

# Amounts: more than 0, at most 9,999,999,999.99, at most 2 digits after the point.
Amount = Annotated[Decimal, Field(gt=0, max_digits=12, decimal_places=2)]


class TransactionCreate(BaseModel):
    type: TransactionType
    amount: Amount
    category_id: uuid.UUID
    date: date_type | None = None  # empty = today
    note: str | None = Field(default=None, max_length=500)


class TransactionUpdate(BaseModel):
    """Send only what changed."""

    type: TransactionType | None = None
    amount: Amount | None = None
    category_id: uuid.UUID | None = None
    date: date_type | None = None
    note: str | None = Field(default=None, max_length=500)


class TransactionOut(BaseModel):
    id: uuid.UUID
    type: str
    amount: Decimal
    date: date_type
    note: str | None
    category_id: uuid.UUID
    category_en: str
    category_bn: str


class CategoryTotal(BaseModel):
    category_id: uuid.UUID
    category_en: str
    category_bn: str
    total: Decimal


class MonthSummary(BaseModel):
    month: str  # "2026-12"
    income: Decimal
    expense: Decimal
    balance: Decimal  # income - expense
    expense_by_category: list[CategoryTotal]


class MonthTotals(BaseModel):
    month: str  # "2026-12"
    income: Decimal
    expense: Decimal


class BudgetSet(BaseModel):
    category_id: uuid.UUID
    month: str = Field(pattern=r"^\d{4}-(0[1-9]|1[0-2])$")  # "2026-12"
    amount: Amount


class BudgetOut(BaseModel):
    id: uuid.UUID
    month: str
    category_id: uuid.UUID
    category_en: str
    category_bn: str
    amount: Decimal  # the limit
    spent: Decimal  # expenses in that category this month
    remaining: Decimal  # amount - spent (negative = over budget)
