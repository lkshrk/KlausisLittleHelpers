#!/usr/bin/env python3
"""Usage: scripts/terrain/terrain.py [--report]

Writes Data/Maps/Terrain.lua from the installed WoW Forever client (WOW_ROOT wins over WOW_DIR, which may be the root or a flavor folder; default as scripts/sync.sh):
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
import fixed
import links
import liquid
import output
import paths
import regions
import report
import roads
import tools
from maps import CONTINENTS, Frame, Zones

ROOT = Path(__file__).resolve().parents[2]


def grid_of(build, cx, ui, spec):
    folder = tools.CACHE / build / "tiles" / str(spec["instance"])
    cache = tools.CACHE / build / f"grid-{spec['instance']}-{tools.source_hash('adt.py', 'extract.py', 'liquid.py')}.npz"
    found, fetched = extract.tiles(cx, tools.storage(), folder, spec["wdt"])
    if cache.exists() and not fetched:
        with np.load(cache) as z:
            return {k: z[k] for k in z.files}, len(found)
    g = adt.read(found, folder)
    cache.parent.mkdir(parents=True, exist_ok=True)
    np.savez(cache, **g)
    return g, len(found)


def continent(build, cx, grid, zones, lava, taxi, ui, spec):
    started = time.time()
    g, count = grid_of(build, cx, ui, spec)
    frame = Frame(tuple(int(v) for v in g["origin"]), g["inner"].shape, ui)
    with tempfile.TemporaryDirectory(dir=tools.CACHE / build) as tmp:
        work = Path(tmp)
        lab, region_zone, walkable, swim = regions.build(g, zones, frame, grid, work, lava, links.ends(zones, ui, frame), links.decks(zones, ui, frame),
                                                       links.grafts(zones, ui, frame))
        found = regions.portals(lab)
        hand = links.resolve(zones, ui, frame, lab, region_zone)
        places = fixed.points(ROOT, taxi, spec["instance"])
        seeds = paths.nodes(frame, found, hand) + fixed.seeds(frame, lab, places, len(found))
        paths.write(work, lab, swim, seeds)
        dist, field = paths.distances(grid, work, lab, seeds), paths.fields(grid, work, lab, seeds)
        swum, wet = paths.surcharges(lab, swim, found, hand)
    for name, yards in wet.items():
        print(f"link {name}: an end stands {yards} yards from dry ground", file=sys.stderr)
    road = roads.mask(build, cx, spec, (frame.tx0, frame.ty0), lab.shape)
    data = {"frame": frame, "lab": lab, "zones": region_zone, "portals": found, "links": hand, "dist": dist, "swim": swum, "wet": swim,
            "fixed": places, "field": field, "road": road}
    print(f"{spec['name']}: {count} tiles, {walkable:.0%} walkable, {lab.max()} regions, {len(found)} portals, "
          f"{len(hand)} links, {sum(len(d[1]) for d in dist.values())} distances, {len(swum)} swims, {int(road.sum())} road cells, {time.time() - started:.0f} s",
          file=sys.stderr)
    return data


def main():
    args = sys.argv[1:]
    if args not in ([], ["--report"]):
        sys.exit(__doc__)
    build = tools.client_build()
    cx, grid = tools.extractor(), tools.gridtool()
    zones = Zones(*(tools.table(build, t) for t in tools.TABLES))
    lava = liquid.lava_types(tools.table(build, "LiquidType"))
    taxi = tools.table(build, "TaxiNodes")
    result = {ui: continent(build, cx, grid, zones, lava, taxi, ui, spec) for ui, spec in CONTINENTS.items()}
    target = ROOT / "Data" / "Maps" / "Terrain.lua"
    size = output.write(target, build, result)
    print(f"{target}: {size / 1024:.0f} KiB", file=sys.stderr)
    if args:
        print(report.markdown(ROOT / "Data" / "ZoneGates.lua", zones, result))


if __name__ == "__main__":
    main()
