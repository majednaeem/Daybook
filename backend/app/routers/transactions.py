"""Expenses and income, plus the monthly summary. Every query is limited to the signed-in user."""

import uuid
from datetime import date
from decimal import Decimal

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.deps import get_current_user
from app.models import Category, Transaction, User
from app.months import money, month_text, next_month, parse_month, previous_month
from app.schemas import (
    CategoryTotal,
    MonthSummary,
    MonthTotals,
    TransactionCreate,
    TransactionOut,
    TransactionUpdate,
)

router = APIRouter(prefix="/transactions", tags=["transactions"])


def usable_category(category_id: uuid.UUID, kind: str, user: User, db: Session) -> Category:
    """The category must exist, be built-in or the user's own, and match expense/income."""
    category = db.scalar(
        select(Category).where(
            Category.id == category_id,
            or_(Category.user_id.is_(None), Category.user_id == user.id),
        )
    )
    if category is None:
        raise HTTPException(422, "Unknown category")
    if category.type != kind:
        raise HTTPException(422, f"This category is for {category.type}, not {kind}")
    return category


def to_out(t: Transaction) -> TransactionOut:
    return TransactionOut(
        id=t.id,
        type=t.type,
        amount=t.amount,
        date=t.date,
        note=t.note,
        category_id=t.category_id,
        category_en=t.category.name_en,
        category_bn=t.category.name_bn,
    )


def _get_own(transaction_id: uuid.UUID, user: User, db: Session) -> Transaction:
    t = db.scalar(select(Transaction).where(Transaction.id == transaction_id, Transaction.user_id == user.id))
    if t is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Transaction not found")
    return t


@router.get("", response_model=list[TransactionOut])
def list_transactions(
    month: str | None = Query(default=None, description="Like 2026-12. Empty = this month."),
    type: str | None = Query(default=None, pattern="^(expense|income)$"),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    start = parse_month(month)
    query = select(Transaction).where(
        Transaction.user_id == user.id,
        Transaction.date >= start,
        Transaction.date < next_month(start),
    )
    if type is not None:
        query = query.where(Transaction.type == type)
    query = query.order_by(Transaction.date.desc(), Transaction.created_at.desc())
    return [to_out(t) for t in db.scalars(query).all()]


def compute_summary(user: User, db: Session, start: date) -> MonthSummary:
    """Totals for one month. All sums are done by the database, never guessed."""
    in_month = (
        Transaction.user_id == user.id,
        Transaction.date >= start,
        Transaction.date < next_month(start),
    )

    totals = dict(
        db.execute(
            select(Transaction.type, func.sum(Transaction.amount)).where(*in_month).group_by(Transaction.type)
        ).all()
    )
    income = money(totals.get("income"))
    expense = money(totals.get("expense"))

    rows = db.execute(
        select(Category.id, Category.name_en, Category.name_bn, func.sum(Transaction.amount).label("total"))
        .join(Category, Category.id == Transaction.category_id)
        .where(*in_month, Transaction.type == "expense")
        .group_by(Category.id, Category.name_en, Category.name_bn)
        .order_by(func.sum(Transaction.amount).desc())
    ).all()

    return MonthSummary(
        month=month_text(start),
        income=income,
        expense=expense,
        balance=income - expense,
        expense_by_category=[
            CategoryTotal(category_id=r.id, category_en=r.name_en, category_bn=r.name_bn, total=money(r.total))
            for r in rows
        ],
    )


@router.get("/summary", response_model=MonthSummary)
def month_summary(
    month: str | None = None,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return compute_summary(user, db, parse_month(month))


def compute_trend(user: User, db: Session, months: int) -> list[MonthTotals]:
    """Income and expense for each of the last `months` months, oldest first, ending with this month."""
    last = parse_month(None)
    starts = [last]
    for _ in range(months - 1):
        starts.insert(0, previous_month(starts[0]))
    first, stop = starts[0], next_month(last)

    sums: dict[tuple[str, str], Decimal] = {}
    rows = db.execute(
        select(Transaction.date, Transaction.type, Transaction.amount).where(
            Transaction.user_id == user.id, Transaction.date >= first, Transaction.date < stop
        )
    ).all()
    # Grouping by month is done here (not in SQL) so it works the same on SQLite and Postgres.
    # Amounts are Decimal, so the sums stay exact.
    for row in rows:
        key = (row.date.strftime("%Y-%m"), row.type)
        sums[key] = sums.get(key, Decimal("0")) + row.amount

    return [
        MonthTotals(
            month=month_text(s),
            income=money(sums.get((month_text(s), "income"))),
            expense=money(sums.get((month_text(s), "expense"))),
        )
        for s in starts
    ]


@router.get("/trend", response_model=list[MonthTotals])
def trend(
    months: int = Query(default=6, ge=1, le=24),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return compute_trend(user, db, months)


@router.post("", response_model=TransactionOut, status_code=status.HTTP_201_CREATED)
def create_transaction(body: TransactionCreate, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    usable_category(body.category_id, body.type, user, db)
    t = Transaction(
        user_id=user.id,
        type=body.type,
        amount=body.amount,
        category_id=body.category_id,
        date=body.date or date.today(),
        note=(body.note or "").strip() or None,
    )
    db.add(t)
    db.commit()
    db.refresh(t)
    return to_out(t)


@router.patch("/{transaction_id}", response_model=TransactionOut)
def update_transaction(
    transaction_id: uuid.UUID,
    body: TransactionUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    t = _get_own(transaction_id, user, db)
    changes = body.model_dump(exclude_unset=True)
    for field in ("type", "amount", "category_id", "date"):
        if field in changes and changes[field] is None:
            raise HTTPException(422, f"{field} cannot be empty")
    if "note" in changes:
        changes["note"] = (changes["note"] or "").strip() or None

    # Check the category against the type the transaction will have after this change.
    new_type = changes.get("type", t.type)
    new_category = changes.get("category_id", t.category_id)
    if "type" in changes or "category_id" in changes:
        usable_category(new_category, new_type, user, db)

    for field, value in changes.items():
        setattr(t, field, value)
    db.commit()
    db.refresh(t)
    return to_out(t)


@router.delete("/{transaction_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_transaction(transaction_id: uuid.UUID, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    db.delete(_get_own(transaction_id, user, db))
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
