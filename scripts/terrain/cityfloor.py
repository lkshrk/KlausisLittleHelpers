"""The walkable floor of a city building (WMO) as a graph of one-yard cells, and the walks over it.

Floor: collision triangles under the walkable slope, whichever way they face. A floor cell with a steep triangle
between HEAD yards above it is a wall and is dropped. Two cells are joined when they touch (corners too) and their
heights differ by at most STEP. A lift (a moving object, not in the model) joins the two landings nearest its
shaft at the given heights for the given yards. Measured against the city's own geometry in docs/terrain-routing.md, Cities.
"""
import heapq

import numpy as np

import buildings
import extract
import tools
import wmo

CELL = 1.0
STEP = 1.2
HEAD = (0.7, 2.2)
LAYER = 0.5
SPACING = 0.45
BIAS = 1 << 20
SNAP = 15.0
LOWEST = 1.5
SPREAD = 4.0
FIT = 10.0
LANDING = 3.0
ROOM = 1000


def _code(x, y, z):
    return ((x + BIAS) << 42) | ((y + BIAS) << 21) | (z + BIAS)


def _cells(points, sizes):
    k = np.floor(points / sizes).astype(np.int64)
    return _code(k[:, 0], k[:, 1], k[:, 2])


def placement(cx, build, spec, file_id):
    tiles = tools.CACHE / build / "tiles" / str(spec["instance"])
    objects = tools.CACHE / build / "objects" / str(spec["instance"])
    ids = buildings.object_tiles(tiles, spec["wdt"])
    extract.fetch(cx, tools.storage(), objects, ids)
    for kind, found, position, rotation, scale, _ in wmo.placements(objects, ids):
        if kind == "wmo" and found == file_id:
            return position, rotation, scale
    raise SystemExit(f"building {file_id} is not placed on this continent")


def _voxels(cx, build, spec, file_id):
    position, rotation, scale = placement(cx, build, spec, file_id)
    codes, sums, counts, walls = [], [], [], []
    for group in wmo.wmo_groups(cx, tools.CACHE / build / "models", file_id):
        placed = wmo.place(group, position, rotation, scale)
        level, steep = wmo.flat(placed)
        p = wmo.samples(placed[level], CELL * SPACING)
        if len(p):
            c, inv = np.unique(_cells(p, (CELL, CELL, CELL)), return_inverse=True)
            codes.append(c)
            sums.append(np.bincount(inv.ravel(), p[:, 2], len(c)))
            counts.append(np.bincount(inv.ravel(), minlength=len(c)))
        w = wmo.samples(placed[steep], SPACING)
        if len(w):
            walls.append(np.unique(_cells(w, (CELL, CELL, LAYER))))
    code, inv = np.unique(np.concatenate(codes), return_inverse=True)
    height = np.bincount(inv.ravel(), np.concatenate(sums), len(code)) / np.bincount(inv.ravel(), np.concatenate(counts), len(code))
    wall = np.unique(np.concatenate(walls)) if walls else np.zeros(0, np.int64)
    column = code >> 21 << 21
    low = np.floor((height + HEAD[0]) / LAYER).astype(np.int64)
    blocked = np.zeros(len(code), bool)
    for k in range(int(round((HEAD[1] - HEAD[0]) / LAYER))):
        blocked |= np.isin(column | (low + k + BIAS), wall)
    return code[~blocked], height[~blocked]


def _edges(code, height):
    src, dst, cost = [], [], []
    index = np.arange(len(code))
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            if not (dx or dy):
                continue
            for dz in (-2, -1, 0, 1, 2):
                want = code + (dx << 42) + (dy << 21) + dz
                at = np.minimum(np.searchsorted(code, want), len(code) - 1)
                hit = (code[at] == want) & (np.abs(height[at] - height) <= STEP)
                src.append(index[hit])
                dst.append(at[hit])
                cost.append(np.full(int(hit.sum()), CELL * (2 ** 0.5 if dx and dy else 1.0)))
    src, dst, cost = np.concatenate(src), np.concatenate(dst), np.concatenate(cost)
    order = np.argsort(src, kind="stable")
    start = np.searchsorted(src[order], np.arange(len(code) + 1))
    return start, dst[order], cost[order]


class Floor:
    def __init__(self, cx, build, spec, file_id, lifts=()):
        path = tools.CACHE / build / "cities" / f"{file_id}-{tools.source_hash('cityfloor.py', 'wmo.py')}.npz"
        if not path.exists():
            code, height = _voxels(cx, build, spec, file_id)
            start, to, cost = _edges(code, height)
            path.parent.mkdir(parents=True, exist_ok=True)
            np.savez(path, code=code, height=height, start=start, to=to, cost=cost)
        d = np.load(path)
        self.height = d["height"]
        self.x = ((d["code"] >> 42) - BIAS + 0.5) * CELL
        self.y = (((d["code"] >> 21) & (2 * BIAS - 1)) - BIAS + 0.5) * CELL
        self.start, self.to, self.cost = d["start"].tolist(), d["to"].tolist(), d["cost"].tolist()
        self.extra = {}
        for wx, wy, low, high, yards in lifts:
            a, b = self._landing(wx, wy, low), self._landing(wx, wy, high)
            yards += float(np.hypot(self.x[a] - self.x[b], self.y[a] - self.y[b]))
            self.extra.setdefault(a, []).append((b, yards))
            self.extra.setdefault(b, []).append((a, yards))
        self.main = self._largest()

    def _landing(self, wx, wy, height):
        level = np.nonzero(np.abs(self.height - height) < LANDING)[0]
        for cell in level[np.argsort((self.x[level] - wx) ** 2 + (self.y[level] - wy) ** 2)].tolist():
            if self._wide(cell):
                return cell
        raise SystemExit(f"no landing at height {height:.0f}")

    def _wide(self, cell):
        """Whether the cell's piece of floor has ROOM cells: the pit under a lift car is floor too."""
        seen, stack = {cell}, [cell]
        while stack and len(seen) < ROOM:
            a = stack.pop()
            for b in self.to[self.start[a]:self.start[a + 1]]:
                if b not in seen:
                    seen.add(b)
                    stack.append(b)
        return len(seen) >= ROOM

    def _largest(self):
        n = len(self.height)
        seen, best = bytearray(n), []
        for s in range(n):
            if seen[s]:
                continue
            seen[s] = 1
            stack, mine = [s], [s]
            while stack:
                a = stack.pop()
                for b in self.to[self.start[a]:self.start[a + 1]] + [e[0] for e in self.extra.get(a, ())]:
                    if not seen[b]:
                        seen[b] = 1
                        stack.append(b)
                        mine.append(b)
            if len(mine) > len(best):
                best = mine
        return np.array(sorted(best))

    def snap(self, wx, wy, storey=None, height=None):
        """The lowest cell of the main floor nearest the point, or None beyond SNAP yards.

        With `height` the floor nearest that height there, when one is within FIT yards of it; else with `storey` the
        lowest of the floor within that many yards of the highest one there.
        """
        m = self.main
        d = np.hypot(self.x[m] - wx, self.y[m] - wy)
        if d.min() > SNAP:
            return None
        near = np.nonzero(d <= d.min() + LOWEST)[0]
        over = np.nonzero(d <= max(SPREAD, d.min() + LOWEST))[0]
        off = np.abs(self.height[m][over] - height) if height is not None else np.array([np.inf])
        if off.min() <= FIT:
            fit = over[off <= off.min() + LOWEST]
            near = fit[d[fit] <= d[fit].min() + LOWEST]
        elif storey:
            top = over[self.height[m][over] > self.height[m][over].max() - storey]
            near = top[d[top] <= d[top].min() + LOWEST]
        return int(m[near[np.lexsort((d[near], np.round(self.height[m][near])))[0]]])

    def walks(self, source):
        dist = [float("inf")] * len(self.height)
        dist[source] = 0.0
        queue = [(0.0, source)]
        start, to, cost = self.start, self.to, self.cost
        while queue:
            da, a = heapq.heappop(queue)
            if da > dist[a]:
                continue
            for k in range(start[a], start[a + 1]):
                nd = da + cost[k]
                if nd < dist[to[k]]:
                    dist[to[k]] = nd
                    heapq.heappush(queue, (nd, to[k]))
            for b, yards in self.extra.get(a, ()):
                if da + yards < dist[b]:
                    dist[b] = da + yards
                    heapq.heappush(queue, (da + yards, b))
        return np.array(dist, np.float32)
