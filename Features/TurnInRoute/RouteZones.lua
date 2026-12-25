local _, ns = ...

local P = ns.Plain
local RZ = {}
ns.RouteZones = RZ

local zoneOf = {}
local NONE = false
local MAX_DEPTH = 10

local function zoneType()
    local enum = _G.Enum
    return enum and enum.UIMapType and enum.UIMapType.Zone or 3
end

function RZ.ZoneOf(mapID)
    mapID = P.Number(mapID)
    if not mapID then return nil end
    local cached = zoneOf[mapID]
    if cached ~= nil then return cached or nil end
    local zone, id = zoneType(), mapID
    for _ = 1, MAX_DEPTH do
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
        if not info or P.IsSecret(info) then return nil end
        local mapType = P.Number(info.mapType)
        if not mapType then return nil end
        if mapType == zone then
            zoneOf[mapID] = id
            return id
        end
        if P.IsSecret(info.parentMapID) then return nil end
        local parent = P.Number(info.parentMapID)
        if not parent or parent == 0 then
            zoneOf[mapID] = NONE
            return nil
        end
        id = parent
    end
    return nil
end

local function Data()
    return ns.Data and ns.Data.ZoneGates
end

function RZ.Gated()
    if not Data() then return nil end
    local set = {}
    for id in pairs(Data().zones) do set[id] = true end
    return set
end

function RZ.GateVertices(toWorld)
    local out = {}
    for _, g in ipairs(Data() and Data().list or {}) do
        local wx, wy, instance = toWorld(g.mapID, g.x, g.y)
        if wx and wy then
            out[#out + 1] = {
                kind = "gate", name = g.name, wx = wx, wy = wy, instance = instance,
                mapID = g.mapID, x = g.x, y = g.y, zones = { g.a, g.b }, river = g.river,
            }
        end
    end
    return out
end

local function ZoneMap(v, toWorld)
    local entrance = v.entrance
    if entrance and entrance.mapID and not (v.mapID and toWorld(v.mapID, v.x, v.y)) then return entrance.mapID end
    return v.mapID
end

local function Terrains(continentMaps)
    if ns.GetSettings("TurnInRoute").terrainPaths == false then return nil end
    if not ns.Terrain then ns.LoadModule("Maps") end
    if not ns.Terrain then return nil end
    local out = {}
    for instance, continentMap in pairs(continentMaps) do
        local c = ns.Terrain[continentMap]
        if c and c.instance == instance then out[instance] = c end
    end
    return next(out) and out or nil
end

function RZ.Walk(va, vb)
    local yards = ns.RouteTerrain.Walk(va, vb)
    if yards == nil and ns.RouteCities then return ns.RouteCities.Walk(va, vb) end
    return yards
end

function RZ.AddGates(vertices, startMapID, continentMaps, toWorld)
    for i, v in ipairs(vertices) do
        local zone = RZ.ZoneOf(i == 1 and startMapID or ZoneMap(v, toWorld))
        v.zones, v.regions = zone and { zone } or nil, nil
    end
    local RT, terrains = ns.RouteTerrain, Terrains(continentMaps)
    local gates = RZ.GateVertices(toWorld)
    local infos = terrains and RT.Bind(vertices, terrains, Data(), gates) or {}
    for _, gate in ipairs(gates) do
        local info = infos[gate.instance]
        if continentMaps[gate.instance] and not (info and RT.Joins(info, gate.zones[1], gate.zones[2])) then
            if info then RT.BindGate(gate, terrains[gate.instance], info) end
            vertices[#vertices + 1] = gate
        end
    end
    return terrains and RZ.Walk or nil
end

-- Data gaps never cut a stop off: a stop outside `kept` (or unreachable) is planned without zone or terrain rules.
function RZ.Release(vertices, dist, keys, kept)
    local released = false
    for b = 2, keys do
        if (dist[b] == math.huge or (kept and not kept[b])) and vertices[b].zones then
            vertices[b].zones, vertices[b].regions, released = nil, nil, true
        end
    end
    return released
end

local function Place(cost, path, b)
    local best, at = math.huge, nil
    for i = 2, #path + 1 do
        local a, c = path[i - 1], path[i]
        local t = cost[a][b] + (c and cost[b][c] - cost[a][c] or 0)
        if t < best then best, at = t, i end
    end
    if at then table.insert(path, at, b) end
    return at ~= nil
end

local function Order(G, cost, keys)
    local reachable = { 1 }
    for b = 2, keys do
        if cost[1][b] < math.huge then reachable[#reachable + 1] = b end
    end
    if #reachable < 2 then return nil, 0, {} end
    local path, kept = G.ShortestPath(cost, reachable), {}
    for _, key in ipairs(path) do kept[key] = true end
    for _, b in ipairs(reachable) do
        if not kept[b] then kept[b] = Place(cost, path, b) end
    end
    return path, G.PathCost(cost, path), kept
end

function RZ.Order(vertices, edges, keys, rebuild)
    local G = ns.RouteGraph
    local cost, searches = G.KeyCosts(vertices, edges, keys)
    local path, total, kept = Order(G, cost, keys)
    if RZ.Release(vertices, cost[1], keys, kept) then
        cost, searches = G.KeyCosts(vertices, rebuild(), keys)
        path, total = Order(G, cost, keys)
    end
    return searches, path, total
end
