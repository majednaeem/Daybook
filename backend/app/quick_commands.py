"""Understands simple money messages instantly, without asking the AI.

"add 50 taka cng bara", "৫০ টাকা রিকশা", "lunch 120tk", "salary 20000 pelam"
become a Save card right away (well under a second, and it works even when the
free AI is slow, busy or out of quota). Anything less clear, with a question,
a task, or two things at once, still goes to the AI.

Like the AI, this never saves anything: it only prepares a card the user must tap Save on.
"""

import re
from datetime import date, timedelta
from decimal import Decimal, InvalidOperation

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Category, User

_BN_DIGITS = str.maketrans("০১২৩৪৫৬৭৮৯", "0123456789")

# A number, optionally with thousands commas and up to 2 decimals: 50, 1,250, 99.5
_AMOUNT = re.compile(r"(?<![\w.])(\d{1,3}(?:,\d{3})+|\d+)(?:\.(\d{1,2}))?(?![\d.])")
_MONEY_WORD = re.compile(r"(?:taka|tk|৳|টাকা|taka?r|bdt)", re.I)

# Words that mean the message is a question, a task, or more than one thing: let the AI handle it.
_NOT_SIMPLE = re.compile(
    r"\?|\b(?:how|what|when|which|why|koto|kto|kot|kemon|ki\b|kno|keno|kobe|koy|show|list|total|summary|"
    r"budget|task|remind|reminder|mone kor|todo|and|ar\b|abar|tarpor|then|delete|remove|change|edit|"
    r"kalke|agamikal|tomorrow)\b"
    r"|কত|কী|কবে|কেন|কোন|দেখাও|মনে করি|কাজ|এবং|আগামীকাল|কালকে|বাজেট",
    re.I,
)

_INCOME = re.compile(r"\b(?:income|salary|beton|pelam|peyechi|paisi|paichi|got|received|earned)\b|আয়|বেতন|পেলাম|পেয়েছি", re.I)
_YESTERDAY = re.compile(r"\b(?:yesterday|gotokal|gotkal|goto kal)\b|গতকাল", re.I)

# Keyword -> built-in category (English name). Checked in this order.
_EXPENSE_WORDS: list[tuple[str, str]] = [
    (r"basa ?(?:vara|bhara|bara)|house ?rent|\brent\b|বাসা ভাড়া", "Rent"),
    (r"\bcng\b|rickshaw|riksha|rikshaw|\bbus\b|uber|pathao|\bcar\b|taxi|train|launch|\bvara\b|\bbhara\b|\bbara\b|"
     r"fare|transport|petrol|fuel|রিকশা|বাস|সিএনজি|ভাড়া|যাতায়াত", "Transport"),
    (r"bill|current|biddut|electric|gas|wifi|internet|recharge|flexi|mobile|বিল|বিদ্যুৎ|রিচার্জ", "Bills"),
    (r"khabar|khawa|food|lunch|dinner|breakfast|nasta|nashta|\bcha\b|tea|coffee|bazar|bajar|rice|chal|"
     r"restaurant|biriyani|snacks?|খাবার|নাস্তা|চা|বাজার|ভাত", "Food"),
    (r"medicine|oshudh|oushudh|doctor|hospital|clinic|ওষুধ|ডাক্তার", "Health"),
    (r"\bboi\b|book|\bfee\b|fees|tuition|course|class|pen|khata|বই|ফি|কোর্স", "Education"),
    (r"shopping|kapor|jama|shirt|shoe|juta|panjabi|dress|কাপড়|জামা|জুতা|কেনাকাটা", "Shopping"),
    (r"movie|cinema|game|netflix|বিনোদন", "Entertainment"),
    (r"family|ammu|abbu|ma\b|baba|poribar|পরিবার|মা\b|বাবা", "Family"),
]
_INCOME_WORDS: list[tuple[str, str]] = [
    (r"salary|beton|বেতন", "Salary"),
    (r"freelanc|upwork|fiverr|client|ফ্রিল্যান্স", "Freelance"),
    (r"business|bebsa|byabsa|sell|ব্যবসা", "Business"),
    (r"gift|upohar|উপহার", "Gift"),
]

# Filler words removed when the rest of the message becomes the note.
_FILLER = re.compile(
    r"\b(?:add|ad|koro|kor|lekho|likho|rakho|entry|expense|khoroch|khorch|today|aj|aaj|ajke|ami|amar|"
    r"diye|dia|die|e|a|the|for|of|on|spent|spend|income|pelam|peyechi|yesterday|gotokal|gotkal)\b"
    r"|যোগ|করো|কর|লেখো|খরচ|আজ|আমি|আমার|দিয়ে|গতকাল",
    re.I,
)


def _amount(text: str) -> Decimal | None:
    """The single amount in the message, or None if there is none or more than one."""
    found = _AMOUNT.findall(text)
    if len(found) != 1:
        return None
    whole, cents = found[0]
    try:
        value = Decimal(whole.replace(",", "") + (f".{cents}" if cents else ""))
    except InvalidOperation:
        return None
    if value <= 0 or value >= Decimal("10000000000"):
        return None
    return value


def _pick(words: list[tuple[str, str]], text: str, fallback: str) -> str:
    for pattern, name in words:
        if re.search(pattern, text, re.I):
            return name
    return fallback


def _note(text: str) -> str | None:
    note = _AMOUNT.sub(" ", text)
    note = _MONEY_WORD.sub(" ", note)
    note = _FILLER.sub(" ", note)
    note = re.sub(r"[^\w\s\u0980-\u09FF-]", " ", note)
    note = " ".join(note.split())
    return note[:100] or None


def quick_transaction(message: str, user: User, db: Session, today: date | None = None) -> dict | None:
    """A transaction proposal for a simple money message, or None to let the AI handle it."""
    text = message.translate(_BN_DIGITS).strip()
    if not text or len(text) > 120 or _NOT_SIMPLE.search(text):
        return None
    amount = _amount(text)
    if amount is None:
        return None
    is_income = bool(_INCOME.search(text))
    # A number alone ("50") is too vague; it needs "taka", a keyword, or "add".
    category_name = (
        _pick(_INCOME_WORDS, text, "Other income") if is_income else _pick(_EXPENSE_WORDS, text, "Other")
    )
    has_hint = _MONEY_WORD.search(text) or re.search(r"\badd\b|যোগ", text, re.I) or category_name not in (
        "Other",
        "Other income",
    )
    if not has_hint:
        return None

    kind = "income" if is_income else "expense"
    category = db.scalar(
        select(Category).where(Category.user_id.is_(None), Category.name_en == category_name, Category.type == kind)
    )
    if category is None:
        return None
    day = (today or date.today()) - (timedelta(days=1) if _YESTERDAY.search(text) else timedelta())
    return {
        "kind": "transaction",
        "type": kind,
        "amount": str(amount.quantize(Decimal("0.01"))),
        "category_id": str(category.id),
        "category_en": category.name_en,
        "category_bn": category.name_bn,
        "date": day.isoformat(),
        "note": _note(message.translate(_BN_DIGITS)),
    }


def quick_reply(proposal: dict, user: User) -> str:
    amount = proposal["amount"].removesuffix(".00")
    if user.language == "bn":
        kind = "আয়" if proposal["type"] == "income" else "খরচ"
        return f"৳{amount} {proposal['category_bn']} ({kind}) হিসেবে তৈরি করেছি। ঠিক থাকলে সেভ চাপুন।"
    kind = "income" if proposal["type"] == "income" else "expense"
    return f"I made a ৳{amount} {proposal['category_en']} {kind}. Tap Save if it looks right."
