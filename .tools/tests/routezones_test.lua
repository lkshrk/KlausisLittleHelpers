local secret = {}
_G.issecretvalue = function(v) return v == secret end
_G.Enum = { UIMapType = { Zone = 3 } }
local calls = 0
local tree = {
    [1414] = { mapType = 2, parentMapID = 947 },
    [1446] = { mapType = 3, parentMapID = 1414 },
    [1441] = { mapType = 3, parentMapID = 1414 },
    [1411] = { mapType = 3, parentMapID = 1414 },
    [1454] = { mapType = 4, parentMapID = 1411 },
    [947] = { mapType = 1, parentMapID = 0 },
}
_G.C_Map = { GetMapInfo = function(id) calls = calls + 1; return tree[id] end }

addon("Core/Plain.lua")
addon("Data/ZoneGates.lua")
addon("Features/TurnInRoute/RouteZones.lua")
local RZ = ns.RouteZones

eq(RZ.ZoneOf(1446), 1446)
eq(RZ.ZoneOf(1454), 1411, "city walks up to its zone")
eq(RZ.ZoneOf(1414), nil, "continent is above zone level")
eq(RZ.ZoneOf(nil), nil)
eq(RZ.ZoneOf(secret), nil)
RZ.ZoneOf(1441)
local before = calls
eq(RZ.ZoneOf(1441), 1441)
eq(calls, before, "second lookup is memoised")

local gated = RZ.Gated()
local n = 0
for id in pairs(ns.Data.ZoneGates.zones) do n = n + 1; eq(gated[id], true) end
for _ in pairs(gated) do n = n - 1 end
eq(n, 0, "Gated is exactly the zone keys")
eq(gated[1414], nil)

tree[1442] = nil
eq(RZ.ZoneOf(1442), nil, "no map info")
tree[1442] = { mapType = 3, parentMapID = 1414 }
eq(RZ.ZoneOf(1442), 1442, "retried after a nil answer")
tree[1443] = { mapType = secret, parentMapID = 1414 }
eq(RZ.ZoneOf(1443), nil, "secret mapType")
tree[1443] = { mapType = 4, parentMapID = secret }
eq(RZ.ZoneOf(1443), nil, "secret parent")
tree[1443] = secret
eq(RZ.ZoneOf(1443), nil, "secret info")
tree[1443] = { mapType = 3, parentMapID = 1414 }
eq(RZ.ZoneOf(1443), 1443, "secret answers are not cached")

local list = ns.Data.ZoneGates.list
local skip = list[1]
local verts = RZ.GateVertices(function(mapID, x, y)
    if mapID == skip.mapID and x == skip.x and y == skip.y then return nil end
    return x * 100, y * 100, 1
end)
local function key(g)
    local a, b = g.a, g.b
    if g.zones then a, b = g.zones[1], g.zones[2] end
    return g.name .. "|" .. g.mapID .. "|" .. g.x .. "|" .. g.y .. "|" .. a .. "|" .. b
end
local byKey = {}
for _, g in ipairs(list) do byKey[key(g)] = g end
eq(#verts, #list - 1, "one vertex per resolvable gate")
for _, v in ipairs(verts) do
    local g = byKey[key(v)]
    ok(g ~= nil and g ~= skip, "vertex matches a listed gate: " .. tostring(v.name))
    eq(v.kind, "gate"); eq(v.instance, 1)
    eq(v.zones[1], g.a); eq(v.zones[2], g.b)
    eq(v.wx, g.x * 100); eq(v.wy, g.y * 100)
end
