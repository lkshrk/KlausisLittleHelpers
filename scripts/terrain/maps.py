"""Zones from AreaTable and UiMap, and conversions between map fractions, HBD world points and grid cells."""
import math

from adt import CELL

CONTINENTS = {
    1414: {"name": "Kalimdor", "instance": 1, "wdt": 782779},
    1415: {"name": "Eastern Kingdoms", "instance": 0, "wdt": 775971},
}
EDGE = 4096


class Zones:
    def __init__(self, areas, uimaps, assignments):
        self.parents = {int(r["ID"]): int(r["ParentAreaID"]) for r in areas}
        self.names = {int(r["ID"]): r["Name_lang"] for r in uimaps}
        zone_maps = {int(r["ID"]) for r in uimaps if r["Type"] == "3" and int(r["ParentUiMapID"]) in CONTINENTS}
        self.map_of_area = {}
        self.bounds = {}
        for r in assignments:
            ui = int(r["UiMapID"])
            if ui in zone_maps and r["OrderIndex"] == "0":
                self.map_of_area[int(r["AreaID"])] = ui
                self.bounds[ui] = tuple(float(r[f"Region_{k}"]) for k in (0, 1, 3, 4))
        self.continent = {int(r["ID"]): int(r["ParentUiMapID"]) for r in uimaps if int(r["ID"]) in zone_maps}

    def zone(self, area):
        return self.map_of_area.get(int(area), 0)

    def world(self, ui, x, y):
        x0, y0, x1, y1 = self.bounds[ui]
        return y1 - x * (y1 - y0), x1 - y * (x1 - x0)


class Frame:
    def __init__(self, origin, shape, continent):
        self.continent = continent
        self.tx0, self.ty0 = origin
        self.rows, self.cols = shape

    def world(self, r, c):
        return (EDGE - (self.tx0 * 128 + c + 0.5)) * CELL, (EDGE - (self.ty0 * 128 + r + 0.5)) * CELL

    def cell(self, x, y):
        return math.floor(EDGE - y / CELL - self.ty0 * 128), math.floor(EDGE - x / CELL - self.tx0 * 128)

    def corner(self):
        return (EDGE - self.tx0 * 128) * CELL, (EDGE - self.ty0 * 128) * CELL
