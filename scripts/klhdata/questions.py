"""The stored open questions, kept locally (gitignored) between runs."""
import json
import re

from . import paths, report

FILE = paths.REPO / "scripts" / "data" / "open-questions.json"
GROUPS = ("reputation", "quests", "maps", "icons", "client")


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


def read_docs():
    docs = paths.REPO / "docs"
    return {p.relative_to(paths.REPO).as_posix(): p.read_text(encoding="utf-8")
            for p in sorted(docs.rglob("*.md"))
            if "superpowers" not in p.relative_to(paths.REPO).parts}


def headings(text):
    return {m.group(1).strip() for m in re.finditer(r"^#+ +(.+)$", text, re.M)}


def problems(items, docs):
    out = []
    ids = [i.get("id") for i in items]
    for dup in sorted({n for n in ids if ids.count(n) > 1}, key=str):
        out.append("id %s is listed more than once" % dup)
    if ids != sorted(ids, key=str):
        out.append("open-questions.json is not sorted by id")
    for item in items:
        try:
            report.validate(item)
        except ValueError as err:
            out.append("%s: %s" % (item.get("id"), err))
            continue
        if item["group"] not in GROUPS:
            out.append("%s: unknown group %r" % (item["id"], item["group"]))
        path, _, heading = item["hint"].partition("#")
        if path not in docs:
            out.append("%s: hint names %s, which is not a doc" % (item["id"], path))
        elif heading not in headings(docs[path]):
            out.append("%s: %s has no heading %r" % (item["id"], path, heading))
    return out
