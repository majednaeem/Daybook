"""Built-in categories, shared by every user. Ids are fixed so they never change."""

import uuid

_NAMESPACE = uuid.UUID("6f1c2a4e-1b7d-4c3a-9e1f-2b8d7c6a5e40")

# (type, English, Bengali)
BUILT_IN_CATEGORIES: list[tuple[str, str, str]] = [
    ("expense", "Food", "খাবার"),
    ("expense", "Transport", "যাতায়াত"),
    ("expense", "Shopping", "কেনাকাটা"),
    ("expense", "Bills", "বিল"),
    ("expense", "Rent", "বাসা ভাড়া"),
    ("expense", "Health", "স্বাস্থ্য"),
    ("expense", "Education", "শিক্ষা"),
    ("expense", "Entertainment", "বিনোদন"),
    ("expense", "Family", "পরিবার"),
    ("expense", "Other", "অন্যান্য"),
    ("income", "Salary", "বেতন"),
    ("income", "Business", "ব্যবসা"),
    ("income", "Freelance", "ফ্রিল্যান্স"),
    ("income", "Gift", "উপহার"),
    ("income", "Other income", "অন্যান্য আয়"),
]


def built_in_category_rows() -> list[dict]:
    return [
        {
            "id": uuid.uuid5(_NAMESPACE, f"{kind}:{name_en}"),
            "user_id": None,
            "name_en": name_en,
            "name_bn": name_bn,
            "type": kind,
        }
        for kind, name_en, name_bn in BUILT_IN_CATEGORIES
    ]
