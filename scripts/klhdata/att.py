"""AllTheThings lookups; the clone is untrusted text, never imported or run."""
import bisect
import re
import shutil
import subprocess
from pathlib import Path

from . import paths

URL = "https://github.com/ATTWoWAddon/AllTheThings"
SPARSE = [".contrib/.db/forever"]
MISSING = Path(".contrib/.db/forever/00 - Missing DB/MissingQuests.txt")
GIT = ["git", "-c", "core.hooksPath=/dev/null"]
NETWORK_SECONDS = 600


last_error = None


class AttStale(RuntimeError):
    """No AllTheThings clone exists and it could not be fetched."""


def folder():
    return paths.cache("att")


def _git(root, *args, timeout=NETWORK_SECONDS):
    return subprocess.run(
        GIT + ["-C", str(root)] + list(args),
        capture_output=True, text=True, timeout=timeout, check=True, env=paths.git_env(),
    ).stdout.strip()


def commit(root=None):
    root = Path(root) if root else folder()
    if not (root / ".git").exists():
        return None
    try:
        return _git(root, "rev-parse", "HEAD", timeout=30)
    except (OSError, subprocess.SubprocessError):
        return None


def _clear(root):
    for child in root.iterdir():
        if child.is_dir() and not child.is_symlink():
            shutil.rmtree(child, ignore_errors=True)
        else:
            child.unlink()


def ensure():
    global last_error
    last_error = None
    root = folder()
    root.mkdir(parents=True, exist_ok=True)
    sha = commit(root)
    try:
        if sha:
            _git(root, "fetch", "--depth", "1", "origin", "HEAD")
            _git(root, "reset", "--hard", "FETCH_HEAD")
        else:
            _clear(root)
            _git(root, "clone", "--depth", "1", "--filter=blob:none", "--sparse", URL, ".")
            _git(root, "sparse-checkout", "set", *SPARSE)
    except (OSError, subprocess.SubprocessError) as err:
        raw = getattr(err, "stderr", None) or str(err)
        if isinstance(raw, bytes):
            raw = raw.decode("utf-8", errors="replace")
        detail = raw.strip()
        if sha:
            last_error = detail
            return root, sha
        _clear(root)
        raise AttStale("AllTheThings clone failed: %s" % detail) from err
    return root, commit(root)


PATTERN = re.compile(r"(?:\b(?:q|quest)\(\s*|\bquestID\s*=\s*)(\d+)(?![0-9])")


def comment_spans(text):
    """(start, end) of every Lua comment in `text`, line and block, outside strings."""
    spans, i, n = [], 0, len(text)
    while i < n:
        c = text[i]
        if c == "-" and text.startswith("--", i):
            m = re.match(r"--\[(=*)\[", text[i:])
            if m:
                close = text.find("]" + m.group(1) + "]", i + len(m.group(0)))
                end = n if close < 0 else close + len(m.group(1)) + 2
            else:
                close = text.find("\n", i)
                end = n if close < 0 else close
            spans.append((i, end))
            i = end
            continue
        if c in "\"'":
            i += 1
            while i < n and text[i] != c and text[i] != "\n":
                i += 2 if text[i] == "\\" else 1
        elif c == "[":
            m = re.match(r"\[(=*)\[", text[i:])
            if m:
                close = text.find("]" + m.group(1) + "]", i + len(m.group(0)))
                i = n if close < 0 else close + len(m.group(1)) + 1
        i += 1
    return spans


def find_quests(ids, root):
    found = {}
    if not ids:
        return found
    root = Path(root)
    base = root / ".contrib" / ".db" / "forever"
    for path in sorted(base.rglob("*.lua")) + sorted(base.rglob("*.txt")):
        if "00 - Missing DB" in path.relative_to(base).parts:
            continue
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        name = str(path.relative_to(root))
        spans = comment_spans(text)
        starts = [start for start, _ in spans]
        for hit in PATTERN.finditer(text):
            qid = int(hit.group(1))
            if qid not in ids:
                continue
            k = bisect.bisect_right(starts, hit.start()) - 1
            entry = (name, k >= 0 and hit.start() < spans[k][1])
            bucket = found.setdefault(qid, [])
            if entry not in bucket:
                bucket.append(entry)
    return found


def missing_quests(root):
    try:
        text = (Path(root) / MISSING).read_text(encoding="utf-8", errors="replace")
    except FileNotFoundError:
        return set()
    ids = set()
    for line in text.splitlines():
        hit = re.match(r"\s*q\((\d+)", line)
        if hit:
            ids.add(int(hit.group(1)))
    return ids
