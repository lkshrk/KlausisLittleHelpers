local K = setfenv(loadfile(".tools/tests/routeterrain_kit.lua"), getfenv(1))()
local EASTERN = 1415
local TV, RC, RZ = ns.RouteTravel, ns.RouteCities, ns.RouteZones
local ToWorld, Start, Stop, Through, Line = K.ToWorld, K.Start, K.Stop, K.Through, K.Line
local cities = ns.Data.Cities
local SPEED, DETOUR = 7, 1.3

local function Gates(city)
    local found = {}
    for _, g in ipairs(K.gateData.list) do
        if g.a == city or g.b == city then
            local wx, wy = ToWorld(g.mapID, g.x, g.y)
            found[#found + 1] = { name = g.name, wx = wx, wy = wy }
        end
    end
    return found
end

local count = 0
for id, city in pairs(cities) do
    count = count + 1
    local n, gates, grid = #city.hubs, Gates(id), city.grid
    for i, h in ipairs(city.hubs) do
        local g = gates[i]
        eq(h.entrance, g and true or nil, city.name .. ": the gates of Data/ZoneGates.lua come first, hub " .. i)
        if g then
            eq(h.name, g.name)
            ok(Line(g.wx, g.wy, h.wx, h.wy) < 15, city.name .. ": " .. h.name .. " stands at its gate")
            local wx, wy = ToWorld(id, h.x, h.y)
            ok(Line(wx, wy, h.wx, h.wy) < 15, city.name .. ": " .. h.name .. " has one position in both forms")
        end
        local hub, yards = RC.Bind(city, h.wx, h.wy)
        ok(yards <= 2 * grid.size, city.name .. ": hub " .. i .. " is bound within two cells of a hub, " .. hub .. " at " .. yards)
    end
    ok(n <= 89, city.name .. ": a hub fits one digit")
    eq(#city.dist, n * (n - 1) / 2, city.name .. ": one walk per pair of hubs")
    local short, long = 0, 0
    for i = 1, n do
        for j = i + 1, n do
            local a, b = city.hubs[i], city.hubs[j]
            local walk, line = RC.Between(city, i, j), Line(a.wx, a.wy, b.wx, b.wy)
            eq(walk, RC.Between(city, j, i))
            if walk < line - 3 then short = short + 1 end
            if walk >= 3000 then long = long + 1 end
            for m = 1, n do
                if RC.Between(city, i, m) + RC.Between(city, m, j) < walk - 3 then long = long + 1 end
            end
        end
    end
    eq(short, 0, city.name .. ": no hub walk is under its line")
    eq(long, 0, city.name .. ": no hub walk is out of range or longer than a way over a third hub")
    eq(RC.Between(city, 1, 1), 0)
    eq(#grid.cols, #grid.rows, city.name .. ": one first column per grid row")
    local STEPS = { { 0, 1 }, { 1, 1 }, { 1, 0 }, { 1, -1 } }
    local cells, bad, joined, upper = 0, 0, 0, 0
    local function Row(r, text, layer, first)
        if #text % 3 ~= 0 then bad = bad + 1 end
        for slot = 1, #text / 3 do
            local a = text:byte(slot * 3 - 2)
            local row, col = r - 1, first + slot - 1
            local hub, _, links = RC.Cell(grid, row, col, layer)
            if a < 35 or a == 92 or a == 93 or (hub or 0) > n or (links or 0) > 80 then bad = bad + 1 end
            if hub then
                cells, upper = cells + 1, upper + layer
                if layer == 1 and not RC.Cell(grid, row, col, 0) then bad = bad + 1 end
                for d, step in ipairs(STEPS) do
                    local state = math.floor(links / 3 ^ (d - 1)) % 3
                    if state > 0 and not RC.Cell(grid, row + step[1], col + step[2], state - 1) then bad = bad + 1 end
                end
                local wx, wy = grid.x + (col + 0.5) * grid.size, grid.y + (row + 0.5) * grid.size
                local got, yards, _, _, at = RC.Spot(grid, wx, wy)
                if yards > 178 or (at == layer and got ~= hub) then bad = bad + 1 end
                if links > 0 then joined = joined + 1 end
            end
        end
    end
    for r, text in ipairs(grid.rows) do Row(r, text, 0, grid.cols[r]) end
    for r, text in pairs(grid.upper.rows) do Row(r, text, 1, grid.upper.cols[r]) end
    eq(bad, 0, city.name .. ": every grid cell names a hub, a walk to it and the neighbour layers it walks to")
    ok(joined > cells * 0.8, city.name .. ": most cells walk on to a neighbour, " .. joined .. " of " .. cells)
    ok(cells > 1500, city.name .. ": the grid covers the floor, " .. cells .. " cells")
    ok(upper > 50 and upper < cells / 5, city.name .. ": a second layer only where floors lie over one another, " .. upper)
    eq(#grid.flip % 2, 0, city.name .. ": flip points are pairs")
    for i = 1, #grid.flip, 2 do
        local _, _, row, col, layer = RC.Spot(grid, grid.flip[i], grid.flip[i + 1])
        ok(row and RC.Cell(grid, row, col, 1), city.name .. ": a flip point stands over two floors")
        eq(layer, grid.stand == 2 and 0 or 1, city.name .. ": and on the other one")
    end
end
eq(count, 3, "Stormwind, Ironforge and Undercity")

local function Text(cells)
    local digits, out = {}, {}
    for c = 35, 126 do
        if c ~= 92 and c ~= 93 then digits[#digits + 1] = string.char(c) end
    end
    for i = 1, #cells, 2 do out[#out + 1] = digits[cells[i] + 1] .. digits[cells[i + 1] + 1] .. digits[1] end
    return table.concat(out)
end
local fake = {
    inner = 1.15, base = 1.3, hubs = { { wx = 5, wy = 5 }, { wx = 105, wy = 5 } }, dist = { 400 },
    grid = { size = 10, unit = 2, rings = 2, x = 0, y = 0, cols = { 0, 0, 10 }, rows = { Text({ 1, 0, 0, 0, 0, 0, 0, 0, 1, 20 }), Text({ 1, 5 }), Text({ 2, 0 }) } },
}
local hub, yards = RC.Bind(fake, 5, 5)
eq(hub .. " " .. yards, "1 0", "a point is bound by its grid cell")
hub, yards = RC.Bind(fake, 45, 5)
eq(hub .. " " .. yards, "1 40", "the cell holds the walk to the hub, in the grid's unit")
hub, yards = RC.Bind(fake, 15, 5)
eq(hub .. " " .. yards, "1 10", "an empty cell takes the neighbour with the shortest walk, the way to its middle added")
hub = RC.Bind(fake, 28, 28)
eq(hub, 1, "two cells away still counts")
hub, yards = RC.Bind(fake, 105, 75)
eq(hub .. " " .. yards, "2 " .. 70 * 1.15, "farther from the floor: the nearest hub by the line, times the inner factor")
eq(RC.Yards(fake, 5, 5, 105, 25), 400, "a wall between two hubs: the hub walk")
eq(RC.Yards(fake, 5, 15, 105, 25), 390, "less the walks to the hubs at least")
fake.dist[1] = 100
eq(RC.Yards(fake, 45, 5, 105, 25), Line(45, 5, 105, 25) * 1.3, "an open square: the line times the base factor inside the hub bounds")
eq(RC.Yards(fake, 5, 15, 5, 5), 10, "at one hub: no more than the two walks to it, never under the line")
eq(RC.Yards(fake, 5, 15, 105, 25), RC.Yards(fake, 105, 25, 5, 15), "the same both ways")
local grid = fake.grid
grid.upper = { cols = { [2] = 0 }, rows = { [2] = Text({ 2, 7 }) } }
eq(table.concat({ RC.Bind(fake, 5, 15) }, " "), "1 10", "a point over two floors stands on the lower one")
grid.stand, grid.reach, grid.flip = 2, 4, { 8, 18 }
eq(table.concat({ RC.Bind(fake, 2, 12) }, " "), "2 14", "or on the upper one where the city says so")
eq(table.concat({ RC.Bind(fake, 5, 5) }, " "), "1 0", "a cell with one floor has only that")
eq(table.concat({ RC.Bind(fake, 6, 16) }, " "), "1 10", "a flip point and what stands within reach of it takes the other floor")
eq(select(5, RC.Spot(grid, 2, 12)), 1, "Spot names the layer")
fake.grid = nil
eq(select(2, RC.Bind(fake, 5, 15)), 10 * 1.15, "without a grid every point takes the nearest hub by the line")

local walks = {
    { 1453, "Highlord Bolvar Fordragon", 329, -8440, 130, 122 },
    { 1453, "Archmage Malin", 845, -9009, 99, 82 },
    { 1453, "Sheldras Moontree", 1100, -8776, 137, 141 },
    { 1453, "Furen Longbeard", 600, -8427, 129, 129 },
    { 1453, "Master Mathias Shaw", 362, -8815, 121, 53 },
    { 1453, "Archbishop Benedictus", 849, -8523, 119, 133 },
    { 1455, "High Priest Rohan", -909, -4612, 64, 68 },
    { 1455, "Gerrig Bonegrip", -1115, -4599, 79, 83 },
    { 1455, "Prospector Stormpike", -1304, -4631, 96, 101 },
    { 1455, "High Tinker Mekkatorque", -1257, -4828, 75, 75 },
    { 1455, "Kelv Sternhammer", -1270, -5048, 67, 73 },
    { 1455, "King Magni Bronzebeard", -1023, -4866, 54, 33 },
    { 1455, "Officer Ironbeard", -1055.5, -4814.5, 43, 44 },
    { 1455, "Thom Filch", -968.0, -4804.0, 112, 36 },
    { 1455, "Afadra Dunwall", -974.6, -4823.7, 108, 33 },
    { 1458, "Father Lankester", 400, 1776, 131, 36 },
    { 1458, "Bethor Iceshard", 67, 1766, 129, 38 },
    { 1458, "Mennet Carkad", 72, 1436, 124, 88 },
    { 1458, "Master Apothecary Faranell", 405, 1434, 141, 89 },
    { 1458, "Lady Sylvanas Windrunner", 316, 1290, 165, 111 },
    { 1458, "Elder Darkcore", 233.9, 1633.3, 39, 46 },
    { 1458, "Innkeeper Norman", 223.3, 1635.4, 73, 46 },
}
for _, w in ipairs(walks) do
    local city = cities[w[1]]
    local gate = Gates(w[1])[1]
    local walk = RC.Yards(city, gate.wx, gate.wy, w[3], w[4])
    local line = Line(gate.wx, gate.wy, w[3], w[4])
    ok(walk >= line, w[2] .. ": never under the line")
    ok(math.abs(walk / SPEED - w[5]) < 1.5, w[2] .. " from the gate: " .. walk / SPEED)
    ok(math.abs(line * DETOUR / SPEED - w[6]) < 1.5, w[2] .. " by the zone rule: " .. line * DETOUR / SPEED)
end

eq(select(5, RC.Spot(cities[1455].grid, -1055.5, -4814.5)), 1, "Officer Ironbeard stands in the upper city, over Old Ironforge")
eq(select(5, RC.Spot(cities[1455].grid, -968.0, -4804.0)), 0, "Thom Filch stands by the Hall of Thanes portal, on the lower floor of Old Ironforge")
eq(select(5, RC.Spot(cities[1458].grid, 233.9, 1633.3)), 1, "Elder Darkcore stands in the ruins by his sourced height")
eq(select(5, RC.Spot(cities[1458].grid, 223.3, 1635.4)), 0, "and the innkeeper ten yards off in the Trade Quarter under them")

local function Plan()
    local g = Gates(1453)[1]
    local gx, gy = g.wx, g.wy
    Start(EASTERN, 1429, gx, gy - 60)
    local stop = Stop(1453, 329, -8440)
    eq(TV.Plan({ stop }, {}).routed, 1)
    local crossed, took = Through()
    return took, crossed, stop
end
local took, crossed, stop = Plan()
eq(K.walked, RZ.Walk, "the plan walks through the terrain and city models")
eq(stop.regions, nil, "a stop inside Stormwind has no region")
eq(crossed[1453], "gate", "it is reached through the Stormwind gate")
local kept = ns.Data.Cities
ns.Data.Cities = nil
local plain = Plan()
ns.Data.Cities = kept
ok(math.abs((took - plain) - (130 - 122)) < 2, "the keep is " .. took - plain .. " s farther than the zone rule had it")
K.settings.terrainPaths = false
local off = Plan()
K.settings.terrainPaths = true
ok(off < took - 5, "with terrain paths off the zone rule plans: " .. off)

local function Sewer(ux, uy)
    local sx, sy = ToWorld(1420, 0.5414, 0.7577)
    local cx, cy = ToWorld(1458, ux, uy)
    Start(EASTERN, 1420, sx, sy)
    eq(TV.Plan({ Stop(1458, cx, cy) }, {}).routed, 1)
    local _, seconds = Through()
    return seconds
end
local list, at = K.gateData.list, nil
for i, g in ipairs(list) do
    if g.name == "Undercity sewer" then at = i end
end
local bySewer, toTrade = Sewer(0.46, 0.44), Sewer(0.66, 0.44)
local sewer = table.remove(list, at)
local byLifts, tradeByLifts = Sewer(0.46, 0.44), Sewer(0.66, 0.44)
table.insert(list, at, sewer)
ok(math.abs(bySewer - 101) < 2 and math.abs(byLifts - 164) < 2, "from the Silverpine road the west canal is nearer through the sewer: " .. bySewer .. " against " .. byLifts)
ok(math.abs(toTrade - 132) < 2 and math.abs(tradeByLifts - 151) < 2, "and so is the Trade Quarter, the lifts' ride and the ruins counted: " .. toTrade .. " against " .. tradeByLifts)

local function Ride(continent, fromZone, fx, fy, toZone, tx, ty)
    local sx, sy = ToWorld(fromZone, fx, fy)
    local cx, cy = ToWorld(toZone, tx, ty)
    Start(continent, fromZone, sx, sy)
    eq(TV.Plan({ Stop(toZone, cx, cy) }, {}).routed, 1)
    local _, seconds = Through()
    return seconds
end
local rides = {
    { "Brill to the Trade Quarter, down the ruins and a lift", EASTERN, 1420, 0.61, 0.52, 1458, 0.66, 0.44, 139 },
    { "Bloodhoof Village up the south lift", 1414, 1412, 0.47, 0.58, 1456, 0.45, 0.60, 194 },
    { "north Mulgore up the north lift", 1414, 1412, 0.40, 0.25, 1456, 0.50, 0.35, 78 },
    { "the Barrens down the Great Lift", 1414, 1413, 0.445, 0.85, 1441, 0.33, 0.30, 134 },
}
for _, r in ipairs(rides) do
    local seconds = Ride(r[2], r[3], r[4], r[5], r[6], r[7], r[8])
    ok(math.abs(seconds - r[9]) < 2, r[1] .. ": " .. seconds)
end
local platforms = { ["Great Lift"] = { -1838.6, -4668.1 }, ["Thunder Bluff south lift"] = { 187.5, -1297.3 }, ["Thunder Bluff north lift"] = { -38.8, -1032.7 }, ["Freewind Post lift"] = { -2489.4, -5382.5 } }
local lifts = 0
for _, link in ipairs(ns.Terrain[1414].links) do
    if link[8]:find("[Ll]ift") then
        lifts = lifts + 1
        ok(link[7] >= Line(link[3], link[4], link[5], link[6]) + 122, link[8] .. " costs its line and the ride")
        local car = platforms[link[8]]
        ok(Line(link[5], link[6], car[1], car[2]) < 25, link[8] .. ": the lower end is the ground under the cars")
        ok(Line(link[3], link[4], car[1], car[2]) < 55, link[8] .. ": the upper end is the nearest ground on top")
    end
end
eq(lifts, 4, "the Great Lift, the two Thunder Bluff lifts and Freewind Post's")

local outside = { wx = 0, wy = 0, instance = 0, zones = { 1429 } }
local inside = { wx = 329, wy = -8440, instance = 0, zones = { 1453 } }
eq(RC.Walk(outside, inside), nil, "no city walk between a city and another zone")
eq(RC.Walk(inside, { wx = 0, wy = 0, instance = 1, zones = { 1453 } }), nil, "nor across instances")
eq(RC.Walk({ wx = 0, wy = 0, instance = 0 }, inside), nil, "nor for a vertex without zones")
K.Done()
