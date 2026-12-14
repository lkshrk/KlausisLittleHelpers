"""Walking distances inside each region between its nodes, each node's distance field and each portal's swim surcharge."""
import heapq
import math
import subprocess

import numpy as np

from adt import CELL

SWIM_EXTRA = 0.48
COARSE = 8
FIELD_BLOCK = 4
FIELD_UNIT = 3
DIGITS = [chr(c) for c in range(35, 127) if c not in (92, 93)]
MIN_SURCHARGE = 5


def nodes(frame, portals, links):
    out = []
    for i, (a, b, ca, cb) in enumerate(portals, 1):
        (xa, ya), (xb, yb) = frame.world(*ca), frame.world(*cb)
        point = ((xa + xb) / 2, (ya + yb) / 2)
        out.append((a, ca, i, point))
        out.append((b, cb, i, point))
    for j, link in enumerate(links, 1):
        for region, cell in ((link["a"], link["cell_a"]), (link["b"], link["cell_b"])):
            out.append((region, cell, -j, frame.world(*cell)))
    return out


def write(work, lab, swim, seeds):
    raw = np.array([(region, cell[0], cell[1]) for region, cell, _, _ in seeds], np.int32)
    raw.tofile(work / "seeds.i32")
    lab.astype(np.int32).tofile(work / "lab.i32")
    swim.astype(np.int32).tofile(work / "swim.i32")


def run(grid, work, lab, seeds, mode, target, *more):
    nr, nc = lab.shape
    subprocess.run([str(grid), mode, str(nr), str(nc), str(work / "lab.i32"), str(work / "swim.i32"), str(work / "seeds.i32"),
                    str(len(seeds)), str(target), *more], check=True, capture_output=True)


def distances(grid, work, lab, seeds):
    op = work / "dist.txt"
    run(grid, work, lab, seeds, "dist", op)
    by_region = {}
    for i, (region, _, ref, _) in enumerate(seeds):
        by_region.setdefault(region, []).append(i)
    pair = {}
    for line in op.read_text().splitlines():
        i, j, d = line.split()
        pair[int(i), int(j)] = float(d)
    out = {}
    for region, members in sorted(by_region.items()):
        if len(members) < 2:
            continue
        refs = [seeds[i][2] for i in members]
        values = []
        for a in range(len(members)):
            for b in range(a + 1, len(members)):
                i, j = members[a], members[b]
                d = pair[min(i, j), max(i, j)]
                if not math.isfinite(d):
                    raise SystemExit(f"region {region}: nodes {refs[a]} and {refs[b]} are not connected")
                straight = math.dist(seeds[i][3], seeds[j][3])
                values.append(math.ceil(max(d * CELL, straight)))
        out[region] = (refs, values)
    return out


def encode(values):
    """Two characters a value: a base 90 number in the printable characters but backslash and the closing bracket."""
    if values.max() >= len(DIGITS) ** 2:
        raise SystemExit(f"a field value of {values.max() * FIELD_UNIT} yards does not fit two characters")
    return "".join(DIGITS[v // len(DIGITS)] + DIGITS[v % len(DIGITS)] for v in values.tolist())


def fields(grid, work, lab, seeds):
    """Per region (first block row, first block column, refs, block runs of each row, one string per ref)."""
    op = work / "field.f32"
    run(grid, work, lab, seeds, "field", op, str(FIELD_BLOCK * COARSE))
    data = np.fromfile(op, np.float32)
    out, pos = {}, 0
    for region, _, ref, _ in seeds:
        r0, c0, h, w = (int(v) for v in data[pos:pos + 4])
        block = data[pos + 4:pos + 4 + h * w].reshape(h, w)
        pos += 4 + h * w
        mask = block >= 0
        entry = out.setdefault(region, (r0, c0, [], [np.flatnonzero(row).tolist() for row in mask], []))
        entry[2].append(ref)
        entry[4].append(encode(np.rint(block[mask] * CELL / FIELD_UNIT).astype(np.int64)))
    return dict(sorted(out.items()))


def shore(lab, swim, region, start):
    nr, nc = lab.shape
    best, queue = {start: 0.0}, [(0.0, start)]
    while queue:
        d, (r, c) = heapq.heappop(queue)
        if d > best[r, c]:
            continue
        if not swim[r, c]:
            return d * CELL
        for dr in (-1, 0, 1):
            for dc in (-1, 0, 1):
                y, x = r + dr, c + dc
                if not (dr or dc) or not (0 <= y < nr and 0 <= x < nc) or lab[y, x] != region:
                    continue
                if dr and dc and (lab[y, c] != region or lab[r, x] != region):
                    continue
                step = d + math.hypot(dr, dc)
                if step < best.get((y, x), math.inf):
                    best[y, x] = step
                    heapq.heappush(queue, (step, (y, x)))
    return 0.0


def surcharges(lab, swim, portals, links):
    out = {}
    for i, (a, b, ca, cb) in enumerate(portals, 1):
        sides = [round((shore(lab, swim, region, cell) + CELL / 2) * SWIM_EXTRA) for region, cell in ((a, ca), (b, cb))]
        if sum(sides) >= MIN_SURCHARGE:
            out[i] = sides
    wet = {}
    for link in links:
        for region, cell in ((link["a"], link["cell_a"]), (link["b"], link["cell_b"])):
            yards = shore(lab, swim, region, cell)
            if yards:
                wet[link["name"]] = max(wet.get(link["name"], 0), round(yards))
    return out, wet
