local K = setfenv(loadfile(".tools/tests/routeterrain_kit.lua"), getfenv(1))()
local KALIMDOR, EASTERN = 1414, 1415
local TV, RT = ns.RouteTravel, ns.RouteTerrain
local gateData, gatePoints, settings = K.gateData, K.gatePoints, K.settings
local ToWorld, Start, Stop, Count, Through, Line, Tally = K.ToWorld, K.Start, K.Stop, K.Count, K.Through, K.Line, K.Tally
local SPEED, DETOUR = 7, 1.3
local kalimdor, eastern = ns.Terrain[KALIMDOR], ns.Terrain[EASTERN]
eq(#gatePoints, #gateData.list, "every gate has a world point")
local used, blocked, links, kInfo = Tally(kalimdor)
eq(used, 53, "Kalimdor portals used"); eq(blocked, 14, "Kalimdor portals blocked"); eq(links, 27)
local eInfo
used, blocked, links, eInfo = Tally(eastern)
eq(used, 84, "Eastern Kingdoms portals used"); eq(blocked, 19, "Eastern Kingdoms portals blocked"); eq(links, 13)
local function Yards(c, i)
    local p, best = c.portals[i], math.huge
    for _, g in ipairs(gatePoints) do
        local za, zb = c.zones[p[1]], c.zones[p[2]]
        if g.river and ((g.zones[1] == za and g.zones[2] == zb) or (g.zones[1] == zb and g.zones[2] == za)) then return 0 end
        if g.instance == c.instance and ((g.zones[1] == za and g.zones[2] == zb) or (g.zones[1] == zb and g.zones[2] == za)) then
            best = math.min(best, math.sqrt((g.wx - p[3]) ^ 2 + (g.wy - p[4]) ^ 2))
        end
    end
    return best
end
for _, c in ipairs({ kalimdor, eastern }) do
    local info = RT.Info(c, gateData, gatePoints)
    for i in pairs(info.portals) do
        local yards = Yards(c, i)
        ok(yards == math.huge or yards <= RT.GATE_RANGE, "every open portal between two zones lies near a gate of the pair, or on a river border: " .. yards)
    end
    for _, g in ipairs(gateData.list) do
        if gateData.zones[g.a].continent == (c == kalimdor and KALIMDOR or EASTERN) and g.name ~= "Stormwind gate"
            and g.name ~= "Ironforge gate" and g.a ~= 1458 then
            ok(RT.Joins(info, g.a, g.b), "closing far portals disconnects no listed pair: " .. g.name)
        end
    end
end
local beside, zeroPortals = {}, 0
for _, p in ipairs(kalimdor.portals) do
    for k = 1, 2 do
        local region = p[k]
        if kalimdor.zones[region] == 0 then
            beside[region] = beside[region] or {}
            beside[region][kalimdor.zones[p[3 - k]]] = true
        end
    end
end
for i, p in ipairs(kalimdor.portals) do
    local za, zb = kalimdor.zones[p[1]], kalimdor.zones[p[2]]
    ok(not ((za == 1439 and zb == 1438) or (za == 1438 and zb == 1439)), "no ground joins Darkshore and Teldrassil")
    if za == 0 or zb == 0 then
        local zero = beside[za == 0 and p[1] or p[2]]
        zeroPortals = zeroPortals + 1
        eq(kInfo.portals[i], not (zero[1451] and zero[1446]) or nil, "only the ground joining Tanaris and Silithus is closed: portal " .. i)
    end
end
ok(zeroPortals > 4, "zone-less regions are checked")
local kept = {}
for _, g in ipairs(gateData.list) do
    local c = gateData.zones[g.a].continent == KALIMDOR and kalimdor or eastern
    if not RT.Joins(RT.Info(c, gateData, gatePoints), g.a, g.b) then kept[#kept + 1] = g.name end
end
table.sort(kept)
eq(table.concat(kept, ", "), "Ironforge gate, Stormwind gate, Undercity lifts, Undercity sewer", "the gates the terrain does not replace")
ok(not eInfo.zones[1453] and not eInfo.zones[1455] and not eInfo.zones[1458], "the three cities have no connected region")

Start(KALIMDOR, 1449, -1300, -7300)
local needles = Stop(1441, -2400, -5400)
local plan = TV.Plan({ needles }, {})
eq(plan.routed, 1, "Un'Goro to Thousand Needles is planned")
ok(needles.regions and needles.zones[1] == 1441, "the stop keeps its region")
ok(K.walked == ns.RouteZones.Walk, "the terrain model is in use")
ok(Count("portal") == 53 and Count("link") == 54, "Kalimdor's open nodes are vertices")
eq(Count("gate"), 0, "no gate of Kalimdor is needed")
for _, v in ipairs(K.seen) do ok(v.instance == 1, "only the continent in the graph gets nodes") end
local crossed, seconds = Through()
ok(crossed[1449] and crossed[1446] and crossed[1441], "the walk leaves the crater into Tanaris and enters the Needles from it")
for zone in pairs(crossed) do ok(zone == 1449 or zone == 1446 or zone == 1441, "no other zone is crossed: " .. zone) end
ok(seconds > Line(-1300, -7300, -2400, -5400) * DETOUR / SPEED * 1.5, "far longer than the old straight estimate")
eq(plan.route[1].time, seconds)
eq(#plan.route[1].steps, 1, "one ground step")
eq(plan.route[1].steps[1].to, needles, "the step ends at the stop, not at a node")

settings.terrainPaths = false
local off = TV.Plan({ needles }, {})
eq(K.walked, nil, "switched off: the zone crossing model plans")
eq(needles.regions, nil, "switched off: no region is kept from the earlier plan")
eq(Count("portal") + Count("link"), 0, "switched off: no terrain nodes")
eq(off.routed, 1)
settings.terrainPaths = true
TV.Plan({ needles }, {})
ok(K.walked == ns.RouteZones.Walk and needles.regions ~= nil, "switched on again")
local kept1414 = ns.Terrain[KALIMDOR]
ns.Terrain[KALIMDOR] = nil
TV.Plan({ needles }, {})
eq(K.walked, nil, "a continent without terrain data plans as before")
ns.Terrain[KALIMDOR] = kept1414

K.taxi = {
    [39] = { name = "Gadgetzan", faction = 1, wx = -3736, wy = -7223, continent = KALIMDOR },
    [31] = { name = "Thalanaar", faction = 1, wx = -777, wy = -4491, continent = KALIMDOR },
    [79] = { name = "Marshal's Refuge", faction = 2, wx = -1145, wy = -6116, continent = KALIMDOR },
}
K.known = { [39] = true, [31] = true, [79] = true }
Start(KALIMDOR, 1446, -3736, -7223)
needles = Stop(1441, -2400, -5400)
plan = TV.Plan({ needles }, {})
eq(plan.routed, 1, "Tanaris to Thousand Needles is planned")
for _, step in ipairs(plan.route[1].steps) do
    if step.kind == "flight" then ok(step.hops[#step.hops] ~= 79, "never flies to Marshal's Refuge to walk up the cliffs") end
    ok(step.from.kind ~= "portal" and step.to.kind ~= "portal" and step.from.kind ~= "link" and step.to.kind ~= "link", "a node is never a step end")
end
local refuge
for _, v in ipairs(K.seen) do if v.kind == "taxi" and v.id == 79 then refuge = v end end
eq(refuge and refuge.zones[1], 1449, "Marshal's Refuge stands on the crater floor")
local floor = refuge.regions[1]
local stored, measured = kalimdor.dist[floor], 0
eq(refuge.fixed, stored[1][3], "a taxi node is a distance node of its region")
for _, v in ipairs(K.seen) do
    if v.node and v.regions[1] == floor or v.node and v.regions[2] == floor then
        local at = v.node == stored[1][1] and 2 or 3
        eq(RT.Walk(refuge, v), stored[2][at], "and walks to a crossing of its region by the stored distance")
        ok(stored[2][at] + 2 >= Line(refuge.wx, refuge.wy, v.wx, v.wy), "which is at least the straight line")
        measured = measured + 1
    end
end
eq(measured, 2, "both crossings of the crater floor are measured")
local plain = { wx = refuge.wx, wy = refuge.wy, regions = refuge.regions, terrain = refuge.terrain }
for _, v in ipairs(K.seen) do
    if v.node and (v.regions[1] == floor or v.regions[2] == floor) then
        ok(RT.Walk(plain, v) ~= RT.Walk(refuge, v), "a stop at the same place keeps the line estimate")
    end
end
K.taxi, K.known = {}, {}

Start(KALIMDOR, 1439, 500, 6400)
local dolanaar = Stop(1438, 960, 9850)
plan = TV.Plan({ dolanaar }, {})
local teldrassil = RT.Region(kalimdor, 960, 9850)
ok(kInfo.live[teldrassil] and kalimdor.zones[teldrassil] == 1438, "the Teldrassil stop stands on a connected region")
eq(plan.routed, 1, "a stop behind a blocked crossing is still planned")
eq(dolanaar.regions, nil, "by release, not by walking the blocked crossing")
eq(dolanaar.zones, nil)

Start(EASTERN, 1429, 62, -9464)
local trade = Stop(1453, 630, -8830)
plan = TV.Plan({ trade }, {})
eq(plan.routed, 1, "a stop in Stormwind is planned")
eq(trade.regions, nil, "Stormwind keeps the zone rules")
eq(trade.zones and trade.zones[1], 1453, "and is not released")
eq(Count("gate"), 4, "the four city gates are the only gate vertices")
local stormwind
for _, v in ipairs(K.seen) do
    if v.kind == "gate" then
        local region = v.regions and v.regions[1]
        local outside = { ["Stormwind gate"] = 1429, ["Ironforge gate"] = 1426, ["Undercity lifts"] = 1420, ["Undercity sewer"] = 1420 }
        eq(region and eastern.zones[region], outside[v.name], "a city gate is bound to the connected region it stands on: " .. v.name)
        if v.name == "Stormwind gate" then stormwind = v end
    end
end
crossed, seconds = Through()
eq(crossed[1453], "gate", "Stormwind is entered through its gate")
local gx, gy = ToWorld(1429, 0.3233, 0.4986)
local toGate = RT.Walk(K.seen[1], stormwind)
ok(toGate >= Line(62, -9464, gx, gy) and toGate < Line(62, -9464, gx, gy) * 1.5, "the walk to the gate follows the ground: " .. toGate)
ok(math.abs(seconds - (toGate + ns.RouteCities.Walk(stormwind, K.seen[2])) / SPEED) < 1e-6, "start to the gate to the stop")
local park = Stop(1453, 850, -8520)
ok(RT.Region(eastern, 850, -8520) ~= nil, "the park has ground of its own")
TV.Plan({ park }, {})
eq(park.regions, nil, "Stormwind ground nothing reaches binds no stop")
eq(park.zones and park.zones[1], 1453)

local sx, sy = ToWorld(1411, 0.56, 0.75)
local rx, ry = ToWorld(1413, 0.62, 0.37)
Start(KALIMDOR, 1411, sx, sy)
local ratchet = Stop(1413, rx, ry)
plan = TV.Plan({ ratchet }, {})
ok(ratchet.regions ~= nil and plan.routed == 1, "south Durotar to Ratchet is K.walked on terrain")
local bridgeX, bridgeY = ToWorld(1411, 0.3720, 0.4300)
local _, across, onPath = Through()
local crossings = 0
for _, v in ipairs(onPath) do
    if v.kind == "portal" then
        crossings = crossings + 1
        ok(Line(v.wx, v.wy, bridgeX, bridgeY) > RT.GATE_RANGE, "the Southfury River is swum far from its bridge: the border is a river")
    end
end
eq(crossings, 1, "one crossing")
ok(across < Line(sx, sy, rx, ry) * DETOUR / SPEED * 1.25, "so the walk stays close to the straight line")
local function Open(c, info, a, b)
    local open, all = 0, 0
    for i, p in ipairs(c.portals) do
        local za, zb = c.zones[p[1]], c.zones[p[2]]
        if (za == a and zb == b) or (za == b and zb == a) then
            all = all + 1
            if info.portals[i] then open = open + 1 end
        end
    end
    return open, all
end
local riverOpen, riverAll = Open(kalimdor, kInfo, 1411, 1413)
eq(riverOpen, 6, "every Durotar - Barrens portal is open"); eq(riverAll, 6)
riverOpen, riverAll = Open(eastern, eInfo, 1429, 1431)
eq(riverOpen, 7, "every Elwynn - Duskwood portal is open"); eq(riverAll, 7)

local function Beside(c, region, x, y)
    local best, bx, by = -1, nil, nil
    for dr = -8, 8 do
        for dc = -8, 8 do
            local px, py = x + dc * c.cell, y + dr * c.cell
            if RT.Region(c, px, py) == region and dr * dr + dc * dc > best then best, bx, by = dr * dr + dc * dc, px, py end
        end
    end
    return bx, by
end
local function Crossing(name, continent)
    local c = continent == KALIMDOR and kalimdor or eastern
    local gate
    for _, g in ipairs(gatePoints) do if g.name == name then gate = g end end
    local info, portal, yards = RT.Info(c, gateData, gatePoints), nil, math.huge
    for i, p in ipairs(c.portals) do
        local za, zb = c.zones[p[1]], c.zones[p[2]]
        local d = Line(gate.wx, gate.wy, p[3], p[4])
        if info.portals[i] and d < yards and ((za == gate.zones[1] and zb == gate.zones[2]) or (za == gate.zones[2] and zb == gate.zones[1])) then
            portal, yards = p, d
        end
    end
    ok(portal ~= nil and yards < 150, name .. ": an open portal lies at the gate point: " .. yards)
    local ax, ay = Beside(c, portal[1], portal[3], portal[4])
    local bx, by = Beside(c, portal[2], portal[3], portal[4])
    Start(continent, c.zones[portal[1]], ax, ay)
    local stop = Stop(c.zones[portal[2]], bx, by)
    local crossing = TV.Plan({ stop }, {})
    eq(crossing.routed, 1, name .. ": planned")
    ok(stop.regions ~= nil, name .. ": K.walked on terrain, not released")
    local zones, _, nodes = Through()
    ok(#nodes >= 1 and zones[gate.zones[1]] and zones[gate.zones[2]], name .. ": the walk crosses the pair")
    for _, v in ipairs(nodes) do
        ok(v.kind == "portal" and #v.zones == 2 and Line(v.wx, v.wy, gate.wx, gate.wy) <= RT.GATE_RANGE, name .. ": only through portals of the pair near the gate")
    end
    return stop, bx, by, portal
end
local _, _, _, pathPortal = Crossing("Dustwallow south path", KALIMDOR)
Crossing("Wheeler's Grange swim", EASTERN)
Crossing("Lordamere Lake swim", EASTERN)
local _, vx, vy = Crossing("Valley of Bones", KALIMDOR)
Crossing("Dustwallow path west branch", KALIMDOR)
local pathOpen, pathAll = Open(kalimdor, kInfo, 1445, 1441)
eq(pathOpen, 4, "every Dustwallow - Thousand Needles portal is open"); eq(pathAll, 4)
local marsh = kalimdor.zones[pathPortal[1]] == 1445 and pathPortal[1] or pathPortal[2]
local path = pathPortal[1] + pathPortal[2] - marsh
local toTanaris = 0
for i, p in ipairs(kalimdor.portals) do
    local other = (p[1] == path and p[2]) or (p[2] == path and p[1])
    if other and kalimdor.zones[other] == 1446 then
        toTanaris = toTanaris + 1
        eq(kInfo.portals[i], nil, "the path's Tanaris portals stay closed: no gate there")
    end
end
eq(toTanaris, 2, "the path reaches Tanaris twice")
local function AlongPath(name, startMap, fromX, fromY, stopMap, tx, ty)
    Start(KALIMDOR, startMap, fromX, fromY)
    local stop = Stop(stopMap, tx, ty)
    eq(TV.Plan({ stop }, {}).routed, 1, name .. ": planned")
    ok(K.seen[1].regions ~= nil and K.seen[1].regions[1] == marsh and stop.regions ~= nil, name .. ": from Dustwallow's main region, on terrain")
    local zones, took, nodes = Through()
    local along = 0
    for _, v in ipairs(nodes) do
        if v.kind == "portal" and (v.regions[1] == path or v.regions[2] == path) then along = along + 1 end
    end
    ok(along >= 2, name .. ": in and out of the path's region")
    eq(zones[1413], nil, name .. ": not around through the Barrens")
    ok(took < Line(fromX, fromY, tx, ty) * DETOUR / SPEED * 1.25, name .. ": close to the straight line: " .. took)
end
AlongPath("Dustwallow coast to Freewind Post", 1445, -4573, -4467, 1441, -2416, -5409)
do
    local fromX, fromY = ToWorld(1445, 0.66, 0.48)
    local tx, ty = ToWorld(1446, 0.51, 0.28)
    AlongPath("Theramore to Gadgetzan", 1445, fromX, fromY, 1446, tx, ty)
end
settings.terrainPaths = false
local inside = Stop(2652, vx, vy)
plan = TV.Plan({ inside }, {})
eq(plan.routed, 1, "zone gates alone: a Shen'dralas stop is planned")
eq(inside.zones and inside.zones[1], 2652, "zone gates alone: it is not released")
local viaGate = Through()
eq(viaGate[2652], "gate", "zone gates alone: Shen'dralas is entered through the Valley of Bones")
settings.terrainPaths = true

local kx, ky = ToWorld(1426, 0.47, 0.52)
local tx, ty = ToWorld(1432, 0.35, 0.47)
Start(EASTERN, 1426, kx, ky)
local thelsamar = Stop(1432, tx, ty)
plan = TV.Plan({ thelsamar }, {})
eq(plan.routed, 1, "Kharanos to Thelsamar is planned")
ok(K.seen[1].regions ~= nil and thelsamar.regions ~= nil, "Kharanos and Thelsamar both stand on connected regions")
local passZones, _, passNodes = Through()
eq(#passNodes, 2, "Dun Morogh to Loch Modan: the two ends of one pass")
ok(passNodes[1].kind == "link" and passNodes[1].name == "South Gate Pass" and passZones[1426] and passZones[1432], "through the South Gate Pass")
local forge = Stop(1455, ToWorld(1455, 0.5, 0.5))
Start(EASTERN, 1432, tx, ty)
plan = TV.Plan({ forge }, {})
eq(plan.routed, 1, "Loch Modan to Ironforge is planned")
eq(forge.zones and forge.zones[1], 1455, "the Ironforge stop is not released")
passZones = Through()
ok(passZones[1455] == "gate" and passZones[1432] == "link", "over a pass and through the Ironforge gate")

Start(KALIMDOR, 1446, -3736, -7223)
local sea = Stop(1446, -5600, -9900)
eq(RT.Region(kalimdor, -5600, -9900), nil, "open sea has no region")
plan = TV.Plan({ sea }, {})
eq(plan.routed, 1, "a stop on unknown ground is routed")
eq(sea.regions, nil); eq(sea.zones and sea.zones[1], 1446, "it keeps its zone and is not released")
ok(math.abs(plan.route[1].time - Line(-3736, -7223, -5600, -9900) * DETOUR / SPEED) < 1e-6, "K.walked inside its zone as before")
local times = TV.TravelTimes({ { mapID = 1441, x = -2400, y = -5400 }, { mapID = 1438, x = 960, y = 9850 } }, {})
ok(times[1] < math.huge and times[2] < math.huge, "travel times never cut a point off")

K.Done()
