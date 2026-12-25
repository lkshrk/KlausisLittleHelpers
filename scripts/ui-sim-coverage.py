#!/usr/bin/env python3
"""Usage: scripts/ui-sim-coverage.py forever|retail <test log> [--list]
Fails when the simulator tests leave a UI file mostly unused. --list prints every UI file's share."""
import importlib.util
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEAST = 0.5
UI_PATH = re.compile(r"(^|/)UI/|^Core/(Hub|Widgets)/")
UI_CODE = re.compile(r"\bCreate(FontString|Texture)\(|\bCreateFrame\(\"(Button|EditBox|ScrollFrame|Slider|CheckButton)\""
                     r"|\b(?:Style|S)\.(?:Text|Button)\(|\bUI\.(?:%s)\(" % "|".join(sorted(path.stem for path in (ROOT / "Core/UI").glob("*.lua"))))
FUNCTION = re.compile(r"^function <.*:(\d+),\d+>", re.M)
RAN = re.compile(r"^KLHRAN KlausisLittleHelpers(_[A-Za-z]+)?/(.+\.lua):(\d+)$", re.M)


FOREVER, RETAIL, BOTH = ("forever",), ("retail",), ("forever", "retail")
QUESTIE = "needs Questie's quests"
TSM = "needs TradeSkillMaster's prices"
PRICES = "needs auction prices"
TUSTUI = "needs TustUI and EllesmereUI"
EUI = "needs EllesmereUI's icon picker"
ICONS = "the simulator has no icon list"
SHARED = "only the pages above that need another addon use it"
FOREVER_ONLY = "only Forever pages use it"
UNTESTED = "no test types or picks in it yet"
UNUSED = "no page uses it now"
EXCEPTIONS = {
    "Core/UI.lua": (RETAIL, FOREVER_ONLY),
    "Core/UI/Button.lua": (BOTH, UNUSED),
    "Core/UI/ColumnHeader.lua": (BOTH, SHARED),
    "Core/UI/CopyText.lua": (BOTH, ICONS),
    "Core/UI/FactLine.lua": (BOTH, SHARED),
    "Core/UI/GroupHeader.lua": (BOTH, UNUSED),
    "Core/UI/HideToggle.lua": (RETAIL, FOREVER_ONLY),
    "Core/UI/ListRow.lua": (BOTH, UNUSED),
    "Core/UI/MarkButton.lua": (RETAIL, FOREVER_ONLY),
    "Core/UI/Palette.lua": (BOTH, SHARED),
    "Core/UI/ProgressBar.lua": (RETAIL, FOREVER_ONLY),
    "Core/UI/RequirementLine.lua": (RETAIL, FOREVER_ONLY),
    "Core/UI/ScrollList.lua": (BOTH, SHARED),
    "Core/UI/Section.lua": (BOTH, SHARED),
    "Core/UI/StatCell.lua": (BOTH, UNUSED),
    "Core/UI/TableRow.lua": (BOTH, SHARED),
    "Core/UI/WatcherParts.lua": (RETAIL, FOREVER_ONLY),
    "Core/UI/WindowButton.lua": (BOTH, UNUSED),
    "Core/Widgets/Dropdown.lua": (BOTH, UNTESTED),
    "Core/Widgets/Input.lua": (BOTH, UNTESTED),
    "Core/Widgets/List.lua": (BOTH, UNTESTED),
    "Features/CraftDemand/UI/Page.lua": (FOREVER, TSM),
    "Features/CraftDemand/UI/RecipeList.lua": (FOREVER, TSM),
    "Features/CraftDemand/UI/SearchHead.lua": (FOREVER, TSM),
    "Features/CraftDemand/UI/TeachTool.lua": (FOREVER, TSM),
    "Features/IconSearch/EUIPicker.lua": (BOTH, EUI),
    "Features/IconSearch/IconSearch.lua": (BOTH, ICONS),
    "Features/IconSearch/UI/Grid.lua": (BOTH, ICONS),
    "Features/Modules.lua": (RETAIL, FOREVER_ONLY),
    "Features/RepFinder/UI/DetailBody.lua": (FOREVER, QUESTIE),
    "Features/RepFinder/UI/DetailMapButton.lua": (FOREVER, QUESTIE),
    "Features/RepFinder/UI/DetailPage.lua": (FOREVER, QUESTIE),
    "Features/RepFinder/UI/HubFactions.lua": (FOREVER, QUESTIE),
    "Features/RepFinder/UI/ItemEntry.lua": (FOREVER, QUESTIE),
    "Features/RepFinder/UI/QuestList.lua": (FOREVER, QUESTIE),
    "Features/RepFinder/UI/QuestRow.lua": (FOREVER, QUESTIE),
    "Features/RepFinder/UI/SearchBox.lua": (FOREVER, UNTESTED),
    "Features/RepFinder/UI/StepRow.lua": (FOREVER, QUESTIE),
    "Features/RepFinder/UI/VendorLine.lua": (FOREVER, QUESTIE),
    "Features/TurnInRoute/RouteCurrentStop.lua": (FOREVER, QUESTIE),
    "Features/TurnInRoute/RouteDraw.lua": (FOREVER, QUESTIE),
    "Features/TurnInRoute/RouteLeg.lua": (FOREVER, QUESTIE),
    "Features/TurnInRoute/RoutePage.lua": (FOREVER, QUESTIE),
    "Features/TurnInRoute/RouteSourcesPanel.lua": (FOREVER, QUESTIE),
    "Features/TurnInRoute/RouteStart.lua": (FOREVER, QUESTIE),
    "Features/TurnInRoute/RouteStop.lua": (FOREVER, QUESTIE),
    "Features/TurnInRoute/RouteStopColumns.lua": (FOREVER, QUESTIE),
    "Features/TurnInRoute/RouteStopRow.lua": (FOREVER, QUESTIE),
    "Features/TurnInRoute/RouteStopsPanel.lua": (FOREVER, QUESTIE),
    "Features/TurnInRoute/RouteWindow.lua": (FOREVER, QUESTIE),
    "Features/TurnInRoute/TurnInRoute.lua": (FOREVER, QUESTIE),
    "Features/TustUIXPBar/TustUIXPBar.lua": (BOTH, TUSTUI),
    "Features/WritCrate/UI/AHButton.lua": (FOREVER, PRICES),
    "Features/WritCrate/UI/AHHost.lua": (FOREVER, PRICES),
    "Features/WritCrate/UI/Controls.lua": (FOREVER, PRICES),
    "Features/WritCrate/UI/Layout.lua": (FOREVER, PRICES),
    "Features/WritCrate/UI/LineRow.lua": (FOREVER, PRICES),
    "Features/WritCrate/UI/OptionRow.lua": (FOREVER, PRICES),
    "Features/WritCrate/UI/Page.lua": (FOREVER, PRICES),
    "Features/WritCrate/UI/PlanPane.lua": (FOREVER, PRICES),
    "Features/WritCrate/WritCrateUse.lua": (FOREVER, PRICES),
    "Features/WritCrate/WritPlanList.lua": (FOREVER, PRICES),
}


def client_files(client):
    spec = importlib.util.spec_from_file_location("ui_sim_inputs", ROOT / "scripts" / "ui-sim-inputs.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    new = subprocess.run(["git", "ls-files", "-z", "--others", "--exclude-standard"], check=True, capture_output=True, text=True, cwd=ROOT)
    return module.inputs(client, [name for name in new.stdout.split("\0") if name])


def is_ui(name, source):
    return name.endswith(".lua") and name.startswith(("Core/", "Features/")) and bool(UI_PATH.search(name) or UI_CODE.search(source))


def functions(name):
    listing = subprocess.run(["luac5.1", "-l", "-p", name], check=True, capture_output=True, text=True, cwd=ROOT).stdout
    return {int(line) for line in FUNCTION.findall(listing)}


def ran(log):
    found = {}
    for folder, name, line in RAN.findall(log):
        if folder:
            parent = "Features" if (ROOT / "Features" / folder[1:]).is_dir() else "Data"
            name = "%s/%s/%s" % (parent, folder[1:], name)
        found.setdefault(name, set()).add(int(line))
    return found


def shares(files, log):
    """The share of its functions the tests ran, for every UI file that has any."""
    used, result = ran(log), {}
    for name, source in files.items():
        if is_ui(name, source.decode("utf-8", "replace")):
            known = functions(name)
            if known:
                result[name] = len(known & used.get(name, set())) / len(known)
    return result


def problems(share, client, exceptions):
    found = []
    for name, value in sorted(share.items()):
        clients, _ = exceptions.get(name, ((), ""))
        if client in clients:
            if value >= LEAST:
                found.append("%s: %d%% covered, remove its exception" % (name, value * 100))
        elif value < LEAST:
            found.append("%s: the simulator tests use only %d%% of its functions, at least %d%% needed" % (name, value * 100, LEAST * 100))
    for name, (clients, _) in sorted(exceptions.items()):
        if client in clients and name not in share:
            found.append("%s: has an exception but is no UI file of this client" % name)
    return found


def main(argv):
    if len(argv) < 3 or argv[1] not in ("forever", "retail"):
        sys.exit(__doc__)
    client = argv[1]
    log = Path(argv[2]).read_text(encoding="utf-8", errors="replace")
    if not RAN.search(log):
        sys.exit("ui coverage: the test log names no KLH function")
    share = shares(client_files(client), log)
    if "--list" in argv:
        for name, value in sorted(share.items(), key=lambda item: item[1]):
            print("%3d%% %s" % (value * 100, name))
    found = problems(share, client, EXCEPTIONS)
    if found:
        sys.exit("ui coverage:\n  " + "\n  ".join(found))
    print("ui coverage: %d UI files" % len(share))


if __name__ == "__main__":
    main(sys.argv)
