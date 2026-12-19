"""The reputation group: ForeverDB, the reward catalog, factions, QuestieDB changes and liveness."""
import json
import os
import shlex

from . import builds, client, compare, factions, liveness, paths, questie, questions, questrep
from . import quests, repitems, settled, wago
from . import run as proc

FILES = ["Features/RepFinder/Data/Rewards.lua", "Features/RepFinder/Data/RewardVendors.lua"]
VAULT = ("rerun through ~/.config/env/bin/vault-env --pairs foreverdb-api-key FOREVERDB_API_KEY "
         "-- python3 -I scripts/update.py reputation")
STEPS = ("foreverdb", "rep rewards", "unlisted factions", "questie changes",
         "hand-in counts", "liveness")
DATA_ERRORS = (questie.SnapshotError, OSError, ValueError, KeyError, IndexError, ImportError)


def foreverdb(group):
    if os.environ.get("FOREVERDB_API_KEY"):
        if proc.step(group, "foreverdb", client.script("foreverdb.py", "fetch"), timeout=1800):
            group.used["foreverdb"] = builds.foreverdb_build()
    else:
        group.skipped("foreverdb", VAULT)


def rewards(group, forever, sparse):
    base = client.script("rep-rewards.py", "--itemsparse", str(sparse), "--client-build", forever)
    code, out = proc.capture(base + ["--dry-run"], timeout=1800)
    tail = "command: %s\n%s" % (shlex.join(base), "\n".join(out.splitlines()[-40:]))
    found = repitems.conflicts(group, out) if code is not None else 0
    if code is None or (code != 0 and not found):
        group.check("rep rewards preview", False, tail)
        group.skipped("rep rewards", "preview failed, so the catalog was not written")
    elif found:
        group.check("rep rewards preview", True, tail)
        group.skipped("rep rewards", "%d conflicts with the catalog, nothing written" % found)
    else:
        group.check("rep rewards preview", True, tail)
        proc.step(group, "rep rewards", base, timeout=1800)


def old_reader(group, recorded, toc):
    try:
        return questie.baked()(str(questie.snapshot(recorded, toc) / questie.TOC), ["Quest"])
    except DATA_ERRORS as e:
        group.check("questie old snapshot", False, str(e))
        return None


def changes(report, group, recorded, toc, installed, new, names):
    path = report.root / "diff.json"
    if not path.is_file():
        quests.release_diff(report, group, recorded.get("questie"), toc, installed)
        if not path.is_file():
            group.skipped("questie changes", "the QuestieDB release diff failed (see questie diff)")
            return
        group.check("questie diff here", True, "the report had no diff.json from the quests group, "
                    "so the reputation group made it")
    try:
        diff = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        group.check("questie changes", False, str(e))
        return
    old = old_reader(group, recorded.get("questie"), toc) if any(
        c["field"] == "removed" for c in diff) else None
    repitems.changes(group, diff, new, old, names)
    group.check("questie changes", True, "%d quest changes read from %s" % (len(diff), path))
    group.used["questie"] = installed


def run(report, args):
    group = report.group("reputation")
    try:
        got = builds.installed("wowf")
        recorded = builds.load_sources()
        toc = paths.questie_toc()
        installed = builds.questie_version(toc)
        questions.into(group)
    except (OSError, ValueError) as e:
        group.check("detect builds", False, str(e))
        return
    forever = client.effective(group, "forever", got, recorded.get("forever"))
    if not settled.readable(group):
        return
    if getattr(args, "dry_run", False):
        for name in STEPS:
            group.skipped(name, "dry run")
        return
    try:
        steps(report, group, recorded, toc, installed, forever)
    finally:
        compare.note(group, FILES)


def steps(report, group, recorded, toc, installed, forever):
    foreverdb(group)
    try:
        sparse, faction_csv = (wago.table(forever, n) for n in ("ItemSparse", "Faction"))
    except (wago.RateLimited, FileNotFoundError, RuntimeError, ValueError, OSError) as e:
        group.check("wago.tools tables", False, "%s for build %s" % (e, forever))
        sparse = faction_csv = None
    if sparse:
        rewards(group, forever, sparse)
    try:
        new = questie.baked()(str(toc), ["Quest"])
        rewarded = questrep.scan(new)
        ids, not_live, names = factions.listed()
        counts = questrep.turnin_counts()
    except DATA_ERRORS as e:
        group.check("questie data", False, str(e))
        return
    if faction_csv:
        every = {f for pairs in rewarded.values() for f in pairs}
        repitems.unlisted(group, factions.unlisted(faction_csv, ids, every))
    changes(report, group, recorded, toc, installed, new, names)
    by_faction = {f: sorted(q for q, p in rewarded.items()
                            if f in p and questrep.is_live(q, not_live.get(f, ()))) for f in ids}
    stored = questions.load()
    repitems.hand_ins(group, new, by_faction, counts, names, stored)
    liveness.run(group, by_faction, names, stored)
