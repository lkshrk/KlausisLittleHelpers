#!/usr/bin/env python3
"""Where a placed model's walkable surface meets the ground: the two ends of a bridge or tunnel. Read only.

Usage: python3 -I scripts/terrain/models.py <community-listfile.csv> <zone uiMap> <x> <y> <radius> <word>

Takes every WMO and M2 placement within <radius> map percent of <x>, <y> (percent of the zone map) whose file name has
<word>, puts its collision triangles into the world with the placement's position, rotation and scale, and keeps the
ones under the walkable slope. Their surface is cut into voxels of one terrain cell by 2 yards of height; voxels next
to each other with at most 4 yards between them are one surface. A voxel is a ground contact when a region cell under
or beside it lies within 4 yards of its height. Prints, per surface, each group of contacts (voxels, map position,
height, regions), the places the surface meets ground that is no region ("off region"), and for every two contact
groups at least 12 yards apart the nearest pair of voxels with the steps between them over the surface: the ends a
links.model link or a links.DECKS entry takes. For a WMO it also prints how far the placed triangles' box is from the
box stored with the placement, as a check of the transform. Nothing is written to the repository.
"""
import math
import sys
import tempfile
from collections import deque
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import numpy as np

import audit
import buildings
import links
import liquid
import regions
import terrain
import tools
import wmo
from adt import CELL
from maps import CONTINENTS, Frame, Zones

LAYER = 2.0
REACH = 4.0
APART = 12.0
NEAR = [(dr, dc) for dr in (-1, 0, 1) for dc in (-1, 0, 1)]


class Ground:
    def __init__(self, build, cx, zones, ui):
        spec = CONTINENTS[ui]
        g, _ = terrain.grid_of(build, cx, ui, spec)
        self.frame = Frame(tuple(int(v) for v in g["origin"]), g["inner"].shape, ui)
        lava = liquid.lava_types(tools.table(build, "LiquidType"))
        with tempfile.TemporaryDirectory(dir=tools.CACHE / build) as tmp:
            self.lab = regions.build(g, zones, self.frame, tools.gridtool(), Path(tmp), lava,
                                     links.ends(zones, ui, self.frame), links.decks(zones, ui, self.frame))[0]
        self.high = g["inner"]
        self.tiles = tools.CACHE / build / "tiles" / str(spec["instance"])
        self.objects = tools.CACHE / build / "objects" / str(spec["instance"])
        self.wdt = spec["wdt"]

    def touch(self, v):
        """(yards off, region, row, column) of the region cell nearest in height under or beside the voxel."""
        best = None
        for dr, dc in NEAR:
            r, c = v[0] + dr, v[1] + dc
            if 0 <= r < self.frame.rows and 0 <= c < self.frame.cols and self.lab[r, c] > 0:
                off = abs(self.high[r, c] - (v[2] + 0.5) * LAYER)
                if off <= REACH and (best is None or off < best[0]):
                    best = (off, int(self.lab[r, c]), r, c)
        return best


def voxels(ground, triangles):
    out = {}
    level, _ = wmo.flat(triangles)
    for p in wmo.samples(triangles[level], CELL / 3):
        r, c = ground.frame.cell(p[0], p[1])
        if 0 <= r < ground.frame.rows and 0 <= c < ground.frame.cols:
            out.setdefault((r, c, int(math.floor(p[2] / LAYER))), []).append(p)
    return {v: np.mean(pts, 0) for v, pts in out.items()}


def around(vox, v):
    for dr, dc in NEAR:
        for dh in (-2, -1, 0, 1, 2):
            u = (v[0] + dr, v[1] + dc, v[2] + dh)
            if u != v and u in vox:
                yield u


def groups(vox, members, keep):
    seen, out = set(), []
    for v in members:
        if v in seen or not keep(v):
            continue
        seen.add(v)
        q, found = deque([v]), [v]
        while q:
            for u in around(vox, q.popleft()):
                if u not in seen and keep(u):
                    seen.add(u)
                    q.append(u)
                    found.append(u)
        out.append(found)
    return sorted(out, key=lambda f: -len(f))


def study(ground, zones, zone, vox):
    def at(p):
        return "%.2f, %.2f" % audit.percent(zones, zone, p[0], p[1])

    contact = {v: t for v, t in ((v, ground.touch(v)) for v in vox) if t}
    for n, members in enumerate(groups(vox, vox, lambda v: True)):
        if len(members) < 4:
            continue
        heights = [vox[v][2] for v in members]
        ends = groups(vox, members, lambda v: v in contact)[:5]
        print(f"  surface {n}: {len(members)} voxels, heights {min(heights):.0f} to {max(heights):.0f}, {len(ends)} ground contacts")
        for found in ends:
            mid = np.mean([vox[v] for v in found], 0)
            print(f"    contact: {len(found)} voxels at {at(mid)}, height {mid[2]:.0f}, regions {sorted({contact[v][1] for v in found})}")
        loose = [v for v in members if v not in contact and abs(ground.high[v[0], v[1]] - vox[v][2]) <= REACH / 2]
        for found in groups(vox, loose, lambda v: v in set(loose))[:3]:
            mid = np.mean([vox[v] for v in found], 0)
            print(f"    off region: {len(found)} voxels at {at(mid)}, height {mid[2]:.0f}, ground {ground.high[found[0][0], found[0][1]]:.0f}")
        for i, first in enumerate(ends):
            dist, src, q = {v: 0 for v in first}, {v: v for v in first}, deque(first)
            while q:
                a = q.popleft()
                for u in around(vox, a):
                    if u not in dist:
                        dist[u], src[u] = dist[a] + 1, src[a]
                        q.append(u)
            for j in range(i + 1, len(ends)):
                hit = [v for v in ends[j] if v in dist]
                if not hit:
                    continue
                b = min(hit, key=lambda v: dist[v])
                a = src[b]
                line = math.dist(vox[a][:2], vox[b][:2])
                if line >= APART:
                    ta, tb = contact[a], contact[b]
                    print(f"    crossing: {at(vox[a])} (height {vox[a][2]:.0f}, ground {ground.high[ta[2], ta[3]]:.0f}, region {ta[1]})"
                          f" to {at(vox[b])} (height {vox[b][2]:.0f}, ground {ground.high[tb[2], tb[3]]:.0f}, region {tb[1]}),"
                          f" {dist[b]} steps, {line:.0f} yards in a line")


def main():
    if len(sys.argv) != 7:
        sys.exit(__doc__)
    listfile, zone = sys.argv[1], int(sys.argv[2])
    x, y, radius, word = float(sys.argv[3]), float(sys.argv[4]), float(sys.argv[5]), sys.argv[6].lower()
    build = tools.client_build()
    cx = tools.extractor()
    zones = Zones(*(tools.table(build, t) for t in tools.TABLES))
    ground = Ground(build, cx, zones, zones.continent[zone])
    found = wmo.placements(ground.objects, buildings.object_tiles(ground.tiles, ground.wdt))
    names = buildings.names_of(listfile, {p[1] for p in found})
    models = tools.CACHE / build / "models"
    for kind, file_id, pos, rotation, scale, box in found:
        px, py = audit.percent(zones, zone, wmo.EDGE - pos[0], wmo.EDGE - pos[2])
        label = names.get(file_id, str(file_id)).rsplit("/", 1)[-1]
        if abs(px - x) > radius or abs(py - y) > radius or word not in label.lower():
            continue
        if kind == "wmo":
            parts = list(wmo.wmo_groups(cx, models, file_id))
            triangles, how = (np.concatenate(parts) if parts else np.zeros((0, 3, 3))), "building"
        else:
            triangles, solid = wmo.m2_triangles(cx, models, file_id)
            how = "doodad" if solid else "doodad without a collision mesh"
        placed = wmo.place(triangles, pos, rotation, scale)
        print(f"{label} ({how}) at {px:.2f}, {py:.2f}, height {pos[1]:.0f}, turned {rotation[1]:.0f}, scale {scale:.2f}, {len(placed)} triangles")
        if not len(placed):
            continue
        if box:
            p = placed.reshape(-1, 3)
            mine = (wmo.EDGE - p[:, 0].max(), p[:, 2].min(), wmo.EDGE - p[:, 1].max(), wmo.EDGE - p[:, 0].min(), p[:, 2].max(), wmo.EDGE - p[:, 1].min())
            print("  off the placed box by " + ", ".join(f"{a - b:.1f}" for a, b in zip(mine, box)) + " yards")
        study(ground, zones, zone, voxels(ground, placed))


if __name__ == "__main__":
    main()
