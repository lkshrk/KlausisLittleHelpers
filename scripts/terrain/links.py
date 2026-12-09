"""Hand links: lifts, bridges, tunnels and swims the terrain grid cannot see.

Each end is (zone uiMap id, x, y) in map fractions; cost is in yards, None for the straight distance.
Sources are the keys of docs/zone-gates.md; docs/terrain-routing.md lists why each link is needed.
"""
import math
import sys

import numpy as np

SNAP = 60


def link(name, kind, a, b, source, cost=None):
    return {"name": name, "kind": kind, "a": a, "b": b, "source": source, "cost": cost}


LINKS = [
    link("Talondeep Path", "tunnel", (1440, 0.4234, 0.7096), (1442, 0.7821, 0.4294), "CF 7"),
    link("Azshara road", "road", (1440, 0.9456, 0.4760), (1447, 0.1072, 0.7527), "CF 9"),
    link("Timbermaw Hold tunnel", "tunnel", (1448, 0.6497, 0.0836), (1450, 0.3577, 0.7220), "CF 11"),
    link("Timbermaw Hold tunnel", "tunnel", (1448, 0.6497, 0.0836), (1452, 0.2796, 0.3456), "CF 12"),
    link("Timbermaw Hold tunnel", "tunnel", (1450, 0.3577, 0.7220), (1452, 0.2796, 0.3456), "CF 61"),
    link("Orgrimmar front gate", "gate", (1411, 0.4554, 0.1228), (1454, 0.5249, 0.8440), "CF 13"),
    link("Orgrimmar west gate", "gate", (1454, 0.1800, 0.6043), (1413, 0.6388, 0.0), "CF 47"),
    link("Great Lift", "lift", (1413, 0.4415, 0.9123), (1441, 0.3192, 0.2422), "CF 54"),
    link("Thunder Bluff south lift", "lift", (1456, 0.3569, 0.6308), (1412, 0.3839, 0.4073), "CF 64"),
    link("Thunder Bluff north lift", "lift", (1456, 0.5117, 0.3154), (1412, 0.3954, 0.2909), "CF 66"),
    link("Thandol Span", "bridge", (1417, 0.4545, 0.8906), (1437, 0.5106, 0.1195), "CF 5"),
    link("Burning Steppes pass", "path", (1433, 0.4142, 0.0656), (1428, 0.7885, 0.8250), "CF 24"),
    link("Blackrock Mountain", "tunnel", (1427, 0.3481, 0.8374), (1428, 0.3183, 0.5044), "CF 29"),
    link("Badlands pass", "path", (1427, 0.7663, 0.5667), (1418, 0.0109, 0.6292), "CF 30"),
    link("South Gate Pass", "gate", (1432, 0.1961, 0.6281), (1426, 0.8613, 0.5116), "CF 32"),
    link("North Gate Pass", "gate", (1432, 0.1923, 0.1721), (1426, 0.8437, 0.3109), "CF 33"),
    link("Dun Algaz", "tunnel", (1432, 0.2557, 0.1047), (1437, 0.5397, 0.7033), "CF 35"),
    link("Duskwood bridge", "bridge", (1434, 0.4081, 0.0419), (1431, 0.4450, 0.8751), "CF 15"),
    link("Plaguelands path", "path", (1425, 0.2494, 0.4571), (1422, 0.6548, 0.8864), "CF 40"),
]


def resolve(zones, continent, frame, lab, region_zone):
    out = []
    for link in LINKS:
        if zones.continent.get(link["a"][0]) != continent:
            continue
        ends = [snap(zones, frame, lab, region_zone, *link[k]) for k in ("a", "b")]
        if None in ends:
            print(f"link {link['name']}: an end has no region within {SNAP} cells, skipped", file=sys.stderr)
            continue
        (ra, ca), (rb, cb) = ends
        if ra == rb:
            print(f"link {link['name']}: both ends in region {ra}, skipped", file=sys.stderr)
            continue
        straight = math.dist(frame.world(*ca), frame.world(*cb))
        cost = max(link["cost"] or 0, math.ceil(straight))
        out.append({"name": link["name"], "a": ra, "b": rb, "cell_a": ca, "cell_b": cb, "cost": cost})
    return out


def snap(zones, frame, lab, region_zone, ui, x, y):
    r, c = frame.cell(*zones.world(ui, x, y))
    r0, c0 = max(r - SNAP, 0), max(c - SNAP, 0)
    window = lab[r0:r + SNAP + 1, c0:c + SNAP + 1]
    ok = (window > 0) & (region_zone[window] == ui)
    if not ok.any():
        return None
    rr, cc = np.nonzero(ok)
    k = np.argmin((rr + r0 - r) ** 2 + (cc + c0 - c) ** 2)
    cell = (int(rr[k] + r0), int(cc[k] + c0))
    return int(lab[cell]), cell
