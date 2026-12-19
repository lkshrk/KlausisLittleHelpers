"""Which icon files the installed builds list, and which ids wago.tools lacked lately."""
import csv
import json
import time

from . import builds, client, paths, wago

PREFIX = "interface\\icons\\"
COLUMNS = (("Item", "IconFileDataID"), ("SpellMisc", "SpellIconFileDataID"),
           ("ItemAppearance", "DefaultIconFileDataID"))
MAX_AGE = 7 * 86400
LISTS = (("wowf", "forever"), ("wow", "retail"))


def edition_builds(group):
    recorded = builds.load_sources()
    return {e: client.effective(group, label, builds.installed(e), recorded.get(label))
            for e, label in LISTS}


def manifest_ids(path):
    ids = set()
    with open(path, encoding="utf-8-sig", newline="") as f:
        for row in csv.DictReader(f):
            if row["FilePath"].replace("/", "\\").lower().startswith(PREFIX) and row["ID"].isdigit():
                ids.add(int(row["ID"]))
    return ids


def column_ids(path, column):
    with open(path, encoding="utf-8-sig", newline="") as f:
        return {int(row[column]) for row in csv.DictReader(f)
                if row[column].isdigit() and int(row[column]) > 0}


def one(build, table=None):
    """(union of the icon ids the build's tables name, the sources that contributed)."""
    table = table or wago.table
    readers = (("ManifestInterfaceData", manifest_ids),) + tuple(
        ("%s.%s" % (name, column), lambda path, c=column: column_ids(path, c))
        for name, column in COLUMNS)
    ids, used, lacking = set(), [], []
    for label, read in readers:
        try:
            found = read(table(build, label.split(".")[0]))
        except FileNotFoundError:
            lacking.append(label)
            continue
        ids |= found
        used.append("%s %d" % (label, len(found)))
    if not used:
        raise ValueError("no icon table is available for build %s" % build)
    source = ", ".join(used)
    if lacking:
        source += "; not on wago.tools: " + ", ".join(lacking)
    return ids, source


def cached_table(build, name):
    """The cached CSV; FileNotFoundError when wago.tools has no such table, ValueError when it was never fetched."""
    path = paths.cache("wago", build) / (name + ".csv")
    if not path.is_file() and wago.missing_mark(build, name).is_file():
        raise FileNotFoundError(path)
    if not path.is_file():
        raise ValueError("%s is not cached; run the icons group or fetch it from wago.tools" % path)
    return path


def listed(group, by_edition):
    """({id: {editions}}, key of both builds); a failed check and None when a build cannot be read."""
    found, notes = {}, []
    try:
        for edition, build in by_edition.items():
            ids, source = one(build)
            notes.append("%s %s: %d icons from %s" % (edition, build, len(ids), source))
            for i in ids:
                found.setdefault(i, set()).add(edition)
    except (wago.RateLimited, RuntimeError, ValueError, KeyError, OSError) as e:
        group.check("icon lists", False, str(e))
        return None
    group.check("icon lists", True, "\n".join(notes))
    return found


def _file():
    return paths.cache("wago") / "casc-missing.json"


def _stamps(key, now):
    try:
        data = json.loads(_file().read_text(encoding="utf-8"))
        if data["key"] != key:
            return {}
        return {int(i): float(t) for i, t in data["ids"].items() if now - float(t) < MAX_AGE}
    except (OSError, ValueError, TypeError, KeyError, AttributeError):
        return {}


def known_missing(key, now=None):
    return set(_stamps(key, now or time.time()))


def remember_missing(key, ids, now=None):
    now = now or time.time()
    stamps = _stamps(key, now)
    stamps.update({i: now for i in ids})
    _file().parent.mkdir(parents=True, exist_ok=True)
    _file().write_text(json.dumps({"key": key, "ids": {str(i): t for i, t in stamps.items()}}),
                       encoding="utf-8")
