"""Items settled as no change, so a run does not raise them again (scripts/data/settled.json)."""
import json
import re
from datetime import date

from . import paths

FILE = paths.REPO / "scripts" / "data" / "settled.json"
KINDS = {"liveness": "quest", "handin": "quest", "faction": "faction", "books": "books item",
         "maps": "spawn"}
KEYS = ("id", "verdict", "source", "date")
SPAWN = re.compile(r"^[a-z]+:\d+$")
BOOKS = re.compile(r"^books-[a-z0-9-]+$")
DAY = re.compile(r"^\d{4}-\d{2}-\d{2}$")


def parse_id(kind, text):
    if kind not in KINDS:
        raise ValueError("unknown kind %r; one of %s" % (kind, ", ".join(sorted(KINDS))))
    text = str(text).strip()
    if kind == "maps":
        text = text.lower()
        if not SPAWN.match(text):
            raise ValueError("a maps id is <kind>:<id> as the audit names it, e.g. npc:1234")
        return text
    if kind == "books":
        if not BOOKS.match(text):
            raise ValueError("a books id is the report item's id, books-<slug>-<hash>")
        return text
    if not text.isdigit():
        raise ValueError("a %s id is a number" % KINDS[kind])
    return int(text)


def is_day(text):
    if not isinstance(text, str) or not DAY.match(text):
        return False
    try:
        date.fromisoformat(text)
    except ValueError:
        return False
    return True


def validate(data):
    if not isinstance(data, dict):
        raise ValueError("settled.json must be an object keyed by kind")
    for kind, entries in data.items():
        if kind not in KINDS or not isinstance(entries, list):
            raise ValueError("settled.json: unknown kind or not a list: %r" % (kind,))
        seen = set()
        for e in entries:
            if not isinstance(e, dict) or set(e) != set(KEYS):
                raise ValueError("settled.json %s: entries need exactly %s" % (kind, ", ".join(KEYS)))
            if parse_id(kind, e["id"]) != e["id"]:
                raise ValueError("settled.json %s: bad id %r" % (kind, e["id"]))
            if e["id"] in seen:
                raise ValueError("settled.json %s: id %r is listed more than once" % (kind, e["id"]))
            seen.add(e["id"])
            if not all(isinstance(e[k], str) and e[k].strip() for k in ("verdict", "source")):
                raise ValueError("settled.json %s %s: verdict and source must be text" % (kind, e["id"]))
            if not is_day(e["date"]):
                raise ValueError("settled.json %s %s: date must be YYYY-MM-DD" % (kind, e["id"]))


def load():
    if not FILE.exists():
        return {}
    data = json.loads(FILE.read_text(encoding="utf-8"))
    validate(data)
    return data


def ids(kind):
    return {e["id"] for e in load().get(kind, [])}


def add(kind, raw_ids, verdict, source, day=None):
    keys = list(dict.fromkeys(parse_id(kind, i) for i in raw_ids))
    if not keys:
        raise ValueError("name at least one id")
    if day is not None and not is_day(day):
        raise ValueError("--date must be a real day as YYYY-MM-DD, not %r" % day)
    entry = {"verdict": verdict.strip(), "source": source.strip(),
             "date": day or date.today().isoformat()}
    data = load()
    kept = [e for e in data.get(kind, []) if e["id"] not in keys]
    rows = sorted(kept + [dict(entry, id=k) for k in keys], key=lambda e: e["id"])
    data[kind] = [{k: e[k] for k in KEYS} for e in rows]
    validate(data)
    paths.write_text(FILE, json.dumps(dict(sorted(data.items())), indent=2) + "\n")
    return keys


def readable(group):
    """False, with a failed check, when settled.json cannot be read."""
    try:
        load()
    except (OSError, ValueError) as e:
        group.check("settled list", False, str(e))
        return False
    return True
