#!/usr/bin/env python3
"""Building and doodad placements that may carry a path the terrain does not show. Read only.

Usage: python3 -I scripts/terrain/buildings.py <community-listfile.csv> [--all] [--pieces <cells>]

Reads the WMO (MODF) and M2 (MDDF) placements of both continents' object tiles (fetched into the terrain cache) and
lists every placement whose footprint touches two regions that are not in contact, or lies between two pieces of one
region that unwalkable cells part inside the footprint. Every WMO is checked; an M2 only when its file name has one of
WORDS, because an M2 placement carries no size and its model file has to be fetched for it. Prints the candidates
whose name has one of WORDS as a table (zone, map position, model, regions, gap, height difference, hand link) and the
counts, with the cell of each side next to the gap; --all prints every candidate. --pieces keeps walkable pieces down to
that many fine cells as regions (the data drops those under 1500), to see what a bridge onto a small piece would join.
Nothing is written to the repository.
"""
import csv
import math
import struct
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import numpy as np

import audit
import extract
import links
import liquid
import regions
import terrain
import tools
from adt import CELL
from maps import CONTINENTS, Frame, Zones

WORDS = ("bridge", "tunnel", "ramp", "stair", "lift", "elevator", "gate")
PAD = 3
MIN_CELLS = 4
MAX_SIDE = 400
LEVEL = 20.0
EDGE = 32 * 1600 / 3
M2_BOX = 160


def object_tiles(folder, wdt):
    data = (folder / f"{wdt}.bin").read_bytes()
    ids = []
    for tag, o, _ in extract.chunks(data):
        if tag == "MAID":
            ids = [v for k in range(64 * 64) for v in struct.unpack_from("<4x I", data, o + k * 32) if v]
    return ids


def read(folder, ids):
    """(kind, file id, position, scale, box or None) of every placement, each once."""
    seen, out = set(), []
    for i in ids:
        data = (folder / f"{i}.bin").read_bytes()
        for tag, o, size in extract.chunks(data):
            if tag == "MODF":
                for k in range(0, size, 64):
                    name, unique, px, py, pz, _, yaw, _, x0, y0, z0, x1, y1, z1, flags, _, _, scale = struct.unpack_from(
                        "<2I3f3f6f4H", data, o + k)
                    if ("wmo", unique) not in seen:
                        seen.add(("wmo", unique))
                        out.append(("wmo", name, (px, py, pz), 1.0, (x0, z0, x1, z1, y0, y1)))
            if tag == "MDDF":
                for k in range(0, size, 36):
                    name, unique, px, py, pz, _, yaw, _, scale, flags = struct.unpack_from("<2I3f3f2H", data, o + k)
                    if ("m2", unique) not in seen:
                        seen.add(("m2", unique))
                        out.append(("m2", name, (px, py, pz), scale / 1024, None))
    return out


def names_of(listfile, wanted):
    out = {}
    with open(listfile, newline="", encoding="utf-8") as f:
        for row in csv.reader(f, delimiter=";"):
            if len(row) >= 2 and row[0].isdigit() and int(row[0]) in wanted:
                out[int(row[0])] = row[1]
    return out


def model_reach(path):
    """How far the M2's own bounding box reaches from its origin on the ground plane, or None."""
    data = path.read_bytes()
    at = data.find(b"MD20")
    if at < 0 or len(data) < at + M2_BOX + 24:
        return None
    x0, y0, _, x1, y1, _ = struct.unpack_from("<6f", data, at + M2_BOX)
    return max(math.hypot(x, y) for x in (x0, x1) for y in (y0, y1))


def grow(mask, inside):
    out = mask.copy()
    out[1:, :] |= mask[:-1, :]
    out[:-1, :] |= mask[1:, :]
    out[:, 1:] |= mask[:, :-1]
    out[:, :-1] |= mask[:, 1:]
    out[1:, 1:] |= mask[:-1, :-1]
    out[:-1, :-1] |= mask[1:, 1:]
    out[1:, :-1] |= mask[:-1, 1:]
    out[:-1, 1:] |= mask[1:, :-1]
    return out & inside


def gap(a, b, free):
    """Fewest cells off both masks between them (0 when they touch), and the cells of each next to the crossing."""
    reach, steps = a.copy(), 0
    while True:
        spread = grow(reach, free | b)
        hit = spread & b
        if hit.any():
            back = hit.copy()
            for _ in range(steps + 1):
                back = grow(back, free | a)
            return steps, back & a, hit
        if (spread == reach).all():
            return None, None, None
        reach, steps = spread, steps + 1


def pieces(mask):
    out, left = [], mask.copy()
    while left.any():
        seed = np.zeros_like(left)
        seed[tuple(np.argwhere(left)[0])] = True
        while True:
            spread = grow(seed, left)
            if (spread == seed).all():
                break
            seed = spread
        out.append(seed)
        left &= ~seed
    return sorted(out, key=lambda m: -int(m.sum()))


def judge(lab, heights, r0, c0, r1, c1):
    """(region a, region b, gap cells, height difference, the cell of each next to the gap) of the window's two largest parted pieces."""
    window = lab[r0:r1, c0:c1]
    ids, counts = np.unique(window[window > 0], return_counts=True)
    ids = [int(i) for i, n in sorted(zip(ids, counts), key=lambda t: -t[1]) if n >= MIN_CELLS]
    if not ids:
        return None
    if len(ids) >= 2:
        a, b = window == ids[0], window == ids[1]
        names = (ids[0], ids[1])
    else:
        parts = [p for p in pieces(window == ids[0]) if p.sum() >= MIN_CELLS]
        if len(parts) < 2:
            return None
        a, b = parts[0], parts[1]
        names = (ids[0], ids[0])
    steps, near_a, near_b = gap(a, b, window == 0)
    if not steps:
        return None
    high = heights[r0:r1, c0:c1]
    ends = []
    for near, other in ((near_a, near_b), (near_b, near_a)):
        cells, centre = np.argwhere(near), np.argwhere(other).mean(0)
        r, c = cells[((cells - centre) ** 2).sum(1).argmin()]
        ends.append((int(r) + r0, int(c) + c0))
    return names[0], names[1], steps, float(abs(np.nanmedian(high[near_a]) - np.nanmedian(high[near_b]))), ends


def continent(build, cx, grid, zones, lava, ui, spec, listfile, live):
    g, _ = terrain.grid_of(build, cx, ui, spec)
    frame = Frame(tuple(int(v) for v in g["origin"]), g["inner"].shape, ui)
    with tempfile.TemporaryDirectory(dir=tools.CACHE / build) as tmp:
        lab, region_zone, _, _ = regions.build(g, zones, frame, grid, Path(tmp), lava, links.ends(zones, ui, frame), links.decks(zones, ui, frame))
    hand = links.resolve(zones, ui, frame, lab, region_zone)
    tiles = tools.CACHE / build / "tiles" / str(spec["instance"])
    objects = tools.CACHE / build / "objects" / str(spec["instance"])
    ids = object_tiles(tiles, spec["wdt"])
    extract.fetch(cx, tools.storage(), objects, ids)
    found = read(objects, ids)
    names = names_of(listfile, {p[1] for p in found})
    models = tools.CACHE / build / "models"
    wanted = sorted({p[1] for p in found if p[0] == "m2" and any(w in names.get(p[1], "").lower() for w in WORDS)})
    extract.fetch(cx, tools.storage(), models, wanted)
    reach = {i: model_reach(models / f"{i}.bin") for i in wanted}
    out, checked, large = [], 0, 0
    for kind, name, pos, scale, box in found:
        if kind == "m2":
            if not reach.get(name):
                continue
            far = reach[name] * scale
            box = (pos[0] - far, pos[2] - far, pos[0] + far, pos[2] + far)
        r0, c0 = math.floor(box[1] / CELL) - frame.ty0 * 128 - PAD, math.floor(box[0] / CELL) - frame.tx0 * 128 - PAD
        r1, c1 = math.ceil(box[3] / CELL) - frame.ty0 * 128 + PAD, math.ceil(box[2] / CELL) - frame.tx0 * 128 + PAD
        r0, c0, r1, c1 = max(r0, 0), max(c0, 0), min(r1, frame.rows), min(c1, frame.cols)
        if r1 - r0 < 2 or c1 - c0 < 2:
            continue
        if max(r1 - r0, c1 - c0) > MAX_SIDE:
            large += 1
            continue
        checked += 1
        seen = judge(lab, g["inner"], r0, c0, r1, c1)
        if not seen:
            continue
        a, b, steps, rise, ends = seen
        linked = any(({l["a"], l["b"]} == {a, b} and a != b) or any(r0 <= cell[0] < r1 and c0 <= cell[1] < c1
                     for cell in (l["cell_a"], l["cell_b"])) for l in hand)
        x, y = EDGE - pos[0], EDGE - pos[2]
        zone = int(region_zone[a]) or int(region_zone[b])
        at = audit.percent(zones, zone, x, y) if zone in zones.bounds else (x, y)
        sides = [audit.percent(zones, zone, *frame.world(*cell)) if zone in zones.bounds else frame.world(*cell) for cell in ends]
        out.append({"kind": kind, "model": names.get(name, str(name)).rsplit("/", 1)[-1], "zone": zones.names.get(zone, str(zone)),
                    "at": at, "ends": sides, "cells": ends, "place": (name, pos, scale, box), "a": a, "b": b, "gap": steps * CELL, "rise": rise, "linked": linked,
                    "live": (live.get((spec["instance"], a), False), live.get((spec["instance"], b), False)),
                    "zones": (zones.names.get(int(region_zone[a]), "-"), zones.names.get(int(region_zone[b]), "-"))})
    return out, checked, large, len(found)


def main():
    args = [a for a in sys.argv[1:] if a != "--all"]
    if len(args) == 3 and args[1] == "--pieces":
        regions.MIN_REGION = int(args.pop())
        args.pop()
    if len(args) != 1:
        sys.exit(__doc__)
    build = tools.client_build()
    cx, grid = tools.extractor(), tools.gridtool()
    zones = Zones(*(tools.table(build, t) for t in tools.TABLES))
    lava = liquid.lava_types(tools.table(build, "LiquidType"))
    info, _ = audit.classify([], audit.gate_points(zones))
    live = {key: r["live"] for key, r in info.items()}
    rows, checked, large, total = [], 0, 0, 0
    for ui, spec in CONTINENTS.items():
        found, n, skipped, placed = continent(build, cx, grid, zones, lava, ui, spec, args[0], live)
        rows += found
        checked, large, total = checked + n, large + skipped, total + placed
    named = [r for r in rows if any(w in r["model"].lower() for w in WORDS)]
    level = [r for r in named if r["rise"] <= LEVEL]
    joins = [r for r in level if r["a"] != r["b"] and any(r["live"])]
    print(f"placements {total}, checked {checked}, larger than {MAX_SIDE} cells and skipped {large}")
    print(f"candidates {len(rows)}: two regions {sum(r['a'] != r['b'] for r in rows)}, one region parted {sum(r['a'] == r['b'] for r in rows)},"
          f" already at a hand link {sum(r['linked'] for r in rows)}")
    print(f"named {'/'.join(WORDS)}: {len(named)}, of them level within {LEVEL:.0f} yards {len(level)},"
          f" joining a connected region to another region {len(joins)}, at a hand link {sum(r['linked'] for r in named)}")
    print("\nkind\tzone\tat\tmodel\tregion a\tregion b\tgap yards\theight difference\thand link\tend a\tend b")
    for r in sorted(rows if "--all" in sys.argv else named, key=lambda r: (r["zone"], r["at"])):
        sides = [f"{r[k]} {r['zones'][i]} {'connected' if r['live'][i] else 'unreached'}" for i, k in enumerate("ab")]
        print(f"{r['kind']}\t{r['zone']}\t{r['at'][0]:.1f}, {r['at'][1]:.1f}\t{r['model']}\t{sides[0]}\t{sides[1]}\t"
              f"{r['gap']:.0f}\t{r['rise']:.0f}\t{'yes' if r['linked'] else 'no'}\t"
              + "\t".join(f"{x:.2f}, {y:.2f}" for x, y in r["ends"]))


if __name__ == "__main__":
    main()
