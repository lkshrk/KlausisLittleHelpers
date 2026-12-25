local KALIMDOR, EASTERN = 1414, 1415
local instanceOf = { [KALIMDOR] = 1, [EASTERN] = 0 }
local rects = dofile(".tools/tests/zone_rects.lua")
local K = { settings = { terrainPaths = true }, known = {}, taxi = {} }

addon("Data/Maps/Terrain.lua")
addon("Data/Maps/Cities.lua")
addon("Data/ZoneGates.lua")
addon("Data/TaxiPaths.lua")
local gateData = ns.Data.ZoneGates

local function Fraction(x, y) return x >= 0 and x <= 1 and y >= 0 and y <= 1 end

local function Continent(mapID)
    if instanceOf[mapID] then return mapID end
    local zone = gateData.zones[mapID]
    return zone and zone.continent
end

function K.ToWorld(mapID, x, y)
    local continent = Continent(mapID)
    if not continent then return nil end
    if not Fraction(x, y) then return x, y, instanceOf[continent] end
    local r = rects[mapID]
    if r then return r[1] + x * r[2], r[3] + y * r[4], instanceOf[continent] end
end

local side = "Alliance"
local store = {}
local startAt = { x = 0, y = 0, continent = KALIMDOR, mapID = 1446 }
ns.IS_FOREVER = true
ns.GetSettings = function(key) eq(key, "TurnInRoute"); return K.settings end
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

addon("Features/TurnInRoute/TurnInRouteGraph.lua"); addon("Features/TurnInRoute/RouteSearch.lua")
addon("Features/TurnInRoute/RouteTerrainGrid.lua"); addon("Features/TurnInRoute/RouteTerrainField.lua"); addon("Features/TurnInRoute/RouteTerrainNear.lua"); addon("Features/TurnInRoute/RouteTerrain.lua"); addon("Features/TurnInRoute/RouteCities.lua")
addon("Features/TurnInRoute/RouteZones.lua")
addon("Features/TurnInRoute/RouteTravel.lua")
local TV, G, RT = ns.RouteTravel, ns.RouteGraph, ns.RouteTerrain

_G.C_Map = {
    GetBestMapForUnit = function() return startAt.mapID end,
    GetMapInfo = function(id)
        if instanceOf[id] then return { mapID = id, name = "Continent", mapType = 2, parentMapID = 0 } end
        if gateData.zones[id] then return { mapID = id, name = gateData.zones[id].name, mapType = 3, parentMapID = gateData.zones[id].continent } end
    end,
    GetMapInfoAtPosition = function(continent, wx, wy)
        local c = ns.Terrain[continent]
        local region = RT.Region(c, wx, wy)
        local zone = region and c.zones[region]
        if zone and zone ~= 0 then return { mapID = zone } end
    end,
}
_G.C_TaxiMap = {
    GetTaxiNodesForMap = function(mapID)
        local out = {}
        for id, node in pairs(K.taxi) do
            if K.known[id] and node.continent == mapID then
                out[#out + 1] = { nodeID = id, name = node.name, faction = node.faction, position = { x = node.wx, y = node.wy } }
            end
        end
        table.sort(out, function(a, b) return a.nodeID < b.nodeID end)
        return out
    end,
}
TV.Init({
    GetWorldCoordinatesFromZone = function(_, x, y, mapID) return K.ToWorld(mapID, x, y) end,
    GetZoneCoordinatesFromWorld = function(_, wx, wy, mapID) if Continent(mapID) then return wx, wy end end,
    GetPlayerWorldPosition = function() return startAt.x, startAt.y, instanceOf[startAt.continent] end,
    GetAllMapIDs = function() return {} end,
})

local seenEdges
local GroundEdges = G.GroundEdges
G.GroundEdges = function(vertices, speed, detour, gated, walk)
    K.seen, K.walked = vertices, walk
    seenEdges = GroundEdges(vertices, speed, detour, gated, walk)
    return seenEdges
end

function K.Stop(mapID, wx, wy)
    return { mapID = mapID, x = wx, y = wy, zone = "Stop", quests = { "Q" }, questIds = { 1 } }
end

function K.Start(continent, mapID, wx, wy)
    startAt = { continent = continent, mapID = mapID, x = wx, y = wy }
end

function K.Count(kind)
    local n = 0
    for _, v in ipairs(K.seen) do if v.kind == kind then n = n + 1 end end
    return n
end

function K.Through()
    local dist, prev = G.Dijkstra(K.seen, seenEdges, 1)
    local n, crossed, nodes, s = #K.seen, {}, {}, prev.last[2]
    while s ~= 1 do
        local v = K.seen[s > n and s - n or s]
        if v.kind == "portal" or v.kind == "link" or v.kind == "gate" then
            nodes[#nodes + 1] = v
            for _, zone in ipairs(v.zones) do crossed[zone] = v.kind end
        end
        s = prev[s]
    end
    return crossed, dist[2], nodes
end

function K.Line(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

K.gateData = gateData
K.gatePoints = ns.RouteZones.GateVertices(function(m, x, y) return K.ToWorld(m, x, y) end)
function K.Tally(c)
    local info, used, blocked = RT.Info(c, gateData, K.gatePoints), 0, 0
    for i in ipairs(c.portals) do
        if info.portals[i] then used = used + 1 else blocked = blocked + 1 end
    end
    local links = 0
    for _ in pairs(info.links) do links = links + 1 end
    return used, blocked, links, info
end
function K.Done() G.GroundEdges = GroundEdges end
return K
