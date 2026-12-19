"""Input fingerprints that let a slow step be skipped when nothing changed."""
import hashlib
import json
import os
from pathlib import Path

from . import compare, paths

HEADER = tuple(m.encode("utf-8") for m in compare.MARKERS)


def _store():
    return paths.cache("update") / "fingerprints.json"


def _load():
    try:
        data = json.loads(_store().read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return data if isinstance(data, dict) else {}


def body(data):
    """The file without its generator header comments, which move with every build."""
    lines = data.split(b"\n")
    return b"\n".join(x for x in lines
                      if not (x.lstrip().startswith(b"--") and any(m in x for m in HEADER)))


def digest(files, extra=(), headerless=()):
    files = [Path(f) for f in files]
    headerless = {Path(f) for f in headerless}
    root = Path(os.path.commonpath([str(f.parent) for f in files])) if files else Path()
    h = hashlib.sha256()
    for rel, f in sorted((f.relative_to(root).as_posix(), f) for f in files):
        h.update(rel.encode("utf-8") + b"\0")
        try:
            data = f.read_bytes()
            if f in headerless:
                data = body(data)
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


def sheet(hashes):
    """The run stamp of one tag sheet: the same pictures in the same order give the same stamp."""
    return hashlib.sha256("\n".join(hashes).encode("utf-8")).hexdigest()[:10]
