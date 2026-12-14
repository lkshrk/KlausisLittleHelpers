"""Fixed travel points (taxi nodes, docks, teleport landings) that get stored walking distances like portals."""
import re

REACH = 8
DOCK = re.compile(r"\{ (\d+), (-?\d+), (-?\d+)[,} ]")
LANDING = re.compile(r"instance = (\d+), wx = (-?\d+), wy = (-?\d+)")


def points(root, taxi_nodes, instance):
    """(x, y, taxi node id or 0) in HBD world yards, taxi nodes first, each place once."""
    paths = (root / "Data" / "TaxiPaths.lua").read_text(encoding="ascii")
    flights, transports = paths.split("ns.Transports", 1)
    used = {int(i) for i in re.findall(r"\[(\d+)\] = \{", flights)}
    out = [(round(float(r["Pos_1"])), round(float(r["Pos_0"])), int(r["ID"]))
           for r in sorted(taxi_nodes, key=lambda r: int(r["ID"]))
           if int(r["ID"]) in used and int(r["ContinentID"]) == instance]
    seen = set()
    landings = LANDING.findall((root / "Data" / "Teleports.lua").read_text(encoding="ascii"))
    for where, x, y in DOCK.findall(transports) + landings:
        place = (int(x), int(y))
        if int(where) == instance and place not in seen:
            seen.add(place)
            out.append(place + (0,))
    return out


def seeds(frame, lab, found, first):
    """(region, cell, ref, world point) of each point standing within REACH cells of a region."""
    out = []
    for k, (x, y, _) in enumerate(found, 1):
        r, c = frame.cell(x, y)
        if not (0 <= r < lab.shape[0] and 0 <= c < lab.shape[1]):
            continue
        r0, c0 = max(r - REACH, 0), max(c - REACH, 0)
        window = lab[r0:r + REACH + 1, c0:c + REACH + 1]
        rr, cc = window.nonzero()
        if len(rr):
            i = ((rr + r0 - r) ** 2 + (cc + c0 - c) ** 2).argmin()
            cell = (int(rr[i] + r0), int(cc[i] + c0))
            out.append((int(lab[cell]), cell, first + k, (x, y)))
    return out
