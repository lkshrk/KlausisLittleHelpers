#!/usr/bin/env python3
"""Usage: scripts/terrain/terrain.py [--report]

Writes Data/Terrain.lua from the installed WoW Forever client (WOW_DIR, default as scripts/sync.sh):
walkable regions, portals, hand links and walking distances for Kalimdor and the Eastern Kingdoms.
Tools, tiles and tables are cached under ~/.cache/klh/terrain/. --report also prints the comparison
with Data/ZoneGates.lua as Markdown.
"""
import sys
import tempfile
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import numpy as np

import adt
import extract
import links
import output
import paths
import regions
import report
import tools
from maps import CONTINENTS, Frame, Zones

ROOT = Path(__file__).resolve().parents[2]


def grid_of(build, cx, ui, spec):
    folder = tools.CACHE / build / "tiles" / str(spec["instance"])
    cache = tools.CACHE / build / f"grid-{spec['instance']}-{tools.source_hash('adt.py', 'extract.py')}.npz"
    found, fetched = extract.tiles(cx, tools.storage(), folder, spec["wdt"])
    if cache.exists() and not fetched:
        with np.load(cache) as z:
            return {k: z[k] for k in z.files}, len(found)
    g = adt.read(found, folder)
    np.savez(cache, **g)
    return g, len(found)


def continent(build, cx, grid, zones, ui, spec):
    started = time.time()
    g, count = grid_of(build, cx, ui, spec)
    frame = Frame(tuple(int(v) for v in g["origin"]), g["inner"].shape, ui)
    with tempfile.TemporaryDirectory(dir=tools.CACHE / build) as tmp:
        work = Path(tmp)
        lab, region_zone, walkable = regions.build(g, zones, frame, grid, work)
        found = regions.portals(lab)
        hand = links.resolve(zones, ui, frame, lab, region_zone)
        dist = paths.distances(grid, work, lab, frame, found, hand)
    data = {"frame": frame, "lab": lab, "zones": region_zone, "portals": found, "links": hand, "dist": dist}
    print(f"{spec['name']}: {count} tiles, {walkable:.0%} walkable, {lab.max()} regions, {len(found)} portals, "
          f"{len(hand)} links, {sum(len(d[1]) for d in dist.values())} distances, {time.time() - started:.0f} s",
          file=sys.stderr)
    return data


def main():
    args = sys.argv[1:]
    if args not in ([], ["--report"]):
        sys.exit(__doc__)
    build = tools.client_build()
    cx, grid = tools.extractor(), tools.gridtool()
    zones = Zones(*(tools.table(build, t) for t in tools.TABLES))
    result = {ui: continent(build, cx, grid, zones, ui, spec) for ui, spec in CONTINENTS.items()}
    target = ROOT / "Data" / "Terrain.lua"
    size = output.write(target, build, result)
    print(f"{target}: {size / 1024:.0f} KiB", file=sys.stderr)
    if args:
        print(report.markdown(ROOT / "Data" / "ZoneGates.lua", zones, result))


if __name__ == "__main__":
    main()
