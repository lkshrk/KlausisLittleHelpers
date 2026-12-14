local _, ns = ...
local G = ns.RouteGraph

local TV = {}
ns.RouteTravel = TV

local WALK_SPEED = 7
local GROUND_DETOUR = 1.3
local TAXI_SPEED = 32
local BOAT_SPEED = 20
local MIN_TIMED_FLIGHT = 20
local FLIGHT_OVERHEAD = 20
local HEARTHSTONE = 6948
local MOUNT_SAMPLES = 5
local LANDING_RADIUS = 100

local HBD
local flightPlan, taxiTarget, taxiTargetAt
local continentOfInstance = {}

function TV.Init(hbd)
    HBD = hbd
end

function TV.PlayerPosition()
    if not HBD then return nil end
    return HBD:GetPlayerWorldPosition()
end

local function CharData()
    return ns.CharData("turnInRoute")
end

local Plain = ns.Plain.Number

local function RunSpeed()
    local _, run = GetUnitSpeed("player")
    return Plain(run) or 0
end

local function RecordMountSpeed()
    if not (IsMounted() and not UnitOnTaxi("player")) then return end
    local data, run = CharData(), RunSpeed()
    if run <= 0 then return end
    if type(data.mountSamples) ~= "table" then data.mountSamples = {} end
    local samples = data.mountSamples
    samples[#samples + 1] = run
    while #samples > MOUNT_SAMPLES do table.remove(samples, 1) end
    data.mountSpeed = math.max(unpack(samples))
end

local function GroundSpeed()
    RecordMountSpeed()
    return math.max(WALK_SPEED, RunSpeed(), CharData().mountSpeed or 0)
end

local function TaxiSpeed()
    return CharData().taxiSpeed or TAXI_SPEED
end

local function LandedAt(plan)
    local wx, wy, instance = HBD:GetPlayerWorldPosition()
    local dest = plan.destination
    if not (wx and dest and dest.instance == instance) then return false end
    local dx, dy = wx - dest.wx, wy - dest.wy
    return dx * dx + dy * dy <= LANDING_RADIUS * LANDING_RADIUS
end

local function OnLanded()
    local plan = flightPlan
    flightPlan = nil
    if not (plan and plan.started) or not LandedAt(plan) then return end
    local flown = GetTime() - plan.started - plan.delay
    if flown < MIN_TIMED_FLIGHT then return end
    local speed = plan.yards / flown
    if speed < 15 or speed > 80 then return end
    local data = CharData()
    local samples = math.min(data.taxiSamples or 0, 9)
    data.taxiSpeed = ((data.taxiSpeed or speed) * samples + speed) / (samples + 1)
    data.taxiSamples = samples + 1
end

local function WaitForTakeoff(plan, tries)
    if plan ~= flightPlan or plan.started then return end
    if UnitOnTaxi("player") then
        plan.started = GetTime()
    elseif tries > 0 then
        C_Timer.After(0.5, function() WaitForTakeoff(plan, tries - 1) end)
    else
        flightPlan, taxiTarget = nil, nil
    end
end

local function OnTakeTaxiNode(slot)
    flightPlan = nil
    local mapID = GetTaxiMapID()
    local nodeAt, nodeBySlot = {}, {}
    for _, node in ipairs(mapID and C_TaxiMap.GetAllTaxiNodes(mapID) or {}) do
        nodeAt[node.slotIndex], nodeBySlot[node.slotIndex] = Plain(node.nodeID), node
    end
    taxiTarget, taxiTargetAt = nodeAt[slot], GetTime()
    local yards, delay = 0, 0
    for route = 1, GetNumRoutes(slot) do
        local from, to = nodeAt[TaxiGetNodeSlot(slot, route, true)], nodeAt[TaxiGetNodeSlot(slot, route, false)]
        local path = from and to and ns.TaxiPaths[from] and ns.TaxiPaths[from][to]
        if not path then return end
        yards, delay = yards + path[1], delay + path[2]
    end
    local target = nodeBySlot[slot]
    local position = target and target.position
    local wx, wy, instance
    if position then wx, wy, instance = HBD:GetWorldCoordinatesFromZone(position.x, position.y, mapID) end
    if yards > 0 and wx then
        flightPlan = { yards = yards, delay = delay, destination = { wx = wx, wy = wy, instance = instance } }
        WaitForTakeoff(flightPlan, 20)
    end
end

local function OnHearthBound()
    local wx, wy, instance = HBD:GetPlayerWorldPosition()
    if wx then CharData().bind = { wx = wx, wy = wy, instance = instance, name = GetBindLocation() } end
end

local function HearthReady()
    local bind = CharData().bind
    if type(bind) ~= "table" or not bind.wx or bind.name ~= GetBindLocation() then return nil end
    if (Plain(C_Item.GetItemCount(HEARTHSTONE)) or 0) < 1 then return nil end
    local start, duration = C_Container.GetItemCooldown(HEARTHSTONE)
    start, duration = Plain(start), Plain(duration)
    if not (start and duration) then return nil end
    if start > 0 and start + duration > GetTime() then return nil end
    return bind
end

local function ShortcutFacts(opts)
    local known, reagents = {}, {}
    local side = UnitFactionGroup("player") == "Horde" and "H" or "A"
    if not (opts.hearth or opts.teleports) then
        return { knownSpells = known, reagents = reagents, side = side }
    end
    for _, teleport in ipairs(ns.Teleports or {}) do
        known[teleport.spellID] = C_SpellBook.IsSpellKnown(teleport.spellID) == true
        if reagents[teleport.reagent] == nil then
            reagents[teleport.reagent] = Plain(C_Item.GetItemCount(teleport.reagent)) or 0
        end
    end
    return { hearth = HearthReady(), knownSpells = known, reagents = reagents, side = side }
end

local function MapName(uiMapID, fallback)
    local info = uiMapID and C_Map.GetMapInfo(uiMapID)
    return info and info.name or fallback or "?"
end

local function ContinentOf(uiMapID)
    local info = uiMapID and C_Map.GetMapInfo(uiMapID)
    while info do
        if info.mapType == Enum.UIMapType.Continent then return info.mapID, info.name end
        if not info.parentMapID or info.parentMapID == 0 then return end
        info = C_Map.GetMapInfo(info.parentMapID)
    end
end

function TV.PlayerContinent()
    local inside = IsInInstance()
    if ns.Plain.IsSecret(inside) or inside then return nil, true end
    local mapID = Plain(C_Map.GetBestMapForUnit("player"))
    if not mapID then return nil, false end
    return (ContinentOf(mapID)), false
end

local function ContinentAt(instance, wx, wy)
    local cached = continentOfInstance[instance]
    if cached ~= nil then return cached or nil end
    local best
    for _, mapID in ipairs(HBD:GetAllMapIDs()) do
        if not best or mapID < best then
            local info = C_Map.GetMapInfo(mapID)
            if info and info.mapType == Enum.UIMapType.Continent then
                local _, _, mapInstance = HBD:GetWorldCoordinatesFromZone(0.5, 0.5, mapID)
                if mapInstance == instance and HBD:GetZoneCoordinatesFromWorld(wx, wy, mapID) then best = mapID end
            end
        end
    end
    continentOfInstance[instance] = best or false
    return best
end

local function ZonePosition(continentMap, wx, wy)
    local cx, cy = HBD:GetZoneCoordinatesFromWorld(wx, wy, continentMap)
    if not cx then return end
    local zone = C_Map.GetMapInfoAtPosition(continentMap, cx, cy)
    if zone and zone.mapID then
        local zx, zy = HBD:GetZoneCoordinatesFromWorld(wx, wy, zone.mapID)
        if zx then return zone.mapID, zx, zy end
    end
    return continentMap, cx, cy
end

local function FactionAllows(nodeFaction, playerFaction)
    local F = Enum.FlightPathFaction
    if nodeFaction == F.Horde then return playerFaction == "Horde" end
    if nodeFaction == F.Alliance then return playerFaction == "Alliance" end
    return true
end

local function FlightNodes(continentMap, instance)
    local nodes = {}
    local faction = UnitFactionGroup("player")
    for _, node in ipairs(C_TaxiMap.GetTaxiNodesForMap(continentMap) or {}) do
        if not node.isUndiscovered and FactionAllows(node.faction, faction) then
            local x, y = node.position.x, node.position.y
            local wx, wy, inst = HBD:GetWorldCoordinatesFromZone(x, y, continentMap)
            if wx and inst == instance then
                local mapID, zx, zy = ZonePosition(continentMap, wx, wy)
                nodes[#nodes + 1] = {
                    kind = "taxi", id = node.nodeID, name = node.name, wx = wx, wy = wy, instance = instance,
                    mapID = mapID, x = zx, y = zy,
                }
            end
        end
    end
    return nodes
end

local function Docks(continentMaps)
    local side = UnitFactionGroup("player") == "Horde" and "H" or "A"
    local docks = G.DockRides(ns.Transports, side, BOAT_SPEED)
    for _, entry in ipairs(docks) do
        local continentMap = continentMaps[entry.instance]
        if continentMap then
            entry.mapID, entry.x, entry.y = ZonePosition(continentMap, entry.wx, entry.wy)
            entry.name = entry.mapID and MapName(entry.mapID) or "?"
        else
            entry.name = "?"
        end
    end
    return docks
end

local function Edges(graph)
    local edges = G.GroundEdges(graph.vertices, graph.speed, GROUND_DETOUR, graph.gated, graph.walk)
    local function Edge(a, b, time, step)
        edges[a][#edges[a] + 1] = { to = b, time = time, step = step }
    end
    for _, flight in ipairs(graph.flights) do
        local k = #flight.nodes
        for i = 1, k do
            for j = 1, k do
                if i ~= j and flight.time[i][j] < math.huge then
                    Edge(flight.first + i - 1, flight.first + j - 1, FLIGHT_OVERHEAD + flight.time[i][j],
                        { kind = "flight", hops = G.FlightHops(flight.nodes, flight.hop, i, j) })
                end
            end
        end
    end
    for _, dock in ipairs(graph.docks) do
        for _, ride in ipairs(dock.rides) do Edge(graph.dockVertex[dock], graph.dockVertex[ride.to], ride.time, "boat") end
    end
    for _, jump in ipairs(graph.jumps) do Edge(1, jump.vertex, jump.time, jump.kind) end
    return edges
end

local function TravelGraph(start, stops, opts)
    local continentMaps = {}
    local startMapID = C_Map.GetBestMapForUnit("player")
    local startMap = ContinentOf(startMapID)
    if startMap then continentMaps[start.instance] = startMap end
    for _, stop in ipairs(stops) do
        local continentMap = ContinentOf(stop.mapID)
        if continentMap then continentMaps[stop.instance] = continentMaps[stop.instance] or continentMap end
    end
    local shortcuts = G.Shortcuts(ShortcutFacts(opts), opts)
    for _, shortcut in ipairs(shortcuts) do
        if not continentMaps[shortcut.instance] then
            continentMaps[shortcut.instance] = ContinentAt(shortcut.instance, shortcut.wx, shortcut.wy)
        end
    end
    local vertices = { start }
    for _, stop in ipairs(stops) do vertices[#vertices + 1] = stop end
    local keys = #vertices

    local flights = {}
    for instance, continentMap in pairs(continentMaps) do
        local nodes = FlightNodes(continentMap, instance)
        if #nodes > 0 then
            local time, hop = G.FlightTimes(nodes, ns.TaxiPaths, TaxiSpeed())
            local first = #vertices + 1
            for _, node in ipairs(nodes) do vertices[#vertices + 1] = node end
            flights[#flights + 1] = { first = first, nodes = nodes, time = time, hop = hop }
        end
    end
    local docks = Docks(continentMaps)
    local dockVertex = {}
    for _, dock in ipairs(docks) do
        vertices[#vertices + 1] = dock
        dockVertex[dock] = #vertices
    end
    local jumps = {}
    for _, shortcut in ipairs(shortcuts) do
        local landing = {
            kind = shortcut.kind == "hearth" and "inn" or "teleport", name = shortcut.name,
            wx = shortcut.wx, wy = shortcut.wy, instance = shortcut.instance, spellID = shortcut.spellID,
        }
        local continentMap = continentMaps[shortcut.instance]
        if continentMap then landing.mapID, landing.x, landing.y = ZonePosition(continentMap, shortcut.wx, shortcut.wy) end
        vertices[#vertices + 1] = landing
        jumps[#jumps + 1] = { vertex = #vertices, time = shortcut.time, kind = shortcut.kind }
    end
    local graph = { vertices = vertices, flights = flights, docks = docks, dockVertex = dockVertex, jumps = jumps }
    graph.walk = ns.RouteZones.AddGates(vertices, startMapID, continentMaps, function(m, x, y) return HBD:GetWorldCoordinatesFromZone(x, y, m) end)
    graph.speed, graph.gated = GroundSpeed(), ns.RouteZones.Gated()
    return vertices, Edges(graph), keys, function() return Edges(graph) end
end

local function Locate(stop)
    local wx, wy, instance
    if stop.mapID then wx, wy, instance = HBD:GetWorldCoordinatesFromZone(stop.x, stop.y, stop.mapID) end
    local entrance = stop.entrance
    if not wx and entrance and entrance.mapID then
        wx, wy, instance = HBD:GetWorldCoordinatesFromZone(entrance.x, entrance.y, entrance.mapID)
    end
    return wx, wy, instance
end

function TV.Plan(stops, opts)
    opts = opts or {}
    local unknown, count, located = 0, 0, {}
    for _, stop in ipairs(stops) do
        count = count + #stop.questIds
        local wx, wy, instance = Locate(stop)
        if wx then
            stop.kind, stop.zone, stop.wx, stop.wy, stop.instance = "stop", MapName(stop.mapID, stop.zone), wx, wy, instance
            located[#located + 1] = stop
        else
            unknown = unknown + #stop.questIds
        end
    end
    stops = located
    local px, py, playerInstance = HBD:GetPlayerWorldPosition()
    local plan = { count = count, unknown = unknown, routed = 0, unreachable = 0, route = {}, total = 0 }
    if not px or #stops == 0 then
        for _, stop in ipairs(stops) do plan.unreachable = plan.unreachable + #stop.quests end
        return plan
    end
    local start = { kind = "start", name = "Start", wx = px, wy = py, instance = playerInstance }
    plan.start = start
    local vertices, edges, keys, rebuild = TravelGraph(start, stops, opts)
    local searches, path, total = ns.RouteZones.Order(vertices, edges, keys, rebuild)
    plan.unreachable = count - unknown
    if not path then return plan end
    plan.total = total
    for i = 2, #path do
        local a, b = path[i - 1], path[i]
        local stop = vertices[b]
        plan.route[#plan.route + 1] = { stop = stop, steps = G.Steps(vertices, searches[a].prev, searches[a].via, a, b), time = searches[a].dist[b] }
        plan.routed = plan.routed + #stop.quests
    end
    plan.unreachable = count - unknown - plan.routed
    return plan
end

function TV.TravelTimes(points, opts)
    if not HBD then return nil end
    local px, py, playerInstance = HBD:GetPlayerWorldPosition()
    if not px then return nil end
    local located, vertexOf = {}, {}
    for i, point in ipairs(points) do
        local wx, wy, instance
        if point.mapID then wx, wy, instance = HBD:GetWorldCoordinatesFromZone(point.x, point.y, point.mapID) end
        if wx then
            located[#located + 1] = { mapID = point.mapID, x = point.x, y = point.y, wx = wx, wy = wy, instance = instance }
            vertexOf[i] = #located + 1
        end
    end
    local dist = {}
    if #located > 0 then
        local start = { kind = "start", name = "Start", wx = px, wy = py, instance = playerInstance }
        local vertices, edges, keys, rebuild = TravelGraph(start, located, opts or {})
        dist = G.Dijkstra(vertices, edges, 1)
        if ns.RouteZones.Release(vertices, dist, keys) then dist = G.Dijkstra(vertices, rebuild(), 1) end
    end
    local times = {}
    for i = 1, #points do times[i] = vertexOf[i] and dist[vertexOf[i]] or math.huge end
    return times
end

function TV.OnControlGained()
    if flightPlan and flightPlan.started and not UnitOnTaxi("player") then OnLanded() end
end

TV.Locate, TV.MapName, TV.ContinentOf = Locate, MapName, ContinentOf
TV.OnTakeTaxiNode, TV.RecordMountSpeed, TV.OnHearthBound = OnTakeTaxiNode, RecordMountSpeed, OnHearthBound
function TV.TakeTaxiTarget() local node = taxiTarget; taxiTarget = nil; return GetTime() - (taxiTargetAt or 0) <= 10 and node or nil end
