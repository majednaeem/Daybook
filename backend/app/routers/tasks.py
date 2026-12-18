"""Tasks: create, list, update and delete. Every query is limited to the signed-in user."""

import uuid

from fastapi import APIRouter, Depends, HTTPException, Response, status
from sqlalchemy import case, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.deps import get_current_user
from app.models import Task, User
from app.schemas import TaskCreate, TaskOut, TaskUpdate

router = APIRouter(prefix="/tasks", tags=["tasks"])

# high first, then medium, then low
_PRIORITY_ORDER = case({"high": 0, "medium": 1, "low": 2}, value=Task.priority)


def _get_own_task(task_id: uuid.UUID, user: User, db: Session) -> Task:
    """Finds a task that belongs to this user. Someone else's task looks the same as a missing one (404)."""
    task = db.scalar(select(Task).where(Task.id == task_id, Task.user_id == user.id))
    if task is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Task not found")
    return task


@router.get("", response_model=list[TaskOut])
def list_tasks(
    done: bool | None = None,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """`?done=false` for open tasks, `?done=true` for finished ones, nothing for all."""
    query = select(Task).where(Task.user_id == user.id)
    if done is not None:
        query = query.where(Task.is_done == done)
    query = query.order_by(
        Task.is_done,                    # open tasks first
        Task.due_date.is_(None),         # tasks with a due date before those without
        Task.due_date,                   # earliest due date first
        _PRIORITY_ORDER,                 # then by priority
        Task.created_at.desc(),          # newest first
    )
    return db.scalars(query).all()


@router.post("", response_model=TaskOut, status_code=status.HTTP_201_CREATED)
def create_task(body: TaskCreate, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    task = Task(
        user_id=user.id,
        title=body.title,
        priority=body.priority,
        due_date=body.due_date,
        due_time=body.due_time if body.due_date else None,  # a time means nothing without a day
    )
    db.add(task)
    db.commit()
    db.refresh(task)
    return task


@router.patch("/{task_id}", response_model=TaskOut)
def update_task(
    task_id: uuid.UUID,
    body: TaskUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    task = _get_own_task(task_id, user, db)
    changes = body.model_dump(exclude_unset=True)  # only the fields the app actually sent
    # due_date may be set to null (to remove it); these three may not.
    for field in ("title", "priority", "is_done"):
        if field in changes and changes[field] is None:
            raise HTTPException(422, f"{field} cannot be empty")
    for field, value in changes.items():
        setattr(task, field, value)
    if task.due_date is None:
        task.due_time = None
    db.commit()
    db.refresh(task)
    return task


@router.delete("/{task_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_task(task_id: uuid.UUID, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    task = _get_own_task(task_id, user, db)
    db.delete(task)
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
