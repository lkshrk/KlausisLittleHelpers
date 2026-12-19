"""QuestieDB release snapshots and the diff between two of them."""
import importlib.util
import io
import os
import re
import shutil
import tempfile
import urllib.error
import urllib.request
import zipfile
from pathlib import Path, PurePosixPath

from . import builds, paths

TOC = "QuestieDB_Forever.toc"
URL = "https://github.com/Questie/QuestieDB/releases/download/v%s/QuestieDB-%s-Forever.zip"
MAX_BYTES = 200 * 1024 * 1024
FIELDS = (("starts", 2), ("ends", 3), ("races", 6), ("objectives", 10),
          ("minRep", 19), ("maxRep", 20), ("rep", 26))


class SnapshotError(Exception):
    pass


def readers():
    spec = importlib.util.spec_from_file_location(
        "rep_quests_readers", paths.REPO / "scripts" / "rep_quests_readers.py")
    if spec is None or spec.loader is None:
        raise SnapshotError("cannot load scripts/rep_quests_readers.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def baked():
    return readers().Baked


def default_fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "klh-data-update"})
    try:
        with urllib.request.urlopen(req, timeout=300) as resp:
            body = resp.read(MAX_BYTES + 1)
        if len(body) > MAX_BYTES:
            raise SnapshotError("download of %s is larger than %d bytes" % (url, MAX_BYTES))
        return body
    except (urllib.error.URLError, OSError) as e:
        raise SnapshotError("download of %s failed: %s" % (url, e))


def unpack(body, out):
    try:
        z = zipfile.ZipFile(io.BytesIO(body))
    except zipfile.BadZipFile as e:
        raise SnapshotError("not a zip: %s" % e)
    with z:
        names = z.namelist()
        for n in names:
            parts = PurePosixPath(n.replace("\\", "/")).parts
            if n.startswith(("/", "\\")) or ".." in parts or re.match(r"^[A-Za-z]:", n):
                raise SnapshotError("unsafe path in the zip: %r" % n)
        hits = [n for n in names if PurePosixPath(n).name == TOC]
        if len(hits) != 1:
            raise SnapshotError("the zip holds %d %s files" % (len(hits), TOC))
        if z.getinfo(hits[0]).file_size > MAX_BYTES:
            raise SnapshotError("%s is larger than %d bytes" % (TOC, MAX_BYTES))
        (out / TOC).write_bytes(z.read(hits[0]))


def check(toc):
    with open(toc, encoding="utf-8", errors="replace") as f:
        if not any(line.startswith("## X-Quest-") for line in f):
            raise SnapshotError("%s holds no QuestieDB quest data" % toc)


def installed_version(toc):
    try:
        return builds.questie_version(toc)
    except (OSError, ValueError):
        return None


def snapshot(version, toc=None, fetch=None):
    if not isinstance(version, str) or not re.fullmatch(r"\d+(\.\d+)*", version):
        raise SnapshotError("invalid QuestieDB version %r" % (version,))
    dest = paths.cache("questie", version)
    if (dest / TOC).is_file():
        return dest
    dest.mkdir(parents=True, exist_ok=True)
    src = Path(toc) if toc else paths.questie_toc()
    tmp = Path(tempfile.mkdtemp(prefix="fetch-", dir=dest.parent))
    try:
        if installed_version(src) == version:
            shutil.copyfile(src, tmp / TOC)
        else:
            unpack((fetch or default_fetch)(URL % (version, version)), tmp)
        check(tmp / TOC)
        os.replace(tmp / TOC, dest / TOC)
    except OSError as e:
        raise SnapshotError("snapshot %s failed: %s" % (version, e))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    return dest


def diff(old, new, reader=None):
    reader = reader or baked()
    a, b = (reader(str(Path(p) / TOC), ["Quest"]) for p in (old, new))
    before, after = set(a.ids("Quest")), set(b.ids("Quest"))
    out = [{"quest": q, "field": "added", "old": None, "new": None} for q in sorted(after - before)]
    out += [{"quest": q, "field": "removed", "old": None, "new": None} for q in sorted(before - after)]
    for q in sorted(before & after):
        for name, index in FIELDS:
            was, now = a.field("Quest", q, index), b.field("Quest", q, index)
            if was != now:
                out.append({"quest": q, "field": name, "old": was, "new": now})
    return out


def summary(changes):
    if not changes:
        return "no quest changes"
    counts = {}
    for c in changes:
        counts[c["field"]] = counts.get(c["field"], 0) + 1
    return "%d quest changes: %s" % (len(changes), ", ".join(
        "%d %s" % (n, k) for k, n in sorted(counts.items())))
