"""Walkable cells, regions per zone, and the portals where two regions touch."""
import subprocess

import numpy as np

from adt import CELL

MAX_SLOPE = 50.0
MIN_REGION = 1500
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
            deg = np.degrees(np.arccos(np.abs(nz) / np.sqrt(nx * nx + ny * ny + nz * nz)))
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


def drop_small(lab):
    sizes = np.bincount(lab.ravel())
    keep = sizes >= MIN_REGION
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


def build(g, zones, frame, grid, work):
    top = top_areas(g["area"], zones.parents)
    uniq, inverse = np.unique(top, return_inverse=True)
    zone = np.array([zones.zone(a) for a in uniq])[inverse].reshape(top.shape)
    walk = (slope(g["outer"], g["inner"]) < MAX_SLOPE) & ~g["hole"] & on_map(zone, zones, frame)
    lab = drop_small(label(grid, np.where(walk, top, 0), work))
    region_zone = np.zeros(int(lab.max()) + 1, np.int64)
    region_zone[lab.ravel()] = zone.ravel()
    region_zone[0] = 0
    return lab, region_zone, walk.sum() / max(1, int((~np.isnan(g["inner"])).sum()))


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
