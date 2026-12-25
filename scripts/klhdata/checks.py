"""Run scripts/check.sh and turn failing count pins into research items."""
import re

from . import iconpack, paths
from . import run as runner

DOC = "docs/4. Deep Dive/Data and Generators.md"
TIMEOUT = 1800
FAIL = re.compile(r"^FAIL (\S+): (.*): (-?\d+) ~= (-?\d+)$")

PINS = [
    {"file": ".tools/tests/icon_search_test.lua", "pattern": r"eq\(tagged, (\d+)",
     "what": "tagged icons", "msg": "visual catalog coverage"},
    {"file": ".tools/tests/icon_search_test.lua", "pattern": r"eq\(named, (\d+)",
     "what": "named icons", "msg": "picker icon catalog"},
    {"file": ".tools/tests/data_test.lua", "pattern": r"eq\(#F, (\d+)\)",
     "what": "reputation factions", "msg": "eq"},
    {"file": ".tools/tests/recipes_data_test.lua", "pattern": r"eq\(bound, (\d+)",
     "what": "bop recipes", "msg": "bop rows"},
    {"file": ".tools/tests/recipes_data_test.lua", "pattern": r"eq\(farmed, (\d+)",
     "what": "bound materials", "msg": "bound materials"},
    {"file": DOC, "pattern": r"marks the (\d+) rows", "what": "bop recipes", "source": "bop"},
    {"file": DOC, "pattern": r"gives (\d+) rows", "what": "recipes", "source": "recipes"},
    {"file": DOC, "pattern": r"visual search terms for ([\d,]+) icon IDs",
     "what": "tagged icons", "source": "tagged"},
    {"file": DOC, "pattern": r"filenames for ([\d,]+) icon IDs",
     "what": "named icons", "source": "named"},
    {"file": DOC, "pattern": r"\| Retail [\d.]+ \|[^|]*\|[^|]*\|[^|]*\| (\d+) \|",
     "what": "retail icons", "source": "retail icons"},
    {"file": DOC, "pattern": r"\| Forever [\d.]+ \|[^|]*\|[^|]*\|[^|]*\| (\d+) \|",
     "what": "forever icons", "source": "forever icons"},
]


def count(path, pattern):
    return len(re.findall(pattern, (paths.REPO / path).read_text(), re.M))


def packed(path, key):
    return len(iconpack.read(paths.REPO / path).get(key, {}))


COUNTERS = {
    "recipes": lambda: count("Features/CraftDemand/Data/Recipes.lua", r"^        \{"),
    "bop": lambda: count("Features/CraftDemand/Data/Recipes.lua", r"^        \{.*, bop = true \},$"),
    "named": lambda: packed("Data/Icons/IconNames.lua", "names"),
    "tagged": lambda: packed("Data/Icons/IconVisualTags.lua", "tags"),
    "retail icons": lambda: packed("Data/Icons/IconDisplayNamesRetail.lua", "display"),
    "forever icons": lambda: packed("Data/Icons/IconDisplayNamesForever.lua", "display"),
}


def slug(text):
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


def pin_id(pin):
    return "pin-%s-%s" % (slug(pin["file"]), slug(pin["what"]))


def add_item(group, pin, old, new):
    group.item(id=pin_id(pin), group=group.name, kind="research", subject="Count pin",
               question="%s: the pinned %s count is %s, the data now holds %s" %
               (pin["file"], pin["what"], old, new),
               ids=[], tried=[],
               hint="Check the new count against the source, then update the pin in %s" % pin["file"])


def pinned(line):
    m = FAIL.match(line)
    if not m:
        return None
    path, msg, _, want = m.groups()
    for pin in PINS:
        if pin["file"] != path or "source" in pin or pin["msg"] != msg:
            continue
        found = re.search(pin["pattern"], (paths.REPO / path).read_text())
        if found and found.group(1) == want:
            return pin, want, m.group(3)
    return None


def doc_pins(group):
    for pin in PINS:
        if "source" not in pin:
            continue
        try:
            found = re.search(pin["pattern"], (paths.REPO / pin["file"]).read_text())
            new = COUNTERS[pin["source"]]()
        except OSError as e:
            group.check("count pin " + pin["what"], False, str(e))
            continue
        old = found.group(1).replace(",", "") if found else None
        if old != str(new):
            add_item(group, pin, old, new)


def run_checks(rep):
    group = rep.group("checks")
    code, out = runner.capture(["bash", "scripts/check.sh"], timeout=TIMEOUT)
    hits = 0
    for line in (out or "").splitlines():
        if not line.startswith("FAIL "):
            continue
        hit = pinned(line)
        if hit:
            hits += 1
            add_item(group, hit[0], hit[1], hit[2])
    tail = "\n".join((out or "").splitlines()[-40:])
    if hits:
        tail = ("check.sh failed; %d count pin(s) differ (see the Count pin items); "
                "update them and rerun before committing\n" % hits) + tail
    group.check("scripts/check.sh", code == 0, tail)
    doc_pins(group)


run = run_checks
