"""Compares the terrain portals and links with the hand-sourced crossings of Data/ZoneGates.lua."""
import math
import re

MATCH = 300
GATE = re.compile(r'\{ a = (\d+), b = (\d+), mapID = (\d+), x = ([\d.]+), y = ([\d.]+), name = "([^"]+)"(?:, river = true)? \}')


def gates(path):
    return [
        {"a": int(a), "b": int(b), "map": int(m), "x": float(x), "y": float(y), "name": n}
        for a, b, m, x, y, n in GATE.findall(path.read_text(encoding="utf-8"))
    ]


def crossings(data):
    frame, zone = data["frame"], data["zones"]
    out = []
    for a, b, ca, cb in data["portals"]:
        (xa, ya), (xb, yb) = frame.world(*ca), frame.world(*cb)
        out.append(("portal", int(zone[a]), int(zone[b]), [((xa + xb) / 2, (ya + yb) / 2)]))
    for link in data["links"]:
        ends = [frame.world(*link["cell_a"]), frame.world(*link["cell_b"])]
        out.append((f"link {link['name']}", int(zone[link["a"]]), int(zone[link["b"]]), ends))
    return out


def compare(gate_path, zones, result):
    rows, pairs = [], {}
    found = {}
    for ui, data in result.items():
        for kind, za, zb, points in crossings(data):
            if za and zb and za != zb:
                found.setdefault(frozenset((za, zb)), []).append((kind, points))
    listed = set()
    for g in gates(gate_path):
        key = frozenset((g["a"], g["b"]))
        listed.add(key)
        point = zones.world(g["map"], g["x"], g["y"])
        best = None
        for kind, points in found.get(key, []):
            d = min(math.dist(point, p) for p in points)
            if best is None or d < best[1]:
                best = (kind, d)
        rows.append((g, best))
    for key, items in found.items():
        if key not in listed:
            pairs[key] = len(items)
    missing = sorted(listed - set(found), key=sorted)
    return rows, pairs, missing


def name(zones, ui):
    return zones.names.get(ui, str(ui))


def markdown(gate_path, zones, result):
    rows, extra, missing = compare(gate_path, zones, result)
    near = [best[0] for _, best in rows if best and best[1] <= MATCH]
    by_link = sum(1 for kind in near if kind.startswith("link"))
    out = [
        f"{len(near)} of {len(rows)} crossings have a portal or link of the same zone pair within {MATCH} yards: "
        f"{len(near) - by_link} by a terrain portal, {by_link} by a hand link.",
        "",
    ]
    out += ["| Crossing | Zones | Nearest | Yards |", "| --- | --- | --- | --- |"]
    for g, best in rows:
        zones_text = f"{name(zones, g['a'])} - {name(zones, g['b'])}"
        if best:
            out.append(f"| {g['name']} | {zones_text} | {best[0]} | {round(best[1])} |")
        else:
            out.append(f"| {g['name']} | {zones_text} | none | - |")
    out += ["", "Zone pairs joined by the terrain that Data/ZoneGates.lua does not list:", ""]
    for key in sorted(extra, key=lambda k: sorted(name(zones, z) for z in k)):
        a, b = sorted(name(zones, z) for z in key)
        out.append(f"- {a} - {b} ({extra[key]} portals or links)")
    out += ["", "Zone pairs Data/ZoneGates.lua lists that the terrain does not join:", ""]
    for key in missing:
        a, b = sorted(name(zones, z) for z in key)
        out.append(f"- {a} - {b}")
    if not missing:
        out.append("- none")
    return "\n".join(out)
