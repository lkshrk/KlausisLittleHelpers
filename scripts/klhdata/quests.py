"""The quests group: the QuestieDB release diff, writ data and the book check."""
import hashlib
import json
import re
import subprocess

from . import builds, client, compare, paths, questie, questions, settled
from . import run as proc

FILES = ["Data/Writs.lua", "Data/WaylaidCrates.lua"]
WRITS_DOC = "docs/4. Deep Dive/Data and Generators.md"
BOOKS_DOC = "docs/books.md"
ROW = re.compile(r"^\s*\{ tier = .*?\bquestID = (\d+)")
DIFF = re.compile(r"^\d+ .+?: \S")
NAME = re.compile(r'\bname = "([^"]*)"')
PLACED = re.compile(r'\bnpc = "[^"]+".*\bx = [\d.]+')


def writ_items(text):
    out = []
    for line in text.splitlines():
        m = ROW.match(line)
        if m and "npcID" not in line and not PLACED.search(line):
            name = NAME.search(line)
            out.append((int(m.group(1)), name.group(1) if name else "?"))
    return out


def classify(code, output):
    """The difference lines of books-check.py, or None when it crashed."""
    lines = [x for x in output.splitlines() if x.strip()]
    if code == 0:
        return []
    if code == 1 and lines and all(DIFF.match(x) for x in lines):
        return lines
    return None


def book_id(line):
    slug = re.sub(r"[^a-z0-9]+", "-", line.lower()).strip("-")[:48]
    return "books-%s-%s" % (slug, hashlib.sha1(line.encode()).hexdigest()[:6])


def add_writ_items(group):
    try:
        text = (paths.REPO / "Data" / "Writs.lua").read_text(encoding="utf-8")
    except OSError as e:
        group.check("writ items", False, str(e))
        return
    for quest, name in writ_items(text):
        group.item(id="writ-npc-%d" % quest, group="quests", kind="research",
                   subject="Writ turn-in NPC", ids=[quest],
                   question="Who takes in the writ %s (quest %d)? QuestieDB has no turn-in NPC for it."
                            % (name, quest),
                   tried=["QuestieDB quest ends"], hint=WRITS_DOC)


def books(group, toc):
    argv = client.script("books-check.py", str(toc))
    try:
        done = subprocess.run(argv, cwd=paths.REPO, text=True, timeout=600,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    except (OSError, subprocess.TimeoutExpired) as e:
        group.check("books-check", False, str(e))
        return
    lines = classify(done.returncode, done.stdout)
    if lines is None:
        group.check("books-check", False, "\n".join(done.stdout.splitlines()[-40:]))
        return
    known = settled.ids("books")
    open_lines = [x for x in lines if book_id(x) not in known]
    note = "%d settled lines left out (scripts/data/settled.json)\n" % (len(lines) - len(open_lines))
    group.check("books-check", True, ("" if len(open_lines) == len(lines) else note)
                + ("\n".join(open_lines[-40:]) or "no differences"))
    for line in open_lines:
        num = re.match(r"(\d+) ", line)
        group.item(id=book_id(line), group="quests", kind="research",
                   subject="Library book differs from QuestieDB", ids=[int(num.group(1))] if num else [],
                   question=line, tried=["scripts/books-check.py"], hint=BOOKS_DOC)


def release_diff(report, group, recorded, toc, installed):
    if not isinstance(recorded, str) or not recorded:
        group.check("questie diff", False, "sources.json records no questie version")
        return
    try:
        old = questie.snapshot(recorded, toc)
        new = questie.snapshot(installed, toc)
        changes = questie.diff(old, new)
        target = report.root / "diff.json"
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(json.dumps(changes, indent=1) + "\n", encoding="utf-8")
    except (questie.SnapshotError, OSError, ValueError, ImportError) as e:
        group.check("questie diff", False, str(e))
        return
    group.check("questie diff", True, "%s to %s: %s" % (recorded, installed, questie.summary(changes)))
    group.check("diff file", True, str(target))
    group.used["questie"] = installed


def run(report, args):
    group = report.group("quests")
    try:
        toc = paths.questie_toc()
        recorded = builds.load_sources()
        installed = builds.questie_version(toc)
        got = builds.installed("wowf")
        questions.into(group)
    except (OSError, ValueError) as e:
        group.check("detect builds", False, str(e))
        return
    forever = client.effective(group, "forever", got, recorded.get("forever"))
    if not settled.readable(group):
        return
    if getattr(args, "dry_run", False):
        for name in ("questie diff", "writ data", "books-check"):
            group.skipped(name, "dry run")
        return
    try:
        release_diff(report, group, recorded.get("questie"), toc, installed)
        tooltips = paths.cache("wowhead-tooltips")
        tooltips.mkdir(parents=True, exist_ok=True)
        argv = client.script("writ-data.py", str(toc.parent), str(tooltips),
                             "--fetch", "--build", forever)
        ok = proc.step(group, "writ data", argv, timeout=1800)
    finally:
        compare.note(group, FILES)
    if ok:
        add_writ_items(group)
    else:
        group.skipped("writ items", "writ-data failed, so the writs without a turn-in were not checked")
    books(group, toc)
