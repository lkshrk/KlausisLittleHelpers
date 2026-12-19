"""AllTheThings lookups; the clone is untrusted text, never imported or run."""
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


def commented(line, end):
    """True when a Lua line comment opens before `end`, outside any string."""
    i = 0
    while i < end:
        c = line[i]
        if c == "-" and line.startswith("--", i):
            return True
        if c in "\"'":
            i += 1
            while i < len(line) and line[i] != c:
                i += 2 if line[i] == "\\" else 1
        elif c == "[":
            m = re.match(r"\[(=*)\[", line[i:])
            if m:
                close = line.find("]" + m.group(1) + "]", i + len(m.group(0)))
                if close < 0:
                    return False
                i = close + len(m.group(1)) + 1
        i += 1
    return False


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
            lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
        except OSError:
            continue
        name = str(path.relative_to(root))
        for line in lines:
            for hit in PATTERN.finditer(line):
                qid = int(hit.group(1))
                if qid not in ids:
                    continue
                entry = (name, commented(line, hit.start()))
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
