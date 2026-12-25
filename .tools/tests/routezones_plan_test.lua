local KALIMDOR = 1
local rects = {
    [1414] = { 5000, -12000, -2000, -8000 },
    [1441] = { -800, -4400, -3900, -2000 },
    [1444] = { 3500, -4300, -3000, -2900 },
    [1446] = { -3600, -3000, -5900, -3000 },
    [1449] = { -900, -2700, -5900, -2000 },
    [1454] = { -3900, -1000, 2200, -1000 },
    [1413] = { -1000, -3500, 1200, -4700 },
}
local zoneOrder = { 1441, 1444, 1446, 1449, 1454, 1413 }

local function ToWorld(mapID, x, y)
    local r = rects[mapID]
    if r then return r[1] + x * r[2], r[3] + y * r[4], KALIMDOR end
end

local function FromWorld(mapID, wx, wy)
    local r = rects[mapID]
    if r then return (wx - r[1]) / r[2], (wy - r[3]) / r[4] end
end

local taxi = {
    [39] = { name = "Gadgetzan", faction = 1, wx = -3736, wy = -7223 },
    [40] = { name = "Gadgetzan", faction = 0, wx = -3782, wy = -7044 },
    [31] = { name = "Thalanaar", faction = 1, wx = -777, wy = -4491 },
    [30] = { name = "Freewind Post", faction = 0, wx = -2416, wy = -5409 },
    [79] = { name = "Marshal's Refuge", faction = 2, wx = -1145, wy = -6116 },
}

local real = {}
addon("Data/ZoneGates.lua")
local realData = ns.Data.ZoneGates
for _, g in ipairs(realData.list) do real[g.name] = g end
local function Gates(names, extraZones)
    local zones, list = {}, {}
    for _, id in ipairs(extraZones or {}) do zones[id] = { name = "Z" .. id, continent = 1414 } end
    for _, name in ipairs(names) do
        local g = assert(real[name], name)
        list[#list + 1] = g
        zones[g.a] = { name = "Z" .. g.a, continent = 1414 }
        zones[g.b] = { name = "Z" .. g.b, continent = 1414 }
    end
    ns.Data.ZoneGates = { continents = { [1414] = "Kalimdor" }, zones = zones, list = list }
end
local NEEDLES_GATES = { "Un'Goro ramp", "Shimmering Flats road", "Thalanaar road" }

local side, known = "Alliance", {}
local store = {}
ns.IS_FOREVER = true
ns.CharData = function(key) store[key] = store[key] or {}; return store[key] end
ns.Transports, ns.Teleports = {}, {}
_G.GetUnitSpeed = function() return 0, 7 end
_G.IsMounted = function() return false end
_G.UnitOnTaxi = function() return false end
_G.GetTime = function() return 0 end
_G.GetBindLocation = function() return "Inn" end
_G.C_Item = { GetItemCount = function() return 1 end }
_G.C_Container = { GetItemCooldown = function() return 0, 0 end }
_G.C_SpellBook = { IsSpellKnown = function() return true end }
_G.UnitFactionGroup = function() return side end
_G.Enum = { UIMapType = { Continent = 2, Zone = 3 }, FlightPathFaction = { Horde = 0, Alliance = 1, Neutral = 2 } }
_G.C_Map = {
    GetBestMapForUnit = function() return 1446 end,
    GetMapInfo = function(id)
        if id == 1414 then return { mapID = id, name = "Kalimdor", mapType = 2, parentMapID = 0 } end
        if rects[id] then return { mapID = id, name = "Z" .. id, mapType = 3, parentMapID = 1414 } end
        if id == 9999 then return { mapID = id, name = "Cave", mapType = 4, parentMapID = 1449 } end
    end,
    GetMapInfoAtPosition = function(continent, cx, cy)
        local wx, wy = ToWorld(continent, cx, cy)
        for _, id in ipairs(zoneOrder) do
            local x, y = FromWorld(id, wx, wy)
            if x >= 0 and x <= 1 and y >= 0 and y <= 1 then return { mapID = id } end
        end
    end,
}
_G.C_TaxiMap = {
    GetTaxiNodesForMap = function(mapID)
        local out = {}
        for id, node in pairs(taxi) do
            if known[id] then
                local x, y = FromWorld(mapID, node.wx, node.wy)
                out[#out + 1] = { nodeID = id, name = node.name, faction = node.faction, position = { x = x, y = y } }
            end
        end
        table.sort(out, function(a, b) return a.nodeID < b.nodeID end)
        return out
    end,
}

addon("Data/TaxiPaths.lua")
addon("Features/TurnInRoute/TurnInRouteGraph.lua"); addon("Features/TurnInRoute/RouteSearch.lua")
addon("Features/TurnInRoute/RouteZones.lua")
addon("Features/TurnInRoute/RouteTravel.lua")
ns.Transports = {}
local TV, G = ns.RouteTravel, ns.RouteGraph

local start = taxi[39]
local hbd = {
    GetWorldCoordinatesFromZone = function(_, x, y, mapID) return ToWorld(mapID, x, y) end,
    GetZoneCoordinatesFromWorld = function(_, wx, wy, mapID) return FromWorld(mapID, wx, wy) end,
    GetPlayerWorldPosition = function() return start.wx, start.wy, KALIMDOR end,
    GetAllMapIDs = function() return {} end,
}
TV.Init(hbd)

local seen
local GroundEdges = G.GroundEdges
G.GroundEdges = function(vertices, ...)
    seen = vertices
    return GroundEdges(vertices, ...)
end

ns.GetSettings = ns.GetSettings or function() return {} end
local function Plan(mapID, x, y)
    local stop = { mapID = mapID, x = x, y = y, zone = "Stop", quests = { "Book" }, questIds = { 1 } }
    return TV.Plan({ stop }, {})
end

local function Steps(plan)
    return plan.route[1] and plan.route[1].steps or {}
end

local function Flights(plan)
    local ends = {}
    for _, step in ipairs(Steps(plan)) do
        if step.kind == "flight" then ends[#ends + 1] = step.hops[#step.hops] end
    end
    return ends
end

local function NoGates(plan, label)
    for _, leg in ipairs(plan.route) do
        ok(leg.stop.kind ~= "gate", label .. ": a gate is never a stop")
        for _, step in ipairs(leg.steps) do
            ok(step.from.kind ~= "gate" and step.to.kind ~= "gate", label .. ": a gate is never a step end")
        end
    end
end

Gates(NEEDLES_GATES)
known = { [39] = true, [31] = true, [79] = true }
local plan = Plan(1441, 0.344, 0.401)
eq(plan.routed, 1, "the Needles stop is planned")
local flights = Flights(plan)
ok(#Steps(plan) > 0, "the plan has steps")
ok(flights[1] ~= 79, "never flies to Marshal's Refuge to walk up the cliffs: " .. tostring(flights[1]))
ok(#flights == 0 or (#flights == 1 and flights[1] == 31), "flies to Thalanaar or walks")
NoGates(plan, "Alliance")
local gates = 0
for _, v in ipairs(seen) do if v.kind == "gate" then gates = gates + 1 end end
eq(gates, 3, "every gate on the continent is a vertex")
eq(#seen, 2 + 3 + 3, "start, stop, three taxi nodes and three gates")
local steps = Steps(plan)
local last = steps[#steps]
eq(last and last.kind, "ground", "the plan ends on foot")
eq(last and last.to, plan.route[1].stop, "the ground step ends at the stop, not the gate")
for i = 2, #steps do
    ok(not (steps[i].kind == "ground" and steps[i - 1].kind == "ground"), "consecutive ground links merge into one step")
end

side = "Horde"
known = { [40] = true, [30] = true, [79] = true }
start = taxi[40]
plan = Plan(1441, 0.344, 0.401)
flights = Flights(plan)
eq(#flights, 1, "Horde takes one flight")
eq(flights[1], 30, "Horde flies to Freewind Post")
NoGates(plan, "Horde")

side = "Alliance"
known = { [39] = true, [31] = true, [79] = true }
start = taxi[39]
Gates({ "Un'Goro ramp" }, { 1441, 1444 })
plan = Plan(1441, 0.344, 0.401)
eq(plan.route[1] and plan.route[1].stop.zones, nil, "data gap: the gated stop with no gate is released")
eq(plan.unknown, 0, "data gap: the stop is located")
eq(plan.unreachable, 0, "data gap: the stop is still reachable")
eq(plan.routed, 1, "data gap: the stop is planned without zone rules")

Gates({ "Shimmering Flats road", "Great Lift", "Orgrimmar west gate" })
plan = Plan(1454, 0.5, 0.5)
eq(plan.route[1] and plan.route[1].stop.zones and plan.route[1].stop.zones[1], 1454, "the city stop is reached through gates, not released")
eq(plan.unreachable, 0, "a stop in Orgrimmar is reachable")
eq(plan.routed, 1, "a stop in Orgrimmar is planned")
NoGates(plan, "Orgrimmar")

Gates(NEEDLES_GATES)
local times = TV.TravelTimes({ { mapID = 1441, x = 0.344, y = 0.401 } }, {})
ok(times[1] < math.huge, "travel time to the Needles stop")
Gates({ "Un'Goro ramp" }, { 1441, 1444 })
times = TV.TravelTimes({ { mapID = 1441, x = 0.344, y = 0.401 } }, {})
ok(times[1] < math.huge, "data gap: travel time without zone rules")

Gates(NEEDLES_GATES)
local cave = { mapID = 9999, x = 0.5, y = 0.5, zone = "Cave", quests = { "Book" }, questIds = { 1 },
    entrance = { mapID = 1441, x = 0.344, y = 0.401, name = "Cave mouth" } }
plan = TV.Plan({ cave }, {})
eq(plan.routed, 1, "a stop placed through its entrance is planned")
eq(cave.zones and cave.zones[1], 1441, "the entrance gives the zone, not the instance map's parent")

known = {}
store.turnInRoute = { bind = { wx = -2200, wy = -6850, instance = KALIMDOR, name = "Inn" } }
ns.Teleports = { { spellID = 1, name = "Feralas", side = "A", reagent = 17031, instance = KALIMDOR, wx = 1700, wy = -4400 } }
Gates({ "Shimmering Flats road" }, { 1449, 1444 })
local inUngoro = { mapID = 1449, x = 0.5, y = 0.5, zone = "A", quests = { "A" }, questIds = { 1 } }
local inFeralas = { mapID = 1444, x = 0.5, y = 0.5, zone = "B", quests = { "B" }, questIds = { 2 } }
plan = TV.Plan({ inUngoro, inFeralas }, { hearth = true, teleports = true })
eq(plan.routed, 2, "stops reachable from the start but not from each other are both planned")
eq(plan.unreachable, 0, "no stop is dropped for an infinite stop-to-stop cost")
ok(plan.total < math.huge, "the route total is finite")
ok(not (inUngoro.zones and inFeralas.zones), "one of the cut-off stops is released")
store.turnInRoute, ns.Teleports = nil, {}

ns.Data.ZoneGates = realData
known = { [39] = true, [31] = true, [79] = true }
local needles = { mapID = 1441, x = 0.344, y = 0.401, zone = "Stop", quests = { "Book" }, questIds = { 1 } }
plan = TV.Plan({ needles }, {})
eq(plan.routed, 1, "real gate data: the Needles stop is planned")
eq(needles.zones and needles.zones[1], 1441, "real gate data: the Needles stop is not released")
local realFlights = Flights(plan)
for _, node in ipairs(realFlights) do ok(node ~= 79, "real gate data: no flight to Marshal's Refuge") end
gates = 0
for _, v in ipairs(seen) do if v.kind == "gate" then gates = gates + 1 end end
ok(gates > 3, "real gate data: every gate on a stubbed map is a vertex")
NoGates(plan, "real gate data")

Gates(NEEDLES_GATES)
rects[9998] = { -1600, -300, -5300, -300 }
known = { [39] = true, [31] = true, [79] = true }
local needlesPoint = { mapID = 1441, x = 0.344, y = 0.401 }
local alone = TV.TravelTimes({ needlesPoint }, {})
local withHub = TV.TravelTimes({ needlesPoint, { mapID = 9998, x = 0.5, y = 0.5 } }, {})
ok(withHub[2] < math.huge, "the stop in an ungated zone is reachable")
eq(withHub[1], alone[1], "a free stop between Marshal's Refuge and the Needles is no walk hub")
rects[9998] = nil

do
    addon("Data/Maps/Terrain.lua"); addon("Features/TurnInRoute/RouteTerrainGrid.lua")
    addon("Features/TurnInRoute/RouteTerrainField.lua"); addon("Features/TurnInRoute/RouteTerrainNear.lua"); addon("Features/TurnInRoute/RouteTerrain.lua")
    local settings = { terrainPaths = true }
    ns.GetSettings = function() return settings end
    ns.Data.ZoneGates = realData
    local stop = { mapID = 1441, x = 0.344, y = 0.401, zone = "Stop", quests = { "Book" }, questIds = { 1 } }
    local onTerrain = TV.Plan({ stop }, {})
    eq(onTerrain.routed, 1, "terrain: the Needles stop is planned")
    ok(stop.regions ~= nil, "terrain: the stop stands on a region and is not released")
    for _, node in ipairs(Flights(onTerrain)) do ok(node ~= 79, "terrain: no flight to Marshal's Refuge") end
    NoGates(onTerrain, "terrain")
    local nodes = 0
    for _, v in ipairs(seen) do
        ok(v.kind ~= "gate", "terrain: no Kalimdor gate is a vertex")
        if v.kind == "portal" or v.kind == "link" then nodes = nodes + 1 end
    end
    ok(nodes > 50, "terrain: portals and links are vertices")
    settings.terrainPaths = false
    local onGates = TV.Plan({ stop }, {})
    eq(stop.regions, nil, "switched off: the gate model plans the same stop")
    eq(onGates.routed, 1)
    ok(onGates.total ~= onTerrain.total, "the two models cost the walk differently")
    ns.Terrain, ns.GetSettings = nil, function() return {} end
end

G.GroundEdges = GroundEdges

local function Vertex() return { wx = 0, wy = 0, instance = 1, zones = { 1 } } end
local vs, edges = {}, {}
for i = 1, 15 do vs[i], edges[i] = Vertex(), {} end
for i = 2, 12 do edges[i][1] = { to = i + 1, time = 1, step = "ground" } end
edges[1] = { { to = 2, time = 1, step = "ground" }, { to = 14, time = 100, step = "hearth" }, { to = 15, time = 100, step = "teleport" } }
edges[14][1] = { to = 2, time = 1, step = "ground" }
local rebuilt = 0
local searches, path, total = ns.RouteZones.Order(vs, edges, 15, function() rebuilt = rebuilt + 1; return edges end)
local onPath = {}
for _, key in ipairs(path) do onPath[key] = true end
ok(onPath[14], "more than 12 keys: a stop greedy dead-ends on is placed where it fits")
eq(path[2], 14, "placed right after the start, before the stop it leads to")
ok(vs[14].zones and vs[13].zones and vs[2].zones, "placeable stops keep their zones")
eq(vs[15].zones, nil, "only the stop that fits nowhere is released")
eq(rebuilt, 1, "one rebuild after the release")
ok(total < math.huge and searches[1] ~= nil, "a finite order")

do
    addon("Features/TurnInRoute/RouteMix.lua")
    Gates(NEEDLES_GATES)
    known = { [39] = true, [31] = true, [79] = true }
    start = taxi[39]
    local function At(mapID, x, y, id)
        return { mapID = mapID, x = x, y = y, zone = "Z" .. id, quests = { "Q" .. id, "R" .. id }, questIds = { id, id + 100 } }
    end
    local mixed = TV.Plan({ At(1441, 0.344, 0.401, 1), At(1444, 0.5, 0.5, 2), At(1446, 0.4, 0.6, 3) }, {})
    eq(#mixed.route, 3, "three legs")
    local sum = 0
    for _, leg in ipairs(mixed.route) do
        ok(type(leg.time) == "number" and leg.time > 0, "every leg has a travel time")
        sum = sum + leg.time
    end
    ok(math.abs(sum - mixed.total) < 1e-6, "leg times sum to the plan total")
    local full = mixed.total
    local cap = ns.RouteMix.STOP_CAP
    ns.RouteMix.STOP_CAP = 2
    ns.RouteMix.Cap(mixed)
    ns.RouteMix.STOP_CAP = cap
    eq(#mixed.route, 2); eq(mixed.leftOut, 1); eq(mixed.leftOutQuests, 2)
    ok(mixed.total < full, "the total drops with the cut leg")
    eq(mixed.total, mixed.route[1].time + mixed.route[2].time, "the total is the kept legs' sum")
    eq(mixed.count, mixed.unknown + mixed.unreachable + mixed.routed + mixed.leftOutQuests, "every quest is accounted for")
end
