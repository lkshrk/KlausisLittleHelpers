local K = setfenv(loadfile(".tools/tests/routeterrain_kit.lua"), getfenv(1))()
addon("Features/TurnInRoute/RoutePath.lua")
addon("Features/TurnInRoute/RoutePathCity.lua")
local EASTERN, KALIMDOR = 1415, 1414
local TV, P, RG, RC = ns.RouteTravel, ns.RoutePath, ns.RouteTerrainGrid, ns.RouteCities
local Line = K.Line

local function Plan(continent, fromMap, x1, y1, toMap, x2, y2)
    local ax, ay = K.ToWorld(fromMap, x1, y1)
    local bx, by = K.ToWorld(toMap, x2, y2)
    K.Start(continent, fromMap, ax, ay)
    local plan = TV.Plan({ K.Stop(toMap, bx, by) }, {})
    eq(plan.routed, 1)
    local walk
    for _, step in ipairs(plan.route[1].steps) do
        if step.kind == "ground" then walk = walk or step end
    end
    return walk, Line(ax, ay, bx, by), plan.route[1].time * 7
end

local function Length(points)
    local total = 0
    for i = 1, #points - 3, 2 do total = total + Line(points[i], points[i + 1], points[i + 2], points[i + 3]) end
    return total
end

local function Off(c, points)
    local wet, off = 0, 0
    for i = 1, #points - 3, 2 do
        local n = math.ceil(Line(points[i], points[i + 1], points[i + 2], points[i + 3]) / 10)
        for k = 0, n do
            local row, col = RG.Cell(c, points[i] + (points[i + 2] - points[i]) * k / n, points[i + 1] + (points[i + 3] - points[i + 1]) * k / n)
            if RG.Wet(c, row, col) then wet = wet + 10 elseif RG.At(c, row, col) == 0 then off = off + 10 end
        end
    end
    return wet, off
end

local function Holes(c, points)
    local size, off = c.cell / c.fine.per, 0
    for i = 1, #points - 3, 2 do
        local n = math.ceil(Line(points[i], points[i + 1], points[i + 2], points[i + 3]) / 4)
        for k = 0, n do
            local x, y = points[i] + (points[i + 2] - points[i]) * k / n, points[i + 1] + (points[i + 3] - points[i + 1]) * k / n
            local row, col = RG.Cell(c, x, y)
            local open = ns.RouteTerrainNear.Open(c, math.floor((c.top - y) / size), math.floor((c.left - x) / size))
            if not (open or RG.Wet(c, row, col) or RG.Road(c, row, col)) then off = off + 4 end
        end
    end
    return off
end

local function Built(step)
    local points, calls = P.Points(step), 1
    while points and points.coarse do points, calls = P.Points(step), calls + 1 end
    return points, calls
end

local function Ends(step, points, label)
    eq(points[1], step.from.wx, label .. ": the line starts at the step's start")
    eq(points[#points - 1], step.to.wx); eq(points[#points], step.to.wy, label .. ": and ends at its stop")
end

local kalimdor, eastern = ns.Terrain[KALIMDOR], ns.Terrain[EASTERN]

local step, line, priced = Plan(KALIMDOR, 1411, 0.52, 0.42, 1413, 0.62, 0.38)
eq(#step.path, 3, "Durotar to the Crossroads road: start, river crossing, stop")
eq(step.path[1].wx, step.from.wx); eq(step.path[3].wy, step.to.wy, "the path's ends are the step's")
ok(step.path[1].ground and step.path[2].ground and not step.path[2].link, "all three stand on terrain, no hand link between")
local points = P.Points(step)
ok(points.coarse, "the first call draws along the 33-yard cells")
eq(P.Points(step, false), points, "and that is kept while no time is left")
local coarse, searched = Holes(kalimdor, points), P.searched
local once = P.Points(step)
ok(once ~= points and P.searched - searched <= 2 * P.FINE, "the next call follows the fine mask, about P.FINE cells a call: " .. P.searched - searched)
local calls
points, calls = Built(step)
ok(not points.coarse and calls >= 1, "until every piece is done")
ok(Holes(kalimdor, points) < coarse * 0.7, "and leaves walkable ground less: " .. Holes(kalimdor, points) .. " yards against " .. coarse)
Ends(step, points, "Southfury")
ok(#points / 2 > 4, "the Southfury walk bends: " .. #points / 2 .. " points")
ok(Length(points) > line * 1.1 and Length(points) < priced * 1.1, "its line is longer than the bow's chord and about the priced walk: " .. Length(points) .. " of " .. priced)
local wet, off = Off(kalimdor, points)
local straightWet, straightOff = Off(kalimdor, { points[1], points[2], points[#points - 1], points[#points] })
ok(off <= 30 and straightOff > off + 100, "it stays on walkable ground where the chord crosses cliffs: " .. off .. " against " .. straightOff)
ok(wet < 150, "and swims only the river: " .. wet .. " (chord " .. straightWet .. ")")
eq(P.Points(step), points, "a built step is kept")
eq(P.Points(step, false), points, "and given without building")

step, line, priced = Plan(EASTERN, 1427, 0.35, 0.83, 1427, 0.76, 0.56)
points = Built(step)
Ends(step, points, "Searing Gorge")
eq(#step.path, 2, "one region, no node between")
ok(#points / 2 > 2, "the Searing Gorge leg bends round the Cauldron: " .. #points / 2 .. " points")
off = select(2, Off(eastern, points))
eq(off, 0, "wholly on the gorge floor")
ok(select(2, Off(eastern, { points[1], points[2], points[#points - 1], points[#points] })) > 0, "which the chord leaves")
ok(Length(points) >= line and Length(points) < priced * 1.1, "about the priced walk: " .. Length(points) .. " of " .. priced)

step = Plan(KALIMDOR, 1412, 0.47, 0.58, 1456, 0.45, 0.60)
local links = 0
for _, p in ipairs(step.path) do if p.link then links = links + 1 end end
eq(links, 1, "Bloodhoof Village to Thunder Bluff rides one lift")
points = Built(step)
local straight = false
for i, p in ipairs(step.path) do
    if p.link then
        local q = step.path[i - 1]
        for k = 1, #points - 3, 2 do
            if points[k] == q.wx and points[k + 1] == q.wy and points[k + 2] == p.wx and points[k + 3] == p.wy then straight = true end
        end
    end
end
ok(straight, "a hand link is one straight piece between its two ends")

step, line, priced = Plan(EASTERN, 1429, 0.42, 0.65, 1453, 329, -8440)
points = P.Points(step)
ok(points.coarse and next(points.jobs), "the city piece is left for later calls")
local worst, stages = 0, 0
while points.coarse do
    local before = P.searched
    points, stages = P.Points(step), stages + 1
    worst = math.max(worst, P.searched - before)
end
ok(stages >= 1 and worst <= 2 * P.FINE, "and searched in stages of about P.FINE cells: " .. stages .. " calls, " .. worst .. " cells at most")
do
    local sw = ns.Data.Cities[1453]
    local job, whole = P.CityBegin(sw, sw.hubs[1], sw.hubs[#sw.hubs]), {}
    ok(P.City(sw, sw.hubs[1], sw.hubs[#sw.hubs], whole), "a line across Stormwind is drawn")
    local before, runs, drawn = P.searched, 0
    eq(P.CityRun(job, 50), nil, "a city search stops after its slice")
    ok(P.searched - before == 50, "having settled that many cells")
    repeat drawn, runs = P.CityRun(job, 50), runs + 1 until drawn ~= nil
    ok(runs > 1 and drawn and #drawn == #whole, "and gives the same line when run on in slices: " .. runs .. " calls")
end
Ends(step, points, "Stormwind")
local city = ns.Data.Cities[1453]
local gate, inside = step.path[2], 0
for i = 1, #points - 1, 2 do
    if RC.Cell(city.grid, math.floor((points[i + 1] - city.grid.y) / city.grid.size), math.floor((points[i] - city.grid.x) / city.grid.size)) then inside = inside + 1 end
end
ok(inside >= 4, "Goldshire to the keep bends inside Stormwind: " .. inside .. " points on its floor")
local through = false
for i = 1, #points - 1, 2 do
    if Line(points[i], points[i + 1], gate.wx, gate.wy) < 1 then through = true end
end
ok(through and Line(gate.wx, gate.wy, city.hubs[1].wx, city.hubs[1].wy) < 15, "through the gate")
ok(Length(points) > line * 1.1 and Length(points) < priced * 1.1, "about the priced walk: " .. Length(points) .. " of " .. priced)

local hubs, walls = 0, 0
for a = 2, #city.hubs, 7 do
    for b = a + 3, #city.hubs, 11 do
        local out = { city.hubs[a].wx, city.hubs[a].wy }
        if P.City(city, city.hubs[a], city.hubs[b], out) then
            hubs = hubs + 1
            out[#out + 1], out[#out + 2] = city.hubs[b].wx, city.hubs[b].wy
            if Length(out) > RC.Between(city, a, b) * P.OVER + 30 then walls = walls + 1 end
        end
    end
end
ok(hubs > 30 and walls == 0, "no city line runs far over its walk: " .. hubs .. " hub pairs")

local under = ns.Data.Cities[1458]
local tx, ty = K.ToWorld(1458, 0.66, 0.44)
local down = { under.hubs[1].wx, under.hubs[1].wy }
ok(P.City(under, under.hubs[1], { wx = tx, wy = ty }, down), "the ruins gate to the Trade Quarter is drawn")
local size, rode = under.grid.size, 0
for _, l in ipairs(under.grid.lifts) do
    local ax, ay = under.grid.x + (l[2] + 0.5) * size, under.grid.y + (l[1] + 0.5) * size
    local bx, by = under.grid.x + (l[5] + 0.5) * size, under.grid.y + (l[4] + 0.5) * size
    for i = 1, #down - 3, 2 do
        if Line(down[i], down[i + 1], ax, ay) < 1 and Line(down[i + 2], down[i + 3], bx, by) < 1 then rode = rode + 1 end
    end
end
eq(rode, 1, "it goes down one lift, one straight piece between the two landings")
local forge, lost, pairs = ns.Data.Cities[1455], 0, 0
for a = 1, #forge.hubs do
    for b = a + 1, #forge.hubs, 3 do
        pairs = pairs + 1
        if not P.City(forge, forge.hubs[a], forge.hubs[b], {}) then lost = lost + 1 end
    end
end
ok(lost <= pairs * 0.02, "Ironforge, the upper city over Old Ironforge: " .. lost .. " of " .. pairs .. " hub pairs fall back to the line")

local function Cells(list)
    local digits, out = {}, {}
    for c = 35, 126 do
        if c ~= 92 and c ~= 93 then digits[#digits + 1] = string.char(c) end
    end
    for i = 1, #list, 3 do out[#out + 1] = digits[list[i] + 1] .. digits[list[i + 1] + 1] .. digits[list[i + 2] + 1] end
    return table.concat(out)
end
local storeys = {
    inner = 1.15, base = 1.3, hubs = { { wx = 5, wy = 5 }, { wx = 35, wy = 5 } }, dist = { 60 },
    grid = {
        size = 10, unit = 2, rings = 2, x = 0, y = 0, stand = 2, reach = 4, flip = {},
        cols = { 0 }, rows = { Cells({ 1, 0, 1, 1, 5, 1, 1, 10, 1, 1, 15, 0 }) },
        upper = { cols = { 2 }, rows = { Cells({ 2, 5, 2, 2, 0, 0 }) } },
        lifts = { { 0, 2, 1, 0, 2, 0, 20 } },
    },
}
local top, ground = { wx = 35, wy = 5 }, { wx = 5, wy = 5 }
local drawn = {}
ok(P.City(storeys, top, ground, drawn), "two floors joined by a lift are drawn")
eq(table.concat(drawn, " "), "25 5 25 5", "down the lift where it stands, then along the lower floor")
storeys.grid.lifts = {}
eq(P.City(storeys, top, ground, {}), false, "without the lift no line joins two floors the grid does not link")
storeys.grid.upper = { cols = {}, rows = {} }
storeys.grid.rows = { Cells({ 1, 0, 1, 1, 5, 0, 1, 10, 1, 1, 15, 0 }) }
storeys.dist[1] = 2000
ok(P.City(storeys, top, ground, {}), "a wall on one floor is drawn through at a price")
storeys.grid.sheer = { ((0 * 1024 + 1) * 2 + 0) * 4 + 0 }
storeys.grid = setmetatable({}, { __index = storeys.grid })
eq(P.City(storeys, top, ground, {}), false, "a sheer drop is not")

step = Plan(KALIMDOR, 1413, 0.52, 0.30, 1441, 0.45, 0.50)
local budget = P.BUDGET
P.BUDGET = 5
points = Built(step)
P.BUDGET = budget
ok(points.rough, "a search over its budget is marked")
eq(#points, #step.path * 2, "and draws the planner's nodes joined by straight pieces")
eq(points[3], step.path[2].wx)
local again = Plan(KALIMDOR, 1413, 0.52, 0.30, 1441, 0.45, 0.50)
ok(again ~= step, "a new plan makes new steps")
eq(P.Points(again, false), nil, "which are not built yet")
local before = P.searched
points = Built(again)
ok(P.searched > before and not points.rough and #points > #again.path * 2, "and are searched afresh: " .. #points / 2 .. " points")
ok(P.searched - before <= P.BUDGET * (#again.path - 1), "within the budget of each piece")
eq(#P.Nodes(again), #again.path * 2, "the nodes alone, for a draw that has no time left")

eq(P.Points({ kind = "ground", from = { wx = 0, wy = 0, instance = 1 }, to = { wx = 9, wy = 9, instance = 1 } }), false, "a step saved without a path keeps the bow")
local bare = { kind = "ground", from = { wx = 0, wy = 0, instance = 1 }, to = { wx = 900, wy = 900, instance = 1 }, path = { { wx = 0, wy = 0 }, { wx = 900, wy = 900 } } }
eq(P.Points(bare), false, "two ends off the terrain: nothing better than the bow")
bare = { kind = "ground", from = { wx = 0, wy = 0, instance = 1 }, to = { wx = 900, wy = 900, instance = 1 }, path = { { wx = 0, wy = 0 }, { wx = 400, wy = 100 }, { wx = 900, wy = 900 } } }
eq(#P.Points(bare), 6, "a gate between two ends off the terrain: straight pieces through it")

local function Paved(c, list)
    local on, all = 0, 0
    for i = 1, #list - 3, 2 do
        local n = math.ceil(Line(list[i], list[i + 1], list[i + 2], list[i + 3]) / 10)
        for k = 0, n - 1 do
            local row, col = RG.Cell(c, list[i] + (list[i + 2] - list[i]) * k / n, list[i + 1] + (list[i + 3] - list[i + 1]) * k / n)
            local near = false
            for dr = -1, 1 do
                for dc = -1, 1 do near = near or RG.Road(c, row + dr, col + dc) end
            end
            on, all = on + (near and 1 or 0), all + 1
        end
    end
    return on / all
end
local function Bare(c, ...)
    local road = c.road
    c.road = nil
    local walk, _, yards = Plan(...)
    local list = Built(walk)
    c.road = road
    return list, yards, #walk.path
end
for _, r in ipairs({
    { "Goldshire to the Stormwind gate", EASTERN, 1429, 0.421, 0.659, 1429, 0.320, 0.495, 0.9 },
    { "the Crossroads to Ratchet", KALIMDOR, 1413, 0.515, 0.303, 1413, 0.620, 0.370, 0.9 },
    { "Brill to the Undercity", EASTERN, 1420, 0.605, 0.520, 1420, 0.619, 0.650, 0.9 },
    { "Everlook to the Timbermaw tunnel", KALIMDOR, 1452, 0.610, 0.385, 1452, 0.310, 0.360, 0.75 },
    { "Gadgetzan to the Un'Goro ramp", KALIMDOR, 1446, 0.515, 0.285, 1446, 0.270, 0.560 },
    { "Nijel's Point to Shadowprey", KALIMDOR, 1443, 0.645, 0.105, 1443, 0.240, 0.680, 0.5 },
}) do
    local c = ns.Terrain[r[2]]
    local plain, plainYards, plainNodes = Bare(c, unpack(r, 2, 8))
    step, _, priced = Plan(unpack(r, 2, 8))
    eq(priced, plainYards, r[1] .. ": the road list changes no walk time")
    eq(#step.path, plainNodes, "nor the nodes walked through")
    searched = P.searched
    points = P.Points(step)
    ok(P.searched - searched <= P.BUDGET * (#step.path - 1), r[1] .. ": within the budget of each piece")
    points = points.coarse and Built(step) or points
    ok(not points.rough, "and no piece gave up")
    Ends(step, points, r[1])
    if r[9] then
        ok(Paved(c, points) >= r[9] and Paved(c, points) >= Paved(c, plain), r[1] .. " runs along the road: " .. Paved(c, points) .. " against " .. Paved(c, plain))
        ok(Length(points) <= priced * 1.2, "and stays near the priced walk: " .. Length(points) .. " of " .. priced)
    else
        eq(table.concat(points, " "), table.concat(plain, " "), r[1] .. ": a zone without a road texture draws the same line")
    end
end
do
    local c = { instance = 1, left = 0, top = 0, cell = 10, rows = 9, cols = 12, grid = {}, road = {}, wet = {} }
    for row = 1, 9 do c.grid[row], c.road[row], c.wet[row] = { 1, 12 }, {}, {} end
    c.road[8] = { 1, 10 }
    c.road[2], c.road[3], c.road[4], c.road[5], c.road[6], c.road[7] = { 1, 1 }, { 1, 1 }, { 1, 1 }, { 1, 1 }, { 1, 1 }, { 1, 1 }
    local out = {}
    ok(P.Ground(c, { wx = -15, wy = -15 }, { wx = -105, wy = -75 }, out), "a road that bends away and back is found")
    local bend = false
    for i = 1, #out, 2 do bend = bend or out[i + 1] <= -70 and out[i] >= -40 end
    ok(bend, "and followed round its corner: " .. table.concat(out, " "))
    c.road = nil
    out = {}
    P.Ground(c, { wx = -15, wy = -15 }, { wx = -105, wy = -75 }, out)
    eq(#out, 0, "seeded: without the road list the same two points are joined straight")
end
local function ReadsRoads(text)
    return text:find("RG%.Roads?%f[%W]") ~= nil or text:find("%.road%f[%W]") ~= nil
end
for _, name in ipairs({ "RouteTerrain", "RouteTerrainField", "RouteTerrainNear", "RouteZones", "RouteTravel", "RouteSearch", "RouteCities" }) do
    local f = assert(io.open("Features/TurnInRoute/" .. name .. ".lua"))
    ok(not ReadsRoads(f:read("*a")), name .. " prices no walk by the road list")
    f:close()
end
ok(ReadsRoads("local v = RG.Road(c, row, col)") and ReadsRoads("return c.road[row]"), "seeded: a pricing file reading roads is caught")

K.settings.terrainPaths = false
step = Plan(KALIMDOR, 1411, 0.52, 0.42, 1413, 0.62, 0.38)
K.settings.terrainPaths = true
ok(not step.path[1].ground, "with terrain paths off no point stands on terrain")
eq(#P.Points(step), #step.path * 2, "and the line joins the gates the plan walked through")
K.Done()
