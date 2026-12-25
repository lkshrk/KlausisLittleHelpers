#!/usr/bin/env python3
"""Where QuestieDB's quest starters and finishers stand on Data/Maps/Terrain.lua. Read only.

Usage: python3 -I scripts/terrain/audit.py <QuestieDB_Forever.toc> [--cities]

Every spawn of an NPC or object that starts or ends a quest, on Kalimdor and the Eastern Kingdoms, is classified through
the runtime's own rules (lua5.1 runs scripts/terrain/audit.lua): on its zone's main connected region, on another connected
region, on a region nothing reaches, on no region, each of the last two with or without connected ground of its zone
within the rebinding reach; or in a city that keeps the zone rules. Prints one line per zone and every unreached region
that holds spawns. --cities prints the city maps only, with what the terrain has under each.
"""
import collections
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import rep_quests_readers as readers
import tools
from maps import CONTINENTS, Zones

ROOT = Path(__file__).resolve().parents[2]
CITIES = (1453, 1455, 1458, 1454, 1456, 1457)
STATES = ("main", "other", "dead+rebound", "none+rebound", "dead", "none", "city")


def spawns(db, zones):
    """(instance, zone map, x, y, kind, id, name) of every quest starter and finisher spawn on the two continents."""
    wanted = {"Npc": set(), "Object": set()}
    for qid in db.ids("Quest"):
        for field in (2, 3):
            slots = db.field("Quest", qid, field) or []
            if isinstance(slots, dict):
                slots = [slots.get(1), slots.get(2)]
            for kind, ids in zip(("Npc", "Object"), slots):
                wanted[kind].update(readers.as_list(ids))
    out, skipped = [], 0
    for kind, field in (("Npc", 7), ("Object", 4)):
        for id_ in sorted(wanted[kind]):
            found = db.field(kind, id_, field)
            if not isinstance(found, dict):
                continue
            name = db.row(kind, id_).get(1, "?")
            for area, coords in found.items():
                ui = zones.map_of_area.get(int(area))
                if ui not in zones.bounds or zones.continent.get(ui) not in CONTINENTS:
                    skipped += len(coords or [])
                    continue
                instance = CONTINENTS[zones.continent[ui]]["instance"]
                for pair in coords or []:
                    if isinstance(pair, list) and len(pair) >= 2 and pair[0] >= 0 and pair[1] >= 0:
                        x, y = zones.world(ui, pair[0] / 100, pair[1] / 100)
                        out.append((instance, ui, x, y, kind, id_, name))
                    else:
                        skipped += 1
    return out, skipped


def gate_points(zones):
    text = (ROOT / "Data" / "ZoneGates.lua").read_text(encoding="ascii")
    out = []
    for line in text.splitlines():
        reader = readers.LuaReader(line.strip().rstrip(","))
        try:
            g = reader.value()
        except Exception:
            continue
        if isinstance(g, dict) and {"a", "b", "mapID", "x", "y"} <= set(g) and g["mapID"] in zones.bounds:
            x, y = zones.world(g["mapID"], g["x"], g["y"])
            instance = CONTINENTS[zones.continent[g["mapID"]]]["instance"]
            out.append(f"{{ instance = {instance}, zones = {{ {g['a']}, {g['b']} }}, wx = {x:.1f}, wy = {y:.1f},"
                       f" river = {'true' if g.get('river') else 'false'} }}")
    return out


def classify(points, gates):
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "input.lua"
        rows = [f"{{ {p[0]}, {p[1]}, {p[2]:.1f}, {p[3]:.1f}, {i} }}" for i, p in enumerate(points)]
        path.write_text("return {\n gates = {\n" + ",\n".join(gates) + "\n },\n points = {\n" + ",\n".join(rows) + "\n },\n}\n")
        run = subprocess.run(["lua5.1", str(Path(__file__).with_name("audit.lua")), str(ROOT), str(path)],
                             check=True, capture_output=True, text=True)
    regions, states = {}, {}
    for line in run.stdout.splitlines():
        f = line.split("\t")
        if f[0] == "R":
            regions[int(f[1]), int(f[2])] = {"zone": int(f[3]), "cells": int(f[4]), "live": f[5] == "live",
                                             "x": float(f[6]), "y": float(f[7])}
        else:
            states[int(f[1])] = (f[2], int(f[3]), int(f[4]))
    return regions, states


def percent(zones, ui, x, y):
    x0, y0, x1, y1 = zones.bounds[ui]
    return (y1 - x) / (y1 - y0) * 100, (x1 - y) / (x1 - x0) * 100


def main():
    args = [a for a in sys.argv[1:] if a != "--cities"]
    if len(args) != 1:
        sys.exit(__doc__)
    build = tools.client_build()
    zones = Zones(*(tools.table(build, t) for t in tools.TABLES))
    db = readers.Baked(args[0], ("Quest", "Npc", "Object"))
    points, skipped = spawns(db, zones)
    regions, states = classify(points, gate_points(zones))
    per_zone = collections.defaultdict(collections.Counter)
    pieces = collections.defaultdict(list)
    under = collections.defaultdict(collections.Counter)
    for i, p in enumerate(points):
        state, raw, _ = states[i]
        per_zone[p[1]][state] += 1
        if raw:
            under[p[1]][raw, regions[p[0], raw]["live"]] += 1
        if state.startswith("dead"):
            pieces[p[0], raw].append((p, state))
    cities = "--cities" in sys.argv
    print(f"{len(points)} spawns of quest starters and finishers; {skipped} outside the two continents' zone maps")
    print("zone\tspawns\t" + "\t".join(STATES))
    total = collections.Counter()
    for ui in sorted(per_zone, key=lambda u: zones.names.get(u, str(u))):
        c = per_zone[ui]
        total.update(c)
        if not cities or ui in CITIES:
            print(f"{zones.names.get(ui, ui)}\t{sum(c.values())}\t" + "\t".join(str(c[s]) for s in STATES))
    print(f"all\t{sum(total.values())}\t" + "\t".join(str(total[s]) for s in STATES))
    if cities:
        print("\ncity\tspawns\tregion under them (cells, connected)")
        for ui in CITIES:
            for (region, live), n in sorted(under[ui].items()):
                instance = CONTINENTS[zones.continent[ui]]["instance"]
                r = regions[instance, region]
                print(f"{zones.names.get(ui, ui)}\t{n}\tregion {region} of {zones.names.get(r['zone'], r['zone'])}"
                      f" ({r['cells']} cells, {'connected' if live else 'not connected'})")
        return
    print("\nunreached regions with spawns\nzone\tat\tcoarse cells\tspawns\trebound\tplaces\tnames\tids")
    for (instance, region), found in sorted(pieces.items(), key=lambda kv: -len(kv[1])):
        r = regions[instance, region]
        ui = r["zone"] or found[0][0][1]
        px, py = percent(zones, ui, r["x"], r["y"])
        names = collections.Counter(p[6] for p, _ in found)
        rebound = sum(1 for _, s in found if s.endswith("rebound"))
        ids = sorted({(p[4], p[5]) for p, _ in found})
        print(f"{zones.names.get(ui, ui)}\t{px:.0f}, {py:.0f}\t{r['cells']}\t{len(found)}\t{rebound}\t{len(names)}\t"
              + "; ".join(n for n, _ in names.most_common(4)) + "\t" + ",".join(f"{k}:{i}" for k, i in ids))


if __name__ == "__main__":
    main()
