"""The client data group: tables from wago.tools, then the generators that read them."""
import sys

from . import builds, compare, paths, questions, wago
from . import run as proc

RECIPES = ["SkillLineAbility", "SpellEffect", "SpellReagents", "SpellName", "SpellCooldowns",
           "SpellCategories", "ItemEffect", "ItemXItemEffect", "ItemSparse"]
TAXI = ["TaxiNodes", "TaxiPath", "TaxiPathNode"]
DISPLAY_FOREVER = ["Item", "ItemSparse", "SpellMisc", "SpellName"]
DISPLAY_RETAIL = ["Item", "ItemSparse", "SpellMisc", "SpellName"]
FILES = ["Features/CraftDemand/Data/Recipes.lua", "Data/TaxiPaths.lua", "Data/Icons/IconDisplayNamesForever.lua",
         "Data/Icons/IconDisplayNamesRetail.lua", "Data/Icons/IconIDsForever.lua", "Data/Icons/IconIDsRetail.lua",
         "Data/Icons/IconSearchLower.lua"]


def number(build):
    try:
        return int(str(build).rsplit(".", 1)[-1])
    except ValueError:
        return None


def effective(group, label, installed, recorded):
    """The installed build, unless it is older than the recorded one."""
    a, b = number(installed), number(recorded)
    if a is not None and b is not None and a < b:
        group.check("%s build" % label, True,
                    "installed %s is older than the recorded %s; using %s"
                    % (installed, recorded, recorded))
        return recorded
    return installed


def script(name, *args):
    return [sys.executable, "-I", str(paths.REPO / "scripts" / name)] + list(args)


def fetch(group, build, names):
    try:
        return wago.tables(build, sorted(set(names)))
    except FileNotFoundError:
        group.check("wago.tools tables", False, "wago.tools has no tables for build %s" % build)
    except (wago.RateLimited, RuntimeError, ValueError, OSError) as e:
        group.check("wago.tools tables", False, "%s for build %s" % (e, build))
    return None


def recipe_items(group):
    build = builds.foreverdb_build()
    folder = build and paths.cache("foreverdb") / build / "items-detail"
    if folder and folder.is_dir():
        return ["--items", str(folder)]
    group.check("foreverdb items", False, "no ForeverDB item records%s, so crafted items the client lacks get no binding; "
                "run foreverdb.py fetch, then recipes-data.py --unknown piped into foreverdb.py fetch-items"
                % (" for build %s" % build if build else ""))
    return []


def steps(forever, retail, fdir, rdir, items=()):
    return [("recipes", script("recipes-data.py", forever, str(fdir), *items)),
            ("taxi", script("taxi-data.py", forever, str(fdir))),
            ("icon names forever", script("icon-display-names.py", "forever", forever, str(fdir))),
            ("icon names retail", script("icon-display-names.py", "retail", retail, str(rdir))),
            ("icon search lower", script("icon-search-lower.py"))]


def run(report, args):
    group = report.group("client")
    try:
        got = {"forever": builds.installed("wowf"), "retail": builds.installed("wow")}
        recorded = builds.load_sources()
        questions.into(group)
    except (OSError, ValueError) as e:
        group.check("detect builds", False, str(e))
        return
    forever = effective(group, "forever", got["forever"], recorded.get("forever"))
    retail = effective(group, "retail", got["retail"], recorded.get("retail"))
    if getattr(args, "dry_run", False):
        for name, _ in steps(forever, retail, "<tables>", "<tables>"):
            group.skipped(name, "dry run")
        return
    fdir = fetch(group, forever, RECIPES + TAXI + DISPLAY_FOREVER)
    rdir = fdir and fetch(group, retail, DISPLAY_RETAIL)
    if not rdir:
        return
    for name, argv in steps(forever, retail, fdir, rdir, recipe_items(group)):
        if not proc.step(group, name, argv, timeout=1800):
            break
    else:
        group.used.update(forever=forever, retail=retail)
    compare.note(group, FILES)
