"""The icons group: names from the community listfile, pictures from the client or wago.tools, tag sheets."""
import json
from pathlib import Path

from . import builds, compare, fingerprint, iconfetch, iconlists, paths, questions
from . import run as proc
from .client import script

STEPS = ("listfile", "icon catalog", "icon extraction", "wago.tools fallback", "icon sheets")
NAMES = "Data/IconNames.lua"
TAGS = "Data/IconVisualTags.lua"
EXTRACT_TIMEOUT = 3600
SUBJECT = "Tag icon sheet"


def work():
    return paths.cache("icon-visual", "work")


def extraction(group, args):
    value = fingerprint.digest([paths.REPO / NAMES, paths.REPO / TAGS],
                               [builds.installed("wowf"), builds.installed("wow")])
    if not (getattr(args, "force", False) or fingerprint.due("icons", value)):
        group.skipped("icon extraction", "inputs unchanged")
        return None
    ok = proc.step(group, "icon extraction", script("icon-visual/build.py"),
                   timeout=EXTRACT_TIMEOUT)
    if ok:
        fingerprint.mark("icons", value)
    return ok


def sheets(group):
    folder = work()
    try:
        names = json.loads((folder / "sheets.json").read_text(encoding="utf-8"))
        groups = json.loads((folder / "groups.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return
    for name, hashes in sorted(names.items()):
        ids = sorted({i for h in hashes for _, i in groups.get(h, {}).get("members", [])})
        group.item(id="icons-sheet-" + name, group="icons", kind="research", subject=SUBJECT,
                   ids=ids, hint=str(folder / "sheets" / (name + ".png")), tried=[],
                   question="Tag the %d pictures on this sheet (numbered left to right, top to "
                            "bottom), then run `icons merge <tags.jsonl>`." % len(hashes))


def merged_sheets(journal):
    """Sheet names in a tags file, read the way icon-visual/merge.py reads them."""
    found = set()

    def walk(v):
        if isinstance(v, dict):
            if isinstance(v.get("sheet"), str) and isinstance(v.get("items"), list):
                found.add(v["sheet"].zfill(4)[-4:])
            else:
                for x in v.values():
                    walk(x)
        elif isinstance(v, list):
            for x in v:
                walk(x)
        elif isinstance(v, str) and '"items"' in v and '"sheet"' in v:
            try:
                walk(json.loads(v))
            except ValueError:
                pass

    for line in Path(journal).read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            walk(json.loads(line))
        except ValueError:
            pass
    return found


def merge(report, journal):
    group = report.group("icons")
    group.checks = [c for c in group.checks if c["name"] != "icon tag merge"]
    path = Path(journal).resolve()
    if not path.is_file():
        group.check("icon tag merge", False, "no such file: %s" % journal)
        return
    if proc.step(group, "icon tag merge", script("icon-visual/merge.py", str(path), "--write"),
                 timeout=600):
        done = {"icons-sheet-" + name for name in merged_sheets(path)}
        group.items = [i for i in group.items if i["id"] not in done]
        group.changes = [c for c in group.changes if c["path"] != TAGS]
        compare.note(group, [TAGS])


def pictures(group, args):
    built = extraction(group, args)
    if built is False:
        return False
    by_edition = iconlists.edition_builds(group)
    listed = iconlists.listed(group, by_edition)
    if listed is None:
        group.skipped("wago.tools fallback", "icon lists unavailable; the encrypted question was left as it was")
        return True
    ids = iconfetch.untagged()
    fb = iconfetch.fallback(ids, listed, "|".join(by_edition.values()))
    group.check("wago.tools fallback", fb.error is None,
                "%d untagged ids in the listfile; %s" % (len(ids), fb.summary()))
    iconfetch.update_question(group, fb)
    if not fb.extra:
        return True
    extra = iconfetch.write_extra(fb)
    value = fingerprint.digest([extra])
    if built is None and not fingerprint.due("icons-extra", value):
        group.skipped("icon extraction (wago.tools files)", "files unchanged")
        return True
    ok = proc.step(group, "icon extraction (wago.tools files)",
                   script("icon-visual/build.py", "--extra", str(extra)), timeout=EXTRACT_TIMEOUT)
    if ok:
        fingerprint.mark("icons-extra", value)
    return ok


def run(report, args):
    rest = getattr(args, "rest", None) or []
    if rest[:1] == ["merge"]:
        return merge(report, rest[1])
    group = report.group("icons")
    try:
        questions.into(group)
    except (OSError, ValueError) as e:
        group.check("open questions", False, str(e))
    if getattr(args, "dry_run", False):
        for name in STEPS:
            group.skipped(name, "dry run")
        return
    try:
        if steps(group, args):
            sheets(group)
    finally:
        compare.note(group, [NAMES])


def steps(group, args):
    try:
        listfile = iconfetch.listfile(group)
        return bool(listfile and proc.step(group, "icon catalog",
                                           script("icon-catalog.py", str(listfile)), timeout=600)
                    and pictures(group, args))
    except (OSError, ValueError) as e:
        group.check("icons inputs", False, str(e))
        return False
