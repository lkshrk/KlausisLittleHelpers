"""Walkable cells, regions per zone, and the portals where two regions touch."""
import subprocess
import sys

import numpy as np

from adt import CELL

MAX_SLOPE = 50.0
STEP_SLOPE = 55.0
STEP_CELLS = 1
MIN_REGION = 1500
KEEP_REACH = 2
MIN_KEPT = 100
SWIM_DEPTH = 2.0
DEEP_WATER = 60.0
STRETCH_GAP = 4
MAX_STRETCH = 96
NO_AREA = 1 << 30
MAP_MARGIN = 0.08


def slope(outer, inner):
    a, b, c, d = outer[:-1, :-1], outer[:-1, 1:], outer[1:, :-1], outer[1:, 1:]
    h = CELL / 2
    worst = np.zeros(inner.shape, np.float32)
    corners = ((a, -h, -h), (b, h, -h), (d, h, h), (c, -h, h))
    for k in range(4):
        z1, x1, y1 = corners[k]
        z2, x2, y2 = corners[(k + 1) % 4]
        ux, uy, uz = x1, y1, z1 - inner
        vx, vy, vz = x2, y2, z2 - inner
        nx = uy * vz - uz * vy
        ny = uz * vx - ux * vz
        nz = ux * vy - uy * vx
        with np.errstate(invalid="ignore"):
            flat = np.minimum(np.abs(nz) / np.sqrt(nx * nx + ny * ny + nz * nz), 1)
            deg = np.degrees(np.arccos(flat))
        worst = np.fmax(worst, deg)
        worst[np.isnan(deg)] = np.nan
    return worst


def top_areas(area, parents):
    ids = np.unique(area)
    top = np.zeros(len(ids), np.int64)
    for i, a in enumerate(ids):
        a = int(a)
        for _ in range(10):
            if not parents.get(a):
                break
            a = parents[a]
        top[i] = a or NO_AREA
    return top[np.searchsorted(ids, area)]


def label(grid, key, work):
    nr, nc = key.shape
    kp, lp = work / "key.i32", work / "lab.i32"
    key.astype(np.int32).tofile(kp)
    subprocess.run([str(grid), "label", str(nr), str(nc), str(kp), str(lp)], check=True, capture_output=True)
    return np.fromfile(lp, np.int32).reshape(nr, nc)


def contacts(lab):
    out = []
    for dr, dc in ((0, 1), (1, 0)):
        a = lab[:lab.shape[0] - dr, :lab.shape[1] - dc]
        b = lab[dr:, dc:]
        m = (a > 0) & (b > 0) & (a != b)
        r, c = np.nonzero(m)
        out.append(np.stack([a[m], b[m], r, c, r + dr, c + dc], 1))
    return np.concatenate(out).astype(np.int64)


def drop_small(lab, held=()):
    sizes = np.bincount(lab.ravel())
    keep = sizes >= MIN_REGION
    keep[list(held)] = True
    keep[0] = False
    remap = np.zeros(len(sizes), np.int64)
    remap[keep] = np.arange(1, int(keep.sum()) + 1)
    return remap[lab].astype(np.int32)


def on_map(zone, zones, frame):
    xs = np.array([frame.world(0, c)[0] for c in range(frame.cols)])
    ys = np.array([frame.world(r, 0)[1] for r in range(frame.rows)])
    inside = np.zeros(zone.shape, bool)
    anywhere = np.zeros(zone.shape, bool)
    for ui, (gx0, gy0, gx1, gy1) in zones.bounds.items():
        if zones.continent.get(ui) != frame.continent:
            continue
        rect = ((ys >= gx0) & (ys <= gx1))[:, None] & ((xs >= gy0) & (xs <= gy1))[None, :]
        mx, my = (gx1 - gx0) * MAP_MARGIN, (gy1 - gy0) * MAP_MARGIN
        near = ((ys >= gx0 - mx) & (ys <= gx1 + mx))[:, None] & ((xs >= gy0 - my) & (xs <= gy1 + my))[None, :]
        inside |= near & (zone == ui)
        anywhere |= rect
    return inside | (anywhere & (zone == 0))


def steps(walk, soft, area):
    """Barrier runs of at most STEP_CELLS cells, each under STEP_SLOPE, with walkable ground of one area at both ends."""
    out = np.zeros_like(walk)
    for grid, run, key, mark in ((walk, soft, area, out), (walk.T, soft.T, area.T, out.T)):
        n = grid.shape[1]
        for k in range(1, STEP_CELLS + 1):
            hit = grid[:, : n - k - 1] & grid[:, k + 1 :] & (key[:, : n - k - 1] == key[:, k + 1 :])
            for i in range(k):
                hit = hit & run[:, 1 + i : n - k + i]
            for i in range(k):
                mark[:, 1 + i : n - k + i] |= hit
    return out


def under(raw, zone, ends):
    """The pieces of MIN_KEPT cells or more the (zone, row, column) points stand on, or within KEEP_REACH cells of, in their zone."""
    out, sizes = set(), np.bincount(raw.ravel())
    for ui, r, c in ends:
        r0, c0 = max(r - KEEP_REACH, 0), max(c - KEEP_REACH, 0)
        window = raw[r0:r + KEEP_REACH + 1, c0:c + KEEP_REACH + 1]
        rr, cc = np.nonzero((sizes[window] >= MIN_KEPT) & (window > 0) & (zone[r0:r + KEEP_REACH + 1, c0:c + KEEP_REACH + 1] == ui))
        if len(rr):
            k = np.argmin((rr + r0 - r) ** 2 + (cc + c0 - c) ** 2)
            out.add(int(window[rr[k], cc[k]]))
    return out


def planks(shape, decks):
    """The cells of each deck: its straight line from end to end, one cell wide on both sides."""
    out = np.zeros(shape, bool)
    for (ra, ca), (rb, cb) in decks:
        n = max(abs(rb - ra), abs(cb - ca), 1)
        for k in range(n + 1):
            r, c = round(ra + (rb - ra) * k / n), round(ca + (cb - ca) * k / n)
            out[max(r - 1, 0):r + 2, max(c - 1, 0):c + 2] = True
    return out


def graft(raw, top, zone, walk, grafts):
    """Gives the piece under each (zone, row, column, other zone) the area of the other zone's ground it touches."""
    done = 0
    for ui, r, c, to in grafts:
        piece = raw == raw[r, c]
        if raw[r, c] == 0 or zone[r, c] != ui:
            print(f"graft at {r}, {c}: no piece of zone {ui} there, skipped", file=sys.stderr)
            continue
        rim = np.zeros_like(piece)
        rim[1:] |= piece[:-1]
        rim[:-1] |= piece[1:]
        rim[:, 1:] |= piece[:, :-1]
        rim[:, :-1] |= piece[:, 1:]
        areas = top[rim & walk & (zone == to)]
        if not len(areas):
            print(f"graft at {r}, {c}: touches no ground of zone {to}, skipped", file=sys.stderr)
            continue
        top[piece], zone[piece] = np.bincount(areas).argmax(), to
        done += 1
    return done


def build(g, zones, frame, grid, work, lava, ends=(), decks=(), grafts=()):
    top = top_areas(g["area"], zones.parents)
    uniq, inverse = np.unique(top, return_inverse=True)
    zone = np.array([zones.zone(a) for a in uniq])[inverse].reshape(top.shape)
    depth = np.nan_to_num(g["water"] - g["inner"], nan=0.0)
    burning = (depth > 0) & np.isin(g["liquid"], lava)
    angle = slope(g["outer"], g["inner"])
    ground = ~g["hole"] & on_map(zone, zones, frame) & (depth <= DEEP_WATER) & ~burning
    walk = (angle < MAX_SLOPE) & ground
    walk |= steps(walk, (angle < STEP_SLOPE) & ground & ~walk, top)
    deck = planks(walk.shape, decks)
    walk |= deck
    raw = label(grid, np.where(walk, top, 0), work)
    if graft(raw, top, zone, walk, grafts):
        raw = label(grid, np.where(walk, top, 0), work)
    lab = drop_small(raw, under(raw, zone, ends))
    region_zone = np.zeros(int(lab.max()) + 1, np.int64)
    region_zone[lab.ravel()] = zone.ravel()
    region_zone[0] = 0
    return lab, region_zone, walk.sum() / max(1, int((~np.isnan(g["inner"])).sum())), (depth > SWIM_DEPTH) & ~burning & ~deck


def stretches(points):
    cell = {}
    for i, (r, c) in enumerate(points):
        cell.setdefault((r // STRETCH_GAP, c // STRETCH_GAP), []).append(i)
    parent = list(range(len(points)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for (br, bc), members in cell.items():
        near = [j for dr in (-1, 0, 1) for dc in (-1, 0, 1) for j in cell.get((br + dr, bc + dc), ())]
        for i in members:
            ri, ci = points[i]
            for j in near:
                if j > i and abs(points[j][0] - ri) <= STRETCH_GAP and abs(points[j][1] - ci) <= STRETCH_GAP:
                    parent[find(i)] = find(j)
    groups = {}
    for i in range(len(points)):
        groups.setdefault(find(i), []).append(i)
    return list(groups.values())


def split(pts):
    whole = np.arange(len(pts))
    if len(pts) < 2:
        return [whole]
    centre = pts.mean(0)
    _, _, vt = np.linalg.svd(pts - centre, full_matrices=False)
    axis = vt[0] if vt[0][np.argmax(np.abs(vt[0]))] > 0 else -vt[0]
    t = (pts - centre) @ axis
    pieces = int(np.ceil((t.max() - t.min()) / MAX_STRETCH))
    if pieces <= 1:
        return [whole]
    part = np.minimum(((t - t.min()) / (t.max() - t.min()) * pieces).astype(int), pieces - 1)
    return [whole[part == k] for k in range(pieces) if (part == k).any()]


def portals(lab):
    e = contacts(lab)
    swap = e[:, 0] > e[:, 1]
    e[swap] = e[swap][:, [1, 0, 4, 5, 2, 3]]
    e = e[np.lexsort((e[:, 1], e[:, 0]))]
    keys = e[:, 0] * (1 << 32) + e[:, 1]
    bounds = np.flatnonzero(np.r_[True, keys[1:] != keys[:-1], True])
    out = []
    for s, t in zip(bounds[:-1], bounds[1:]):
        block = e[s:t]
        mids = (block[:, 2:4] + block[:, 4:6]) / 2.0
        for group in stretches([tuple(p) for p in (mids * 2).astype(np.int64) // 2]):
            group = np.array(group)
            for sub in split(mids[group]):
                piece = block[group[sub]]
                m = mids[group[sub]]
                pick = piece[np.argmin(((m - m.mean(0)) ** 2).sum(1))]
                out.append((int(pick[0]), int(pick[1]), (int(pick[2]), int(pick[3])), (int(pick[4]), int(pick[5]))))
    return out
