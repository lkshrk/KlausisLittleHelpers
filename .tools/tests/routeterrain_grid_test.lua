addon("Features/TurnInRoute/RouteTerrainGrid.lua"); addon("Features/TurnInRoute/RouteTerrainField.lua"); addon("Features/TurnInRoute/RouteTerrainNear.lua")
addon("Features/TurnInRoute/RouteTerrain.lua")
local RT, RG = ns.RouteTerrain, ns.RouteTerrainGrid

local c = {
    instance = 1, left = 1000, top = 1000, cell = 10, rows = 6, cols = 10,
    zones = { 11, 12, 11, 11 },
    grid = { { 1, 5, 2, 5 }, { 1, 5, 2, 5 }, { 1, 5, 2, 5 }, { 4, 2, 1, 3, 2, 5 }, { 3, 5, 2, 5 }, { 3, 5, 2, 5 } },
    wet = { { 2, 2 }, {}, {}, {}, {}, { 0, 1 } },
    road = { {}, { 3, 2, 4, 1 }, {}, {}, { 0, 1 }, {} },
    portals = { { 1, 2, 950, 985 }, { 1, 2, 950, 965 }, { 3, 2, 950, 945 } },
    links = {},
    dist = {},
    swim = { [2] = { 100, 100 }, [3] = { 90, 90 } },
}
local gates = { zones = { [11] = { name = "A", continent = 1 }, [12] = { name = "B", continent = 1 } }, list = { { a = 11, b = 12 } } }
local function Cell(col, row) return 1000 - col * 10 - 5, 1000 - row * 10 - 5 end
local function At(col, row, extra)
    local v = extra or {}
    v.wx, v.wy = Cell(col, row)
    v.instance = 1
    return v
end

eq(RG.At(c, 0, 0), 1); eq(RG.At(c, 0, 7), 2); eq(RG.At(c, 4, 0), 3); eq(RG.At(c, 3, 1), 4)
eq(RG.At(c, -1, 0), 0, "off the grid is no region"); eq(RG.At(c, 0, 10), 0)
eq(RG.Wet(c, 0, 2), true); eq(RG.Wet(c, 0, 3), true); eq(RG.Wet(c, 0, 4), false, "the dry rest of a row is left out")
eq(RG.Road(c, 1, 2), false); eq(RG.Road(c, 1, 3), true); eq(RG.Road(c, 1, 4), true); eq(RG.Road(c, 1, 5), false, "a road run ends")
eq(RG.Road(c, 1, 9), true, "a row may hold several runs"); eq(RG.Road(c, 0, 3), false, "an empty row has no road")
eq(RG.Road(c, 4, 0), true, "a row may start on a road"); eq(RG.Road(c, 6, 0), false, "off the grid is no road"); eq(RG.Road(c, 1, -1), false)
eq(RG.Roads(c, 0, 0, 0, 9), false, "a box of rows without a road"); eq(RG.Roads(c, 0, 0, 1, 2), false, "a box left of every run")
eq(RG.Roads(c, -3, 4, 1, 6), true, "a box touching a run, clipped to the grid"); eq(RG.Roads(c, 1, 5, 3, 8), false, "a box between two runs")
eq(RG.Roads(c, 2, 0, 9, 0), true)
do
    local road = c.road
    c.road = nil
    eq(RG.Road(c, 1, 3), false, "a continent without a road list has none"); eq(RG.Roads(c, 0, 0, 5, 9), false)
    c.road = road
    eq(RG.Road(c, 1, 3), true, "and that answer is not kept")
end
eq(RG.Wet(c, 1, 2), false, "an empty row is dry"); eq(RG.Wet(c, 5, 0), true, "a row may start wet"); eq(RG.Wet(c, 6, 0), false)
local row, col = RG.Cell(c, Cell(3, 2))
eq(row, 2); eq(col, 3)

local ax, ay = Cell(0, 0)
local bx, by = Cell(4, 0)
local wet, yards = RG.Line(c, 1, ax, ay, bx, by)
eq(yards, 40); eq(wet, 20, "three of the six samples of the line are wet")
eq(select(1, RG.Line(c, 1, bx, by, ax, ay)), 20, "the same either way")
eq(select(1, RG.Line(c, 2, ax, ay, bx, by)), 0, "water of another region is not this walk's swim")
local dx, dy = Cell(4, 1)
eq(select(1, RG.Line(c, 1, ax, select(2, Cell(0, 1)), dx, dy)), 0, "a dry line")

local from = At(0, 0, { regions = { 1 }, terrain = c })
local to = At(4, 0, { regions = { 1 }, terrain = c })
eq(RT.Walk(from, to), 40 * RT.DETOUR + 20 * RG.SWIM_EXTRA, "a walk pays the swim extra of its swum part on top of the line")
local shallow = At(4, 0, { regions = { 1, 2 }, terrain = c, node = 1, swim = { 4, 0 } })
eq(RT.Walk(from, shallow), 40 * RT.DETOUR + 20 * RG.SWIM_EXTRA, "the swum line counts when it is more than the portal's surcharge")
local deep = At(4, 0, { regions = { 1, 2 }, terrain = c, node = 1, swim = { 30, 0 } })
eq(RT.Walk(from, deep), 40 * RT.DETOUR + 30, "the surcharge when that is more, never both")

local info = RT.Info(c, gates, nil)
ok(info.portals[1] and not info.portals[2], "a long swim beside a dry portal of its pair is closed")
ok(info.portals[3] and info.live[3], "but not the one a region has as its only way out")
local limit = RT.LONG_SWIM
RT.LONG_SWIM = 250
ok(RT.Info(c, gates, nil).portals[2], "under the limit it stays open")
RT.LONG_SWIM = limit
c.swim[1] = { 80, 80 }
info = RT.Info({ instance = 1, left = 1000, top = 1000, cell = 10, rows = 6, cols = 10, zones = c.zones, grid = c.grid, wet = c.wet,
    portals = c.portals, links = c.links, dist = c.dist, swim = c.swim }, gates, nil)
ok(info.portals[1] and info.portals[2] and info.portals[3], "a pair with no short swim and no link keeps its long ones")
c.swim[1] = nil

local function Bound(zone, reach)
    local kept = RT.REBIND
    RT.REBIND = reach or kept
    local v = At(0, 3, { zones = zone and { zone } })
    RT.Bind({ v }, { [1] = c }, gates, nil)
    RT.REBIND = kept
    return v.regions and v.regions[1]
end
eq(RT.Region(c, Cell(0, 3)), 4, "a point on ground nothing reaches")
eq(Bound(11), 1, "is bound to the nearest connected region of its zone")
eq(Bound(12), 2, "of its own zone, also when another zone's is nearer")
eq(Bound(12, 2), nil, "within the reach only")
eq(Bound(nil), nil, "and not without a zone")
