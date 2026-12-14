local K = setfenv(loadfile(".tools/tests/routeterrain_kit.lua"), getfenv(1))()
local EASTERN, KALIMDOR = 1415, 1414
local TV, RT, RG = ns.RouteTravel, ns.RouteTerrain, ns.RouteTerrainGrid
local ToWorld, Start, Stop, Through = K.ToWorld, K.Start, K.Stop, K.Through
local eastern, kalimdor = ns.Terrain[EASTERN], ns.Terrain[KALIMDOR]
local info = RT.Info(eastern, K.gateData, K.gatePoints)

local function Walk(continent, fromMap, fx, fy, toMap, tx, ty)
    local ax, ay = ToWorld(fromMap, fx, fy)
    local bx, by = ToWorld(toMap, tx, ty)
    Start(continent, fromMap, ax, ay)
    local stop = Stop(toMap, bx, by)
    eq(TV.Plan({ stop }, {}).routed, 1)
    local _, took, through = Through()
    return stop, took, through, RT.Region(continent == EASTERN and eastern or kalimdor, bx, by)
end
local function Names(through)
    local out = {}
    for _, v in ipairs(through) do out[v.name] = v.kind end
    return out
end

local book, _, through, raw = Walk(EASTERN, 1432, 0.35, 0.47, 1432, 0.774, 0.14)
ok(raw and not info.live[raw], "the Loch Modan book spot stands on a ledge nothing reaches")
ok(book.regions and info.live[book.regions[1]] and eastern.zones[book.regions[1]] == 1432, "and is bound to the zone's connected ground beside it")
eq(#through, 0, "so Thelsamar walks there inside one region")
local entrance = Walk(EASTERN, 1428, 0.65, 0.24, 1428, 0.311, 0.301)
ok(entrance.regions and eastern.zones[entrance.regions[1]] == 1428, "a point inside Blackrock Mountain binds to Burning Steppes ground within reach")
local far, _, _, none = Walk(EASTERN, 1428, 0.65, 0.24, 1428, 0.264, 0.2445)
ok(none == nil and far.regions == nil, "one with no ground of its zone within RT.REBIND cells keeps the zone rules")
local city = Walk(EASTERN, 1432, 0.35, 0.47, 1455, 0.76, 0.104)
eq(city.regions, nil, "a stop inside Ironforge is not bound to the mountain above it")
local reach = RT.REBIND
RT.REBIND = 0
book = Walk(EASTERN, 1432, 0.35, 0.47, 1432, 0.774, 0.14)
eq(book.regions, nil, "without the wider reach the book spot stays unbound")
RT.REBIND = reach

local _, took
_, took, through = Walk(KALIMDOR, 1438, 0.584, 0.94, 1457, 0.40, 0.45)
eq(Names(through)["Rut'theran Village portal"], "link", "Rut'theran Village reaches Darnassus through its portal")
ok(took < 90, "in about a minute: " .. took)
local function Hyjal(fromMap, fx, fy, tx, ty, terrain)
    K.settings.terrainPaths = terrain
    local _, seconds, crossed = Walk(KALIMDOR, fromMap, fx, fy, 2482, tx, ty)
    K.settings.terrainPaths = true
    return seconds, Names(crossed)
end
_, took, through = Walk(KALIMDOR, 1452, 0.61, 0.38, 2482, 0.55, 0.828)
eq(Names(through)["Darkwhisper Gorge tunnel"], "link", "Everlook reaches Bluebell through the Darkwhisper Gorge tunnel")
ok(math.abs(took - 690) < 15, "in about eleven and a half minutes: " .. took)
local alone, gates = Hyjal(1452, 0.61, 0.38, 0.55, 0.828, false)
eq(gates["Darkwhisper Gorge tunnel"], "gate", "and through its gate without the terrain")
ok(math.abs(alone - 620) < 15, "in about the same time: " .. alone)
_, took, through = Walk(KALIMDOR, 2482, 0.55, 0.828, 2482, 0.89, 0.32)
eq(Names(through)["Mount Hyjal ledge"], "link", "Bluebell reaches the Hyjal Summit entrance over the ledge between the zone's two regions")
ok(math.abs(took - 732) < 15, "in twelve and a half minutes along the road, not the seven and a half of the line: " .. took)
alone = Hyjal(2482, 0.55, 0.828, 0.89, 0.32, false)
ok(math.abs(alone - 309) < 15, "against five in a straight line without the terrain: " .. alone)
local kInfo = RT.Info(kalimdor, K.gateData, K.gatePoints)
local hyjal = 0
for region, zone in ipairs(kalimdor.zones) do
    if zone == 2482 then
        hyjal = hyjal + 1
        ok(kInfo.live[region], "a Mount Hyjal region is reachable")
    end
end
eq(hyjal, 2, "Mount Hyjal is two regions")
local function HyjalGround(x, y)
    local wx, wy = ToWorld(2482, x, y)
    return RT.Region(kalimdor, wx, wy)
end
local larger = HyjalGround(0.686, 0.44)
eq(HyjalGround(0.206, 0.717), larger, "Brerufa in Barkskin Burrow stands on the larger region, with Fayran Elthas")
eq(HyjalGround(0.709, 0.516), larger, "and so does the innkeeper at the Summit of Eternity")
ok(HyjalGround(0.733, 0.819) == HyjalGround(0.551, 0.825) and HyjalGround(0.551, 0.825) ~= larger, "Ketharas and Bluebell stand on the southern strip")
for _, p in ipairs(kalimdor.portals) do
    ok(kalimdor.zones[p[1]] ~= 2482 and kalimdor.zones[p[2]] ~= 2482, "no terrain portal leads into Mount Hyjal")
end
local function Ground(mapID, x, y)
    local wx, wy = ToWorld(mapID, x, y)
    return RT.Region(kalimdor, wx, wy)
end
local mojache, coast = Ground(1444, 0.75, 0.44), Ground(1444, 0.46, 0.45)
ok(mojache and mojache == coast, "Camp Mojache and the Feralas coast stand on one region")
local rects = dofile(".tools/tests/zone_rects.lua")
local BARRIERS = {
    [KALIMDOR] = { { 1438, 61, 16 }, { 1438, 81, 56 }, { 1442, 79, 74 }, { 1444, 61, 20 }, { 1444, 69, 28 }, { 1444, 56, 32 },
        { 1449, 51, -3 }, { 1446, 18, 66 } },
    [EASTERN] = { { 1423, 7, -1 }, { 1423, 6, 16 }, { 1423, 65, 82 }, { 1422, 46, 9 }, { 1417, 82, 64 }, { 1437, 92, 58 },
        { 1426, 66, 30 }, { 1432, 77, 14 }, { 1427, 40, 15 }, { 1434, 61, 18 }, { 1434, 57, 44 } },
}
local CLOSED = { ["1426:1437"] = true, ["1412:1444"] = true }
local APART = { ["1428:1429"] = true, ["1412:2652"] = true, ["1438:1439"] = true }
for continent, list in pairs(BARRIERS) do
    local c = continent == EASTERN and eastern or kalimdor
    local at = RT.Info(c, K.gateData, K.gatePoints)
    for _, b in ipairs(list) do
        local r = rects[b[1]]
        local region = RT.Region(c, r[1] + b[2] / 100 * r[2], r[3] + b[3] / 100 * r[4])
        ok(region and not at.live[region], "the step rule joins no ledge or rim to the ground below: " .. b[1] .. " " .. b[2] .. ", " .. b[3])
    end
    for i, p in ipairs(c.portals) do
        local za, zb = c.zones[p[1]], c.zones[p[2]]
        local key = math.min(za, zb) .. ":" .. math.max(za, zb)
        ok(not APART[key], "no ground joins " .. key)
        if CLOSED[key] then ok(not at.portals[i], "the contact of " .. key .. " stays closed") end
    end
end
_, took, through = Walk(EASTERN, 1431, 0.775, 0.445, 1419, 0.655, 0.245)
eq(Names(through)["Deadwind Pass bridge"], "link", "Darkshire to Nethergarde Keep crosses the Deadwind Pass bridge")
ok(math.abs(took - 406) < 15, "in under seven minutes, not the quarter of an hour around Redridge: " .. took)

local row, col = RG.Cell(eastern, -1285.4, -7818.75)
eq(RG.At(eastern, row, col), 0, "a lava pool is no ground")
eq(RG.Wet(eastern, row, col), false, "and no swim")

local function Portals(limit)
    local kept = RT.LONG_SWIM
    RT.LONG_SWIM = limit
    local open, live, at = {}, {}, RT.Info(eastern, K.gateData, K.gatePoints)
    for i in pairs(at.portals) do open[i] = true end
    for r in pairs(at.live) do live[r] = true end
    RT.LONG_SWIM = kept
    return open, live
end
local all, liveAll = Portals(1e6)
local open, live = Portals(RT.LONG_SWIM)
local closed, pairsClosed = 0, {}
for i in pairs(all) do
    if not open[i] then
        local p = eastern.portals[i]
        closed = closed + 1
        ok(eastern.swim[i][1] + eastern.swim[i][2] > RT.LONG_SWIM, "only a swim longer than the limit is closed")
        local a, b = K.gateData.zones[eastern.zones[p[1]]].name, K.gateData.zones[eastern.zones[p[2]]].name
        pairsClosed[a < b and a .. " - " .. b or b .. " - " .. a] = true
    end
end
eq(closed, 4, "four long swims are closed")
ok(pairsClosed["Arathi Highlands - Wetlands"] and pairsClosed["Stranglethorn Vale - Westfall"], "beside the Thandol Span and on the Westfall coast")
for r in pairs(liveAll) do ok(live[r], "no region loses its last way out") end
local cove
cove, took, through = Walk(EASTERN, 1417, 0.32, 0.82, 1417, 0.46, 0.46)
ok(cove.regions ~= nil and Names(through)["Faldir's Cove tunnel"] == "link", "Faldir's Cove reaches Refuge Pointe through its tunnel")
ok(math.abs(took - 264) < 15, "in about four and a half minutes: " .. took)
_, took, through = Walk(EASTERN, 1417, 0.32, 0.82, 1437, 0.48, 0.17)
ok(Names(through)["Faldir's Cove tunnel"] == "link" and Names(through)["Thandol Span"] == "link", "and Dun Modr by the tunnel and the Thandol Span, not by its long swim")
ok(math.abs(took - 349) < 15, "in under six minutes: " .. took)
_, _, through = Walk(EASTERN, 1417, 0.46, 0.46, 1437, 0.10, 0.58)
eq(Names(through)["Thandol Span"], "link", "Refuge Pointe to Menethil Harbor crosses the Thandol Span")
K.Done()
