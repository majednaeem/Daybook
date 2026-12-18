"""Monthly budgets: one spending limit per expense category per month."""

import uuid
from decimal import Decimal

from fastapi import APIRouter, Depends, HTTPException, Response, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.deps import get_current_user
from app.models import Budget, Category, Transaction, User
from app.months import money, month_text, next_month, parse_month
from app.routers.transactions import usable_category
from app.schemas import BudgetOut, BudgetSet

router = APIRouter(prefix="/budgets", tags=["budgets"])


def _spent(user: User, category_id: uuid.UUID, start, db: Session) -> Decimal:
    total = db.scalar(
        select(func.sum(Transaction.amount)).where(
            Transaction.user_id == user.id,
            Transaction.type == "expense",
            Transaction.category_id == category_id,
            Transaction.date >= start,
            Transaction.date < next_month(start),
        )
    )
    return money(total)


def _out(b: Budget, category: Category, spent: Decimal) -> BudgetOut:
    return BudgetOut(
        id=b.id,
        month=month_text(b.month),
        category_id=b.category_id,
        category_en=category.name_en,
        category_bn=category.name_bn,
        amount=b.amount,
        spent=spent,
        remaining=b.amount - spent,
    )


@router.get("", response_model=list[BudgetOut])
def list_budgets(month: str | None = None, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    start = parse_month(month)
    rows = db.execute(
        select(Budget, Category)
        .join(Category, Category.id == Budget.category_id)
        .where(Budget.user_id == user.id, Budget.month == start)
        .order_by(Category.name_en)
    ).all()
    return [_out(b, c, _spent(user, b.category_id, start, db)) for b, c in rows]


@router.put("", response_model=BudgetOut)
def set_budget(body: BudgetSet, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    """Creates the budget, or changes the amount if this category already has one that month."""
    category = usable_category(body.category_id, "expense", user, db)
    start = parse_month(body.month)
    budget = db.scalar(
        select(Budget).where(Budget.user_id == user.id, Budget.category_id == body.category_id, Budget.month == start)
    )
    if budget is None:
        budget = Budget(user_id=user.id, category_id=body.category_id, month=start, amount=body.amount)
        db.add(budget)
    else:
        budget.amount = body.amount
    db.commit()
    db.refresh(budget)
    return _out(budget, category, _spent(user, body.category_id, start, db))


@router.delete("/{budget_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_budget(budget_id: uuid.UUID, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    budget = db.scalar(select(Budget).where(Budget.id == budget_id, Budget.user_id == user.id))
    if budget is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Budget not found")
    db.delete(budget)
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
