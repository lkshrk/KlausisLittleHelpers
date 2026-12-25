"""The maps group: terrain and city walks rerun only when their inputs change, plus the audit."""
import re

from . import builds, compare, fingerprint, paths, questions, settled
from . import run as proc
from .client import script

FILES = ["Data/Maps/Terrain.lua", "Data/Maps/Cities.lua"]
SUBJECT = "Quest NPC off the walkable terrain"
HINT = "docs/terrain-routing.md"
UNREACHED = "unreached regions with spawns"
STEPS = ("terrain", "cities", "terrain audit")
TERRAIN_TIMEOUT = 1800
CITIES_TIMEOUT = 7200


def _glob(*patterns):
    found = []
    for pattern in patterns:
        found += sorted(paths.REPO.glob(pattern))
    return found


def inputs(step):
    forever = builds.installed("wowf")
    if step == "terrain":
        files = _glob("scripts/terrain/*.py", "scripts/terrain/*.cpp",
                      "Data/TaxiPaths.lua", "Data/Teleports.lua")
    elif step == "cities":
        files = _glob("scripts/terrain/*.py", "scripts/rep_quests_readers.py",
                      "Data/ZoneGates.lua", "Data/Maps/Terrain.lua")
        files.append(paths.questie_toc())
    else:
        raise ValueError("unknown maps step %r" % (step,))
    return files, [forever]


HEADERLESS = ("Data/TaxiPaths.lua", "Data/Maps/Terrain.lua")


def unreached(text, known=frozenset()):
    """Unreached rows by zone; a row whose every spawn is settled is left out."""
    zones = {}
    rows = text.split(UNREACHED, 1)[-1].splitlines()[2:] if UNREACHED in text else []
    for line in rows:
        cols = line.split("\t")
        if len(cols) != 8 or not cols[3].isdigit():
            continue
        zone, at, _, spawns, _, _, names, ids = cols
        keys = {"%s:%s" % (k.lower(), n) for k, n in (i.split(":", 1) for i in ids.split(",") if ":" in i)}
        if keys and keys <= known:
            continue
        entry = zones.setdefault(zone, {"at": [], "spawns": 0, "names": [], "ids": set()})
        entry["at"].append(at)
        entry["spawns"] += int(spawns)
        entry["names"] += [n.strip() for n in names.split(";") if n.strip()]
        entry["ids"].update(tuple(i.split(":")) for i in ids.split(",")
                            if ":" in i and i.lower() not in known)
    return zones


def research(group, text):
    for zone, e in sorted(unreached(text, settled.ids("maps")).items()):
        slug = re.sub(r"[^a-z0-9]+", "-", zone.lower()).strip("-")
        found = sorted((k, int(i)) for k, i in e["ids"] if i.isdigit())
        labels = ", ".join("%s:%d" % (k.lower(), i) for k, i in found)
        question = ("%d quest starter or finisher spawns in %s stand on terrain the walkable "
                    "regions do not reach (region points %s): %s. Names shown are the most "
                    "common, e.g. %s. Which are real spawn points, and do they need a hand link?"
                    % (e["spawns"], zone, "; ".join(e["at"]), labels, "; ".join(e["names"])))
        group.item(id="terrain-unreached-" + slug, group=group.name, kind="research",
                   subject=SUBJECT, ids=sorted({i for _, i in found}), question=question,
                   tried=["scripts/terrain/audit.py"], hint=HINT)


def generate(group, name, argv, timeout, args, save=None):
    files, extra = inputs(name)
    value = fingerprint.digest(files, extra, [paths.REPO / f for f in HEADERLESS])
    if not (getattr(args, "force", False) or fingerprint.due(name, value)):
        group.skipped(name, "inputs unchanged")
        return None
    ok = proc.step(group, name, argv, timeout=timeout, save=save)
    if ok:
        fingerprint.mark(name, value)
    return ok


def run(report, args):
    group = report.group("maps")
    try:
        questions.into(group)
    except (OSError, ValueError) as e:
        group.check("open questions", False, str(e))
    if not settled.readable(group):
        return
    if getattr(args, "dry_run", False):
        for name in STEPS:
            group.skipped(name, "dry run")
        return
    try:
        steps(report, group, args)
    finally:
        compare.note(group, FILES)


def steps(report, group, args):
    try:
        toc = paths.questie_toc()
        terrain = generate(group, "terrain", script("terrain/terrain.py", "--report"),
                           TERRAIN_TIMEOUT, args, save=report.root / "terrain-report.txt")
        if terrain is False:
            group.skipped("cities", "terrain failed")
        else:
            generate(group, "cities", script("terrain/cities.py", str(toc)), CITIES_TIMEOUT, args)
    except (OSError, ValueError) as e:
        group.check("maps inputs", False, str(e))
        return
    code, out = proc.capture(script("terrain/audit.py", str(toc)), timeout=600)
    group.check("terrain audit", code == 0, "\n".join(out.splitlines()[-40:]))
    if code == 0:
        research(group, out)
