"""The stored open questions, kept locally (gitignored) between runs."""
import json

from . import paths, report

FILE = paths.REPO / "scripts" / "data" / "open-questions.json"


def load():
    if not FILE.exists():
        return []
    return json.loads(FILE.read_text())


def save(items):
    for item in items:
        report.validate(item)
    items = sorted(items, key=lambda i: i["id"])
    paths.write_text(FILE, json.dumps(items, indent=2) + "\n")


def into(group):
    for item in load():
        if item["group"] == group.name:
            group.store(item)
