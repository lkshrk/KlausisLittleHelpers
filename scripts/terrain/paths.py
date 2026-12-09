"""Walking distances inside each region between its portals and link ends."""
import math
import subprocess

import numpy as np

from adt import CELL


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


def distances(grid, work, lab, frame, portals, links):
    seeds = nodes(frame, portals, links)
    raw = np.array([(region, cell[0], cell[1]) for region, cell, _, _ in seeds], np.int32)
    sp, lp, op = work / "seeds.i32", work / "lab.i32", work / "dist.txt"
    raw.tofile(sp)
    lab.astype(np.int32).tofile(lp)
    nr, nc = lab.shape
    subprocess.run([str(grid), "dist", str(nr), str(nc), str(lp), str(sp), str(len(seeds)), str(op)],
                   check=True, capture_output=True)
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
