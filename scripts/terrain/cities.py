#!/usr/bin/env python3
"""Data/Maps/Cities.lua: walking distances inside the three cities the terrain has no ground for.

Usage: python3 -I scripts/terrain/cities.py <QuestieDB_Forever.toc> [--report]

Each city is one building (WMO) placed on the Eastern Kingdoms. cityfloor.py turns its collision triangles into a
floor graph; the hubs are the city's gates of Data/ZoneGates.lua and quest spawns of QuestieDB, taken farthest first
until every quest spawn is within APART yards of walking from a hub. The file keeps the walk between every two hubs
and a grid of SIZE yards naming, per cell with floor, the hub nearest by walking and the walk to it.
--report also walks from every quest spawn and prints how far the runtime rule is from those walks.
docs/terrain-routing.md, Cities.
"""
import math
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import numpy as np

import audit
import cityfloor
from cityheights import HEIGHTS, PLACED
import rep_quests_readers as readers
import tools
from paths import DIGITS
from maps import CONTINENTS, Zones

ROOT = Path(__file__).resolve().parents[2]
GATE = re.compile(r"\{ a = (\d+), b = (\d+), mapID = (\d+), x = ([\d.]+), y = ([\d.]+), name = \"([^\"]+)\"")
APART = 40
INNER = 1.15
BASE = 1.3
SPEED = 7
SIZE = 10
UNIT = 2
RINGS = 2
STOREY = 30
COLS = 1024
STEPS = ((0, 1), (1, 1), (1, 0), (1, -1))
FLIP = 4
UNDERCITY_RIDE = 82
UNDERCITY_LIFTS = [(188.672, 1595.34), (240.787, 1543.96), (291.568, 1596.0)]
CITIES = {
    1453: {"name": "Stormwind City", "file": 7962574, "upper": True},
    1455: {"name": "Ironforge", "file": 7801267, "upper": True},
    1458: {"name": "Undercity", "file": 7675285,
           "lifts": [(x, y, 14.64 - 55.5, 14.64 + 41.0, UNDERCITY_RIDE) for x, y in UNDERCITY_LIFTS]},
}


def gates(zones, city):
    """(name, world x, world y) of the city's gates in Data/ZoneGates.lua, in file order."""
    found = [(name, *zones.world(int(ui), float(x), float(y)))
             for a, b, ui, x, y, name in GATE.findall((ROOT / "Data" / "ZoneGates.lua").read_text(encoding="ascii"))
             if city in (int(a), int(b))]
    if not found:
        raise SystemExit(f"no gate of {city} in Data/ZoneGates.lua")
    return found


def spots(floor, city, points, upper):
    """Floor cell -> names of the quest spawns standing on it, the spawns the floor does not reach, and per cell the
    points QuestieDB gives for it, and the spawns standing above the lowest floor at their spot."""
    found, off, where, moved = {}, [], {}, []
    for p in points:
        if p[1] == city:
            placed = (p[4], p[5]) in PLACED
            near = PLACED[p[4], p[5]] if placed else min(HEIGHTS.get((p[4], p[5]), ()), key=lambda s: math.dist(s[:2], p[2:4]), default=None)
            at = near[:2] if placed else p[2:4]
            cell = floor.snap(*at, STOREY if upper else None, near[2] if near else None)
            if cell is None:
                off.append(p[6])
            else:
                found.setdefault(cell, set()).add(p[6])
                where.setdefault(cell, []).append((p[2], p[3], p[6], placed))
                if abs(floor.height[cell] - floor.height[floor.snap(p[2], p[3])]) > cityfloor.FIT:
                    moved.append(p[6])
    return found, sorted(set(off)), where, sorted(set(moved))


def hubs(floor, entrances, cells):
    """[(cell, walks from it)], the gates first, then the quest spawn farthest from every hub so far."""
    out = [(c, floor.walks(c)) for c in entrances]
    while True:
        far = max(cells, key=lambda c: (min(w[c] for _, w in out), -c))
        if min(w[far] for _, w in out) < APART:
            return out
        out.append((far, floor.walks(far)))


class Grid:
    """Per SIZE-yard cell with floor: the hub nearest by walking, the yards to it and the neighbours walked to.

    A cell whose floors span more than STOREY yards holds two layers: the upper one (floor within STOREY of the
    cell's highest) and the lower one (the rest); any other cell is one lower layer. A point over two layers stands
    on the city's usual one (`upper`) unless it is within FLIP yards of a `flip` point: a hub or a quest spawn whose
    sourced height puts it on the other layer; a one-layer cell under the map point of a PLACED spawn takes that
    spawn's hub and walk. A layer is the largest connected piece
    of its floor in the cell; it stands at that piece's cell nearest the middle, or at its quest spot nearest a hub,
    and walks to a neighbour's layer when a floor step joins the two pieces (of two such, the nearer in height). A wall
    between two layers less than a storey apart can be drawn through at a price: `sheer` lists the closed steps that
    drop or climb more than STOREY instead, `across` those whose other side is the neighbour's other layer, each as
    ((row * COLS + column) * 2 + layer) * 4 + step.
    """

    def __init__(self, floor, found, spots, upper, where):
        m = floor.main
        self.upper = upper
        self.x0 = math.floor(floor.x[m].min() / SIZE) * SIZE
        self.y0 = math.floor(floor.y[m].min() / SIZE) * SIZE
        col = ((floor.x[m] - self.x0) // SIZE).astype(int)
        row = ((floor.y[m] - self.y0) // SIZE).astype(int)
        key = row * 100000 + col
        highest = np.full(key.max() + 1, -np.inf)
        np.maximum.at(highest, key, floor.height[m])
        lowest = np.full(key.max() + 1, np.inf)
        np.minimum.at(lowest, key, floor.height[m])
        self.split = {int(k): float(highest[k]) - STOREY for k in np.unique(key) if highest[k] - lowest[k] > STOREY}
        layer = np.array([1 if floor.height[c] > self.split.get(int(k), np.inf) else 0 for c, k in zip(m, key)])
        key = key * 2 + layer
        piece = self._pieces(floor, m, key)
        off = np.hypot(floor.x[m] - self.x0 - (col + 0.5) * SIZE, floor.y[m] - self.y0 - (row + 0.5) * SIZE)
        off[~piece] = np.inf
        nearest = np.full(key.max() + 1, np.inf)
        np.minimum.at(nearest, key, off)
        keep = off <= nearest[key] + cityfloor.LOWEST
        order = np.lexsort((off, np.round(floor.height[m]), key))
        order = order[keep[order]]
        first = order[np.unique(key[order], return_index=True)[1]]
        walks = np.stack([w[m[first]] for _, w in found])
        self.hubs = [(floor.x[c], floor.y[c]) for c, _ in found]
        at = {(int(r), int(c), int(l)): i for i, (r, c, l) in enumerate(zip(row[first], col[first], layer[first]))}
        self.cells = {k: (int(walks[:, i].argmin()), self._yards(walks[:, i].min())) for k, i in at.items()}
        height = floor.height[m[first]]
        joined = self._joined(floor, m, key, piece)
        self.open, self.sheer, self.across = {}, [], []
        for (r, c, l), i in sorted(at.items()):
            states = 0
            for digit, (dr, dc) in enumerate(STEPS):
                best, near = None, None
                for to in (0, 1):
                    j = at.get((r + dr, c + dc, to))
                    rise = abs(height[i] - height[j]) if j is not None else np.inf
                    if j is not None and (near is None or rise < near[0]):
                        near = (rise, to)
                    if j is not None and (int(key[first[i]]), int(key[first[j]])) in joined and (best is None or rise < best[0]):
                        best = (rise, to + 1)
                if best:
                    states += best[1] * 3 ** digit
                elif near and near[0] > STOREY:
                    self.sheer.append(((r * COLS + c) * 2 + l) * 4 + digit)
                elif near and near[1] != l:
                    self.across.append(((r * COLS + c) * 2 + l) * 4 + digit)
            self.open[(r, c, l)] = states
        taken = {}
        for cell in spots:
            at_cell = self.layer_of(floor, cell)
            hub = min(range(len(found)), key=lambda i: found[i][1][cell])
            if at_cell not in taken or found[hub][1][cell] < taken[at_cell]:
                taken[at_cell] = found[hub][1][cell]
                self.cells[at_cell] = (hub, self._yards(taken[at_cell]))
        for cell in spots:
            for q in where.get(cell, ()):
                r, c = self.point(q[:2])
                if q[3] and (r, c, 1) not in self.cells and (r, c, 0) in self.cells:
                    self.cells[r, c, 0] = self.cells[self.layer_of(floor, cell)]
        self.flip, usual = [], []
        for cell in spots:
            r, c, l = self.layer_of(floor, cell)
            if (r, c, 1) in self.cells:
                at_spot = [(floor.x[cell], floor.y[cell])] + [q[:2] for q in where.get(cell, ()) if (*self.point(q[:2]), 1) in self.cells]
                (self.flip if l != int(upper) else usual).extend(at_spot)
        self.clash = sum(1 for a in usual if any(math.dist(a, b) <= FLIP for b in self.flip))
        self.lifts = []
        for a, ends in sorted(floor.extra.items()):
            for b, yards in ends:
                if floor.height[a] > floor.height[b]:
                    self.lifts.append((*self.layer_of(floor, a), *self.layer_of(floor, b), yards))

    @staticmethod
    def _pieces(floor, m, key):
        """Per main floor cell, whether it is in the largest connected piece of floor of its grid cell and layer."""
        at = {int(c): k for k, c in enumerate(m)}
        part, sizes = [-1] * len(m), []
        for k in range(len(m)):
            if part[k] < 0:
                part[k], stack, size = len(sizes), [k], 0
                while stack:
                    a = stack.pop()
                    size += 1
                    for b in floor.to[floor.start[m[a]]:floor.start[m[a] + 1]]:
                        b = at.get(b, -1)
                        if b >= 0 and part[b] < 0 and key[b] == key[k]:
                            part[b] = len(sizes)
                            stack.append(b)
                sizes.append(size)
        best = {}
        for k, p in enumerate(part):
            if int(key[k]) not in best or sizes[p] > sizes[best[int(key[k])]]:
                best[int(key[k])] = p
        return np.array([best[int(key[k])] == p for k, p in enumerate(part)])

    @staticmethod
    def _joined(floor, m, key, piece):
        """The pairs of grid cell layers whose pieces a floor step joins."""
        at = {int(c): k for k, c in enumerate(m)}
        out = set()
        for a in np.nonzero(piece)[0].tolist():
            for b in floor.to[floor.start[m[a]]:floor.start[m[a] + 1]]:
                b = at.get(b, -1)
                if b >= 0 and piece[b] and key[b] != key[a]:
                    out.add((int(key[a]), int(key[b])))
        return out

    def point(self, xy):
        return int((xy[1] - self.y0) // SIZE), int((xy[0] - self.x0) // SIZE)

    def layer_of(self, floor, cell):
        row, col = int((floor.y[cell] - self.y0) // SIZE), int((floor.x[cell] - self.x0) // SIZE)
        return row, col, 1 if floor.height[cell] > self.split.get(row * 100000 + col, np.inf) else 0

    @staticmethod
    def _yards(yards):
        return min(len(DIGITS) - 1, int(round(yards / UNIT))) * UNIT

    def at(self, r, c, upper):
        return self.cells.get((r, c, 1 if upper and (r, c, 1) in self.cells else 0))

    def bind(self, wx, wy):
        """(hub, yards to it), as RC.Bind of Features/TurnInRoute/RouteCities.lua."""
        col, row = math.floor((wx - self.x0) / SIZE), math.floor((wy - self.y0) / SIZE)
        upper = self.upper != any(math.dist((wx, wy), f) <= FLIP for f in self.flip)
        for ring in range(RINGS + 1):
            best = None
            for r in range(row - ring, row + ring + 1):
                for c in range(col - ring, col + ring + 1):
                    at = self.at(r, c, upper)
                    if at and max(abs(r - row), abs(c - col)) == ring:
                        yards = at[1] + (math.dist((wx, wy), (self.x0 + (c + 0.5) * SIZE, self.y0 + (r + 0.5) * SIZE)) if ring else 0)
                        if best is None or yards < best[1]:
                            best = (at[0], yards)
            if best:
                return best
        hub = min(range(len(self.hubs)), key=lambda i: math.dist((wx, wy), self.hubs[i]))
        return hub, math.dist((wx, wy), self.hubs[hub]) * INNER

    def rows(self, layer):
        """{row: (first column, text)} of one layer, three characters a cell."""
        out = {}
        for r in sorted({r for r, _, l in self.cells if l == layer}):
            cols = sorted(c for rr, c, l in self.cells if rr == r and l == layer)
            text = ""
            for c in range(cols[0], cols[-1] + 1):
                hub, yards = self.cells.get((r, c, layer), (-1, 0))
                text += DIGITS[hub + 1] + DIGITS[yards // UNIT] + DIGITS[self.open.get((r, c, layer), 0)]
            out[r] = (cols[0], text)
        return out


def estimate(found, grid, a, b):
    """The runtime rule of Features/TurnInRoute/RouteCities.lua for two world points."""
    line = math.dist(a, b)
    (ha, ya), (hb, yb) = grid.bind(*a), grid.bind(*b)
    walk = float(found[ha][1][found[hb][0]]) if ha != hb else 0.0
    return max(line, min(walk + ya + yb, max(walk - ya - yb, line * BASE)))


def report(spec, floor, found, named, grid):
    cells = sorted(named)
    at = {c: (floor.x[c], floor.y[c]) for c in cells + [found[0][0]]}
    rule, zone = [], []
    for i, a in enumerate(cells):
        walks = floor.walks(a)
        for b in cells[i + 1:]:
            line = math.dist(at[a], at[b])
            if line >= 50:
                rule.append(estimate(found, grid, at[a], at[b]) / walks[b] - 1)
                zone.append(line * BASE / walks[b] - 1)
    for label, e in (("hub rule", rule), ("line x 1.3", zone)):
        e.sort()
        print(f"{spec['name']} {label}: {len(e)} pairs, median {e[len(e) // 2] * 100:+.1f}%, "
              f"over 20% off {sum(abs(v) > 0.2 for v in e) / len(e) * 100:.1f}%, worst {e[0] * 100:+.0f}% {e[-1] * 100:+.0f}%", file=sys.stderr)
    gate_cell, walks = found[0]
    for c in cells:
        print(f"  {sorted(named[c])[0]}: gate walk {walks[c] / SPEED:.0f} s, rule {estimate(found, grid, at[gate_cell], at[c]) / SPEED:.0f} s, "
              f"line x 1.3 {math.dist(at[gate_cell], at[c]) * BASE / SPEED:.0f} s", file=sys.stderr)


def lua(zones, city, spec, floor, found, grid):
    instance = CONTINENTS[zones.continent[city]]["instance"]
    rows = [f"    [{city}] = {{",
            f"        name = \"{spec['name']}\", instance = {instance}, inner = {INNER}, base = {BASE},",
            "        hubs = {"]
    for i, (cell, _) in enumerate(found):
        wx, wy = floor.x[cell], floor.y[cell]
        if i < len(spec["gates"]):
            px, py = audit.percent(zones, city, wx, wy)
            rows.append(f"            {{ wx = {wx:.1f}, wy = {wy:.1f}, name = \"{spec['gates'][i]}\", x = {px / 100:.4f}, y = {py / 100:.4f}, entrance = true }},")
        else:
            rows.append(f"            {{ wx = {wx:.1f}, wy = {wy:.1f} }},")
    rows += ["        },", "        dist = {"]
    for i, (_, walks) in enumerate(found[:-1]):
        rows.append("            " + ", ".join(str(math.ceil(walks[c])) for c, _ in found[i + 1:]) + ",")
    lower, upper = grid.rows(0), grid.rows(1)
    last = max(lower)
    rows += ["        },", f"        grid = {{ size = {SIZE}, unit = {UNIT}, rings = {RINGS}, per = 3, x = {grid.x0}, y = {grid.y0}, stand = {2 if grid.upper else 1}, reach = {FLIP},",
             "            cols = { " + ", ".join(str(lower.get(r, (0, ""))[0]) for r in range(last + 1)) + " },", "            rows = {"]
    rows += [f"                [=[{lower.get(r, (0, ''))[1]}]=]," for r in range(last + 1)]
    rows += ["            },", "            upper = {", "                cols = { " + ", ".join(f"[{r + 1}] = {upper[r][0]}" for r in sorted(upper)) + " },",
             "                rows = {"]
    rows += [f"                    [{r + 1}] = [=[{upper[r][1]}]=]," for r in sorted(upper)]
    rows += ["                },", "            },",
             "            lifts = { " + ", ".join("{ " + ", ".join(str(v) for v in lift[:6]) + f", {math.ceil(lift[6])} }}" for lift in grid.lifts) + " },"]
    rows.append("            sheer = { " + ", ".join(map(str, grid.sheer)) + " },")
    rows.append("            across = { " + ", ".join(map(str, grid.across)) + " },")
    rows.append("            flip = { " + ", ".join(f"{v:.1f}" for f in grid.flip for v in f) + " },")
    return rows + ["        },", "    },"]


def build(cx, build_id, zones, points, city):
    spec = CITIES[city]
    floor = cityfloor.Floor(cx, build_id, CONTINENTS[zones.continent[city]], spec["file"], spec.get("lifts", ()))
    entrances = []
    for name, wx, wy in gates(zones, city):
        entrances.append(floor.snap(wx, wy))
        if entrances[-1] is None:
            raise SystemExit(f"{spec['name']}: {name} is not on the floor")
    spec["gates"] = [g[0] for g in gates(zones, city)]
    named, off, where, moved = spots(floor, city, points, spec.get("upper", False))
    found = hubs(floor, entrances, sorted(named))
    grid = Grid(floor, found, [c for c, _ in found] + sorted(named), spec.get("upper", False), where)
    print(f"{spec['name']}: {len(floor.main)} floor cells, {len(named)} quest spots, {len(found)} hubs, {len(grid.cells)} grid cells "
          f"({sum(1 for k in grid.cells if k[2])} upper), above the lowest floor: {', '.join(moved) or 'none'}, {len(grid.flip)} flip points, "
          f"{grid.clash} clashes, {len(grid.sheer)} sheer and {len(grid.across)} across steps, off the floor: {', '.join(off) or 'none'}", file=sys.stderr)
    return spec, floor, found, named, grid


def main():
    if len(sys.argv) not in (2, 3):
        sys.exit(__doc__)
    build_id = tools.client_build()
    cx = tools.extractor()
    zones = Zones(*(tools.table(build_id, t) for t in tools.TABLES))
    points, _ = audit.spawns(readers.Baked(sys.argv[1], ("Quest", "Npc", "Object")), zones)
    rows = ["local _, ns = ...", "if ns.IS_FOREVER == false then return end", "",
            f"-- Generated by scripts/terrain/cities.py from build {build_id} and QuestieDB; never edit by hand. docs/terrain-routing.md, Cities",
            "ns.Data = ns.Data or {}", "ns.Data.Cities = {"]
    for city in CITIES:
        made = build(cx, build_id, zones, points, city)
        if "--report" in sys.argv:
            report(made[0], *made[1:])
        rows += lua(zones, city, made[0], made[1], made[2], made[4])
    target = ROOT / "Data" / "Maps" / "Cities.lua"
    target.write_text("\n".join(rows + ["}"]) + "\n", encoding="ascii")
    print(f"{target}: {len(CITIES)} cities", file=sys.stderr)


if __name__ == "__main__":
    main()
