"""Helpers for "YYYY-MM" months."""

import re
from datetime import date

from fastapi import HTTPException

_MONTH = re.compile(r"^(\d{4})-(0[1-9]|1[0-2])$")


def parse_month(text: str | None) -> date:
    """'2026-12' -> date(2026, 12, 1). Empty -> this month."""
    if text is None:
        today = date.today()
        return date(today.year, today.month, 1)
    m = _MONTH.match(text)
    if not m:
        raise HTTPException(422, "month must look like 2026-12")
    return date(int(m[1]), int(m[2]), 1)


def next_month(first_day: date) -> date:
    if first_day.month == 12:
        return date(first_day.year + 1, 1, 1)
    return date(first_day.year, first_day.month + 1, 1)


def previous_month(first_day: date) -> date:
    if first_day.month == 1:
        return date(first_day.year - 1, 12, 1)
    return date(first_day.year, first_day.month - 1, 1)


def month_text(first_day: date) -> str:
    return f"{first_day.year:04d}-{first_day.month:02d}"


def money(value) -> "Decimal":
    """Turns a database sum (or None) into an exact amount with 2 decimals."""
    from decimal import Decimal

    return Decimal(str(value if value is not None else 0)).quantize(Decimal("0.01"))
