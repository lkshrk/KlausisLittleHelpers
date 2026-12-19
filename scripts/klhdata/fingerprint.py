"""Input fingerprints that let a slow step be skipped when nothing changed."""
import hashlib
import json
import os
from pathlib import Path

from . import paths


def _store():
    return paths.cache("update") / "fingerprints.json"


def _load():
    try:
        data = json.loads(_store().read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return data if isinstance(data, dict) else {}


def digest(files, extra=()):
    files = [Path(f) for f in files]
    root = Path(os.path.commonpath([str(f.parent) for f in files])) if files else Path()
    h = hashlib.sha256()
    for rel, f in sorted((f.relative_to(root).as_posix(), f) for f in files):
        h.update(rel.encode("utf-8") + b"\0")
        try:
            data = f.read_bytes()
        except OSError:
            data = b"missing"
        h.update(data + b"\0")
    for e in extra:
        h.update(str(e).encode("utf-8") + b"\0")
    return h.hexdigest()


def due(step, value):
    return _load().get(step) != value


def mark(step, value):
    data = _load()
    data[step] = value
    paths.write_text(_store(), json.dumps(data, indent=2, sort_keys=True) + "\n")
