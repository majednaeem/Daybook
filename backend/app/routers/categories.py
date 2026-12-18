"""Categories: the built-in list plus any the user created."""

from fastapi import APIRouter, Depends
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.deps import get_current_user
from app.models import Category, User
from app.schemas import CategoryOut

router = APIRouter(prefix="/categories", tags=["categories"])


@router.get("", response_model=list[CategoryOut])
def list_categories(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    rows = db.scalars(
        select(Category)
        .where(or_(Category.user_id.is_(None), Category.user_id == user.id))
        .order_by(Category.type, Category.name_en)
    ).all()
    return [
        CategoryOut(
            id=c.id, name_en=c.name_en, name_bn=c.name_bn, type=c.type, is_built_in=c.user_id is None
        )
        for c in rows
    ]
