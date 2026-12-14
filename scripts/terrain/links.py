"""Hand links: lifts, bridges, tunnels and swims the terrain grid cannot see.

Each end is (zone uiMap id, x, y) in map fractions; cost is in yards, None for the straight distance.
Sources are the keys of docs/zone-gates.md; docs/terrain-routing.md lists why each link is needed.
"""
import math
import sys

import numpy as np

SNAP = 60
MAIN_SNAP = 120
MAIN_RATIO = 4


def link(name, kind, a, b, source, cost=None, exact=False):
    return {"name": name, "kind": kind, "a": a, "b": b, "source": source, "cost": cost, "exact": exact}


def model(name, a, b, file, source=None, kind="tunnel"):
    """A link whose ends are the walkable cells next to a placed model's gap, as scripts/terrain/buildings.py prints them."""
    label = f"model placement {file}"
    return link(name, kind, a, b, f"{source}; {label}" if source else label, exact=True)


CAVE = "md_cavetunnel01.wmo"
RIDE = 123
STONE = "feralasstonebridge01.wmo"

GRAFTS = [((1456, 0.3154, 0.6428), 1412, "the ground round the mesa at the foot of both Thunder Bluff lifts")]

DECKS = [
    ((1417, 0.2297, 0.5686), (1417, 0.2274, 0.5651), "redridgebridgebrick01.m2"),
    ((1434, 0.2726, 0.5886), (1434, 0.2759, 0.5867), "stranglechasmbridge.m2"),
    ((1421, 0.4975, 0.2894), (1421, 0.4965, 0.3013), "duskwoodchasmbridge.wmo"),
    ((1434, 0.2739, 0.6847), (1434, 0.2712, 0.6804), "stranglechasmbridge.m2"),
    ((1417, 0.4658, 0.8823), (1417, 0.4788, 0.8800), "ropebridge.wmo"),
    ((1439, 0.3845, 0.4251), (1439, 0.3833, 0.4221), "darkshorebridge03.wmo"),
    ((1439, 0.3744, 0.4289), (1439, 0.3745, 0.4251), "darkshorebridge01.wmo"),
]

LINKS = [
    link("Talondeep Path", "tunnel", (1440, 0.4234, 0.7096), (1442, 0.7821, 0.4294), "CF 7"),
    link("Azshara road", "road", (1440, 0.9456, 0.4760), (1447, 0.1072, 0.7527), "CF 9"),
    link("Timbermaw Hold tunnel", "tunnel", (1448, 0.6497, 0.0836), (1450, 0.3577, 0.7220), "CF 11"),
    link("Timbermaw Hold tunnel", "tunnel", (1448, 0.6497, 0.0836), (1452, 0.2796, 0.3456), "CF 12"),
    link("Timbermaw Hold tunnel", "tunnel", (1450, 0.3577, 0.7220), (1452, 0.2796, 0.3456), "CF 61"),
    link("Orgrimmar front gate", "gate", (1411, 0.4554, 0.1228), (1454, 0.5249, 0.8440), "CF 13"),
    link("Orgrimmar west gate", "gate", (1454, 0.1800, 0.6043), (1413, 0.6388, 0.0), "CF 47"),
    link("Great Lift", "lift", (1413, 0.4403, 0.9296), (1441, 0.3194, 0.2391), "CF 54; LP", RIDE),
    link("Thunder Bluff south lift", "lift", (1456, 0.3513, 0.6227), (1412, 0.3724, 0.3813), "CF 64; LP", RIDE, True),
    link("Thunder Bluff north lift", "lift", (1456, 0.5429, 0.3353), (1412, 0.4092, 0.3168), "CF 66; LP", RIDE, True),
    link("Freewind Post lift", "lift", (1441, 0.4626, 0.4993), (1441, 0.4673, 0.4827), "LP", RIDE, True),
    link("Rut'theran Village portal", "teleport", (1438, 0.559, 0.893), (1457, 0.291, 0.412), "RV", 30),
    model("Darkwhisper Gorge cave", (1452, 0.6130, 0.8015), (1452, 0.6130, 0.8182), CAVE),
    model("Darkwhisper Gorge cave", (1452, 0.5783, 0.8085), (1452, 0.5848, 0.8235), CAVE),
    model("Darkwhisper Gorge cave", (1452, 0.5918, 0.8385), (1452, 0.5907, 0.8561), CAVE),
    model("Darkwhisper Gorge cave", (1452, 0.5590, 0.8112), (1452, 0.5590, 0.8270), CAVE),
    model("Darkwhisper Gorge cave", (1452, 0.5513, 0.8393), (1452, 0.5420, 0.8455), CAVE),
    model("Darkwhisper Gorge cave", (1452, 0.5300, 0.8660), (1452, 0.5250, 0.8810), CAVE),
    model("Darkwhisper Gorge tunnel", (1452, 0.5127, 0.8418), (2482, 0.8585, 0.7381), CAVE, "HY"),
    model("Drygulch Ravine cave", (1411, 0.5197, 0.2747), (1411, 0.5360, 0.2765), "md_warmcavetunnel01.wmo", "DR"),
    model("Ravencrest Monument bridge", (1447, 0.6237, 0.8197), (1447, 0.6355, 0.8160), STONE, "RM", "bridge"),
    model("Ravencrest Monument bridge", (1447, 0.6512, 0.8245), (1447, 0.6632, 0.8279), STONE, "RM", "bridge"),
    model("Ravencrest Monument bridge", (1447, 0.6507, 0.8768), (1447, 0.6607, 0.8777), STONE, "RM", "bridge"),
    model("Spirit Rise bridge", (1456, 0.317, 0.314), (1456, 0.381, 0.356), "shamanmesa.wmo", kind="bridge"),
    model("Elder Rise bridge", (1456, 0.693, 0.338), (1456, 0.629, 0.422), "druidmesab.wmo", kind="bridge"),
    model("Hunter Rise bridge", (1456, 0.589, 0.734), (1456, 0.589, 0.656), "warriormesab.wmo", kind="bridge"),
    link("Mount Hyjal ledge", "path", (2482, 0.365, 0.768), (2482, 0.375, 0.768), "HY road, grid point", exact=True),
    link("Thandol Span", "bridge", (1417, 0.4545, 0.8906), (1437, 0.5106, 0.1195), "CF 5"),
    model("Faldir's Cove tunnel", (1417, 0.2150, 0.7514), (1417, 0.2194, 0.7940), CAVE, "FC"),
    link("Faldir's Cove path", "path", (1417, 0.2517, 0.6901), (1417, 0.2529, 0.6884), "FC, grid point", exact=True),
    link("Blackrock Mountain", "tunnel", (1427, 0.3481, 0.8374), (1428, 0.3183, 0.5044), "CF 29"),
    link("South Gate Pass", "gate", (1432, 0.1961, 0.6281), (1426, 0.8613, 0.5116), "CF 32"),
    link("North Gate Pass", "gate", (1432, 0.1923, 0.1721), (1426, 0.8437, 0.3109), "CF 33"),
    link("Dun Algaz", "tunnel", (1432, 0.2557, 0.1047), (1437, 0.5397, 0.7033), "CF 35"),
    link("Duskwood bridge", "bridge", (1434, 0.4081, 0.0419), (1431, 0.4450, 0.8751), "CF 15"),
    link("Twilight Grove path", "path", (1431, 0.4560, 0.5058), (1431, 0.4622, 0.5405), "TW, grid point", exact=True),
    model("Deadwind Pass bridge", (1430, 0.4225, 0.3486), (1430, 0.4331, 0.3399), "deadwindrockbridge.m2", "TG", "bridge"),
    link("Plaguelands path", "path", (1425, 0.2494, 0.4571), (1422, 0.6548, 0.8864), "CF 40"),
    model("Coldridge Pass", (1426, 0.3397, 0.7096), (1426, 0.3543, 0.6612), "anvilmarpass.wmo", "CP"),
    model("North Gate Outpost tunnel", (1426, 0.8071, 0.4175), (1426, 0.8215, 0.3947), "smalltunnel_snow.wmo"),
]


def grafts(zones, continent, frame):
    """(zone, row, column, zone it counts as) of every grafted piece on the continent."""
    return [(a[0], *frame.cell(*zones.world(*a)), to) for a, to, _ in GRAFTS if zones.continent.get(a[0]) == continent]


def decks(zones, continent, frame):
    """((row, column), (row, column)) of every low bridge on the continent."""
    return [tuple(frame.cell(*zones.world(*end)) for end in deck[:2]) for deck in DECKS if zones.continent.get(deck[0][0]) == continent]


def ends(zones, continent, frame):
    """(zone, row, column) of every link end on the continent: the piece under one is kept as a region whatever its size."""
    return [(link[k][0], *frame.cell(*zones.world(*link[k]))) for link in LINKS for k in ("a", "b")
            if zones.continent.get(link[k][0]) == continent]


def resolve(zones, continent, frame, lab, region_zone):
    out = []
    sizes = np.bincount(lab.ravel())
    for link in LINKS:
        if zones.continent.get(link["a"][0]) != continent:
            continue
        ends = [snap(zones, frame, lab, region_zone, sizes, link["name"], link["exact"], *link[k]) for k in ("a", "b")]
        if None in ends:
            print(f"link {link['name']}: an end has no region within {SNAP} cells, skipped", file=sys.stderr)
            continue
        if link["exact"] and ends[0][0] == ends[1][0]:
            ends = apart(zones, frame, lab, region_zone, link, ends)
        (ra, ca), (rb, cb) = ends
        if ra == rb:
            print(f"link {link['name']}: both ends in region {ra}, skipped", file=sys.stderr)
            continue
        straight = math.dist(frame.world(*ca), frame.world(*cb))
        cost = link["cost"] if link["kind"] == "teleport" else max(link["cost"] or 0, math.ceil(straight))
        if link["kind"] == "lift":
            cost = math.ceil(straight) + link["cost"]
        out.append({"name": link["name"], "kind": link["kind"], "a": ra, "b": rb, "cell_a": ca, "cell_b": cb, "cost": cost})
    return out


def apart(zones, frame, lab, region_zone, link, ends):
    """Both ends of an exact link on one region: the end with another region of its zone nearest takes that one."""
    best = None
    for k, key in enumerate(("a", "b")):
        ui, x, y = link[key]
        r, c = frame.cell(*zones.world(ui, x, y))
        found = nearest(lab, region_zone, ui, r, c, SNAP, skip=ends[k][0])
        if found:
            far = math.hypot(found[0][0] - r, found[0][1] - c)
            if not best or far < best[0]:
                best = (far, k, found[0])
    if best:
        ends = list(ends)
        ends[best[1]] = (int(lab[best[2]]), best[2])
        print(f"link {link['name']}: end {'ab'[best[1]]} takes region {ends[best[1]][0]}, {best[0]:.0f} cells away",
              file=sys.stderr)
    return ends


def nearest(lab, region_zone, ui, r, c, reach, only=None, skip=0):
    r0, c0 = max(r - reach, 0), max(c - reach, 0)
    window = lab[r0:r + reach + 1, c0:c + reach + 1]
    ok = (window > 0) & (window != skip) & (region_zone[window] == ui) if only is None else window == only
    rr, cc = np.nonzero(ok)
    if not len(rr):
        return None
    k = np.argmin((rr + r0 - r) ** 2 + (cc + c0 - c) ** 2)
    return (int(rr[k] + r0), int(cc[k] + c0)), set(window[rr, cc].tolist())


def snap(zones, frame, lab, region_zone, sizes, name, exact, ui, x, y):
    r, c = frame.cell(*zones.world(ui, x, y))
    found = nearest(lab, region_zone, ui, r, c, SNAP)
    if not found:
        return None
    cell = found[0]
    near = int(lab[cell])
    if exact:
        return near, cell
    wide = nearest(lab, region_zone, ui, r, c, MAIN_SNAP)[1]
    main = max(wide, key=lambda i: (sizes[i], -i))
    if main != near and sizes[main] >= MAIN_RATIO * sizes[near]:
        print(f"link {name}: end moved from region {near} ({sizes[near]} cells) to the zone's main region "
              f"{main} ({sizes[main]} cells)", file=sys.stderr)
        return main, nearest(lab, region_zone, ui, r, c, MAIN_SNAP, main)[0]
    return near, cell
