addon("Features/TurnInRoute/TurnInRouteGraph.lua"); addon("Features/TurnInRoute/RouteSearch.lua")
addon("Features/TurnInRoute/RouteTerrainGrid.lua"); addon("Features/TurnInRoute/RouteTerrainField.lua"); addon("Features/TurnInRoute/RouteTerrainNear.lua")
addon("Features/TurnInRoute/RouteTerrain.lua")
local RT, G = ns.RouteTerrain, ns.RouteGraph

local top, bottom = { 1, 3, 0, 1, 2, 3, 0, 1, 3, 2 }, { 4, 3, 0, 1, 5, 2, 0, 4 }
local grid = {}
for row = 1, 10 do grid[row] = row <= 5 and top or bottom end
local c = {
    instance = 1, left = 1000, top = 1000, cell = 10, rows = 10, cols = 10,
    zones = { 11, 12, 13, 0, 14 },
    grid = grid,
    portals = { { 1, 2, 965, 975 }, { 2, 3, 925, 975 }, { 4, 1, 985, 950 }, { 4, 5, 965, 925 } },
    links = { { 2, 5, 945, 955, 945, 945, 77, "Lift" } },
    dist = {
        [1] = { { 1, 3 }, { 400 } },
        [2] = { { 1, 2, -1 }, { 50, 30, 60 } },
        [4] = { { 3, 4 }, { 90 } },
        [5] = { { 4, -1 }, { 45 } },
    },
}
local function Gates(list)
    local zones = {}
    for _, id in ipairs({ 11, 12, 13, 14, 15 }) do zones[id] = { name = "Z" .. id, continent = 1 } end
    return { zones = zones, list = list }
end
local gates = Gates({ { a = 11, b = 12 }, { a = 14, b = 12 } })

local function Cell(col, row) return 1000 - col * 10 - 5, 1000 - row * 10 - 5 end

eq(RT.Region(c, Cell(1, 1)), 1, "a point on a region")
eq(RT.Region(c, Cell(5, 7)), 5)
eq(RT.Region(c, Cell(3, 1)), 1, "a point on no region snaps to the nearest one")
eq(RT.Region(c, Cell(12, 1)), 3, "three cells off the grid still snaps")
eq(RT.Region(c, Cell(13, 1)), nil, "four cells away is too far")
eq(RT.Region(c, Cell(9, 9)), nil, "unwalkable ground with nothing near")
eq(RT.SNAP, 3)
local D = RT.DETOUR
eq(D, 1.15)

local info = RT.Info(c, gates)
eq(RT.Info(c, gates), info, "cached per terrain and gate data")
eq(info.portals[1], true, "a listed zone pair is open")
eq(info.portals[2], nil, "an unlisted zone pair is blocked")
eq(info.portals[3], nil, "ground without a zone that joins an unlisted pair is blocked")
eq(info.portals[4], nil)
eq(info.links[1], true)
ok(info.live[1] and info.live[2] and info.live[5], "regions with an open node are live")
ok(not info.live[3] and not info.live[4], "regions behind blocked portals are not")
ok(info.zones[11] and info.zones[12] and info.zones[14] and not info.zones[13])
ok(RT.Joins(info, 11, 12) and RT.Joins(info, 12, 14) and not RT.Joins(info, 12, 13))

local wide = Gates({ { a = 11, b = 12 }, { a = 14, b = 12 }, { a = 11, b = 14 } })
local open = RT.Info(c, wide)
ok(open ~= info and open.portals[3] and open.portals[4], "ground without a zone is open once every pair it joins is listed")
ok(open.live[4] and not open.joined[0])
local none = RT.Info(c, nil)
ok(not next(none.portals) and not next(none.links) and not next(none.live), "no gate data: every crossing is blocked")
local zero = { instance = 1, left = 1000, top = 1000, cell = 10, rows = 0, cols = 0, zones = { 0, 0, 11 }, grid = {},
    portals = { { 1, 2, 0, 0 }, { 2, 3, 0, 0 } }, links = {}, dist = {} }
local z = RT.Info(zero, gates)
ok(not z.portals[1] and z.portals[2], "two regions without a zone never join")

local ranged = { instance = 1, left = 1000, top = 1000, cell = 10, rows = 0, cols = 0, zones = { 11, 12, 14, 14 }, grid = {},
    portals = { { 1, 2, 0, 0 }, { 1, 2, 5000, 0 }, { 2, 3, 3000, 0 }, { 2, 3, 2000, 0 }, { 2, 4, 9000, 0 } },
    links = { { 2, 4, 0, 0, 0, 10, 10, "Lift" } }, dist = {} }
local function Gate(a, b, x, y, instance) return { zones = { a, b }, wx = x, wy = y, instance = instance or 1 } end
eq(RT.GATE_RANGE, 1000)
local unranged = RT.Info(ranged, gates)
ok(unranged.portals[1] and unranged.portals[2] and unranged.portals[5], "without gate points every listed crossing is open")
local points = { Gate(11, 12, 100, 0), Gate(11, 12, 100, 0, 2), Gate(12, 14, 0, 0) }
local near = RT.Info(ranged, gates, points)
ok(near ~= unranged, "gate points are part of the cache key")
eq(RT.Info(ranged, gates, { Gate(11, 12, 100, 0), Gate(12, 14, 0, 0) }), near, "the same points give the cached answer")
ok(near.portals[1] and not near.portals[2], "a portal over 1000 yards from every gate of its pair is closed")
ok(not near.portals[3] and not near.portals[4] and not near.portals[5], "a pair joined by a link keeps no far portal")
ok(near.links[1] and RT.Joins(near, 12, 14))
ok(near.live[1] and near.live[2] and near.live[4] and not near.live[3], "a region whose portals are all closed is not live")
local alone = RT.Info(ranged, Gates({ { a = 11, b = 12 }, { a = 14, b = 12 } }), { Gate(12, 14, 0, 0), Gate(11, 12, 0, 9000, 2) })
ok(alone.portals[1] and alone.portals[2], "a gate on another instance closes nothing")
ranged.links = {}
local only = RT.Info(ranged, gates, points)
ok(only.portals[4] and not only.portals[3] and not only.portals[5], "a pair with only far portals keeps its nearest one")
ok(RT.Joins(only, 12, 14), "so no listed pair is disconnected")
local swim = Gate(11, 12, 100, 0)
swim.river = true
local river = RT.Info(ranged, gates, { swim, Gate(11, 12, 50, 0), Gate(12, 14, 0, 0) })
ok(river ~= only and river.portals[1] and river.portals[2], "a pair with a river gate keeps every portal")
ok(not river.portals[3], "the other pairs keep the range")

local function V(col, row, zones)
    local x, y = Cell(col, row)
    return { wx = x, wy = y, instance = 1, zones = zones }
end
local a, b, dead, off, city, e = V(1, 1, { 11 }), V(5, 1, { 12 }), V(8, 1, { 13 }), V(40, 40), V(1, 2, { 15 }), V(5, 7, { 99 })
local other = { wx = 985, wy = 985, instance = 2, zones = { 11 } }
local loose = V(40, 41, { 11 })
local vertices = { a, b, dead, off, city, e, other, loose }
RT.Bind(vertices, { [1] = c }, gates)
eq(a.regions[1], 1); eq(b.regions[1], 2); eq(e.regions[1], 5)
eq(e.zones[1], 14, "a bound vertex takes its region's zone")
eq(dead.regions, nil, "a region with no open node binds nothing")
eq(dead.zones[1], 13)
eq(off.regions, nil); eq(off.zones, nil)
eq(city.regions, nil, "a gated zone without a live region keeps the zone rules")
eq(city.zones[1], 15)
eq(other.regions, nil, "another instance has no terrain")
eq(#vertices, 8 + 3, "one vertex per open portal and two per open link")
local portal, up, down = vertices[9], vertices[10], vertices[11]
eq(portal.kind, "portal"); eq(up.kind, "link"); eq(down.kind, "link"); eq(up.name, "Lift")
eq(#portal.regions, 2); eq(portal.zones[1], 11); eq(portal.zones[2], 12)
eq(up.regions[1], 2); eq(down.regions[1], 5); eq(up.other, down); eq(down.other, up)

local function Line(v, w) return math.sqrt((v.wx - w.wx) ^ 2 + (v.wy - w.wy) ^ 2) end
eq(RT.Walk(a, portal), Line(a, portal) * D, "vertex to node: the straight line times the terrain detour")
eq(RT.Walk(portal, up), 30, "node to node: the stored distance, no detour")
eq(RT.Walk(up, portal), 30)
eq(RT.Walk(up, down), 77, "a link costs its own length")
eq(RT.Walk(a, b), false, "different regions have no direct walk")
eq(RT.Walk(a, dead), nil, "an unbound end leaves the zone rules to decide")
eq(RT.Walk(a, V(2, 3)), nil)
local beside = V(2, 3, { 11 })
RT.Bind({ beside }, { [1] = c }, gates)
eq(RT.Walk(a, beside), Line(a, beside) * D, "two vertices of one region")
c.swim = { [1] = { 7, 9 } }
local wet = { a, b }
RT.Bind(wet, { [1] = c }, gates)
local ford = wet[3]
eq(ford.kind, "portal"); eq(ford.swim, c.swim[1], "a portal vertex carries its water surcharge")
eq(RT.Walk(a, ford), Line(a, ford) * D + 7, "vertex to portal: plus the water on the vertex's side of it")
eq(RT.Walk(ford, b), Line(ford, b) * D + 9, "each side has its own")
eq(RT.Walk(ford, wet[4]), 30, "node to node: the stored distance already holds its water")
eq(RT.Walk(a, ford) + RT.Walk(ford, b), (Line(a, ford) + Line(ford, b)) * D + 16, "one crossing pays its water once")
c.swim = nil
local kept = c.dist[2]
c.dist[2] = nil
eq(RT.Walk(portal, up), Line(portal, up) * D, "a node pair without a stored distance falls back to the line")
c.dist[2] = kept

local gated = {}
for id in pairs(gates.zones) do gated[id] = true end
local speed = 10
local edges = G.GroundEdges(vertices, speed, 1.3, gated, RT.Walk)
local dist, prev, via = G.Dijkstra(vertices, edges, 1)
local function Near(x, y, msg) ok(math.abs(x - y) < 1e-9, msg .. ": " .. tostring(x) .. " ~= " .. tostring(y)) end
Near(dist[2], (Line(a, portal) + Line(portal, b)) * D / speed, "across a portal")
Near(dist[6], (Line(a, portal) * D + 30 + 77 + Line(down, e) * D) / speed, "across a portal and a link")
eq(dist[3], math.huge, "a blocked pair is not walked")
ok(dist[4] < math.huge, "a vertex on unknown ground stays reachable")
eq(dist[7], math.huge)
local steps = G.Steps(vertices, prev, via, 1, 6)
eq(#steps, 1, "walks through nodes merge into one step")
eq(steps[1].kind, "ground"); eq(steps[1].from, a); eq(steps[1].to, e)

local hubDist = G.Dijkstra(vertices, edges, 2)
Near(hubDist[1], dist[2], "the unbound vertex is no walk hub between regions")
ok(hubDist[8] < math.huge, "a vertex on unknown ground of a gated zone is reached from that zone")
eq(hubDist[5], math.huge)

local plain = G.GroundEdges(vertices, speed, 1.3, gated)
local function Has(list, from, to)
    for _, edge in ipairs(list[from]) do if edge.to == to then return edge end end
end
ok(not Has(plain, 1, 2), "without the walk the bound vertices are never free")
ok(Has(edges, 1, 4).hold and Has(edges, 4, 1).hold and Has(edges, 8, 1).hold, "an edge into a stop holds")
ok(not Has(edges, 1, 9).hold and not Has(edges, 9, 10).hold, "an edge into a node does not")
eq(Has(plain, 8, 1).hold, nil, "the gate model holds only free vertices")
ok(Has(edges, 8, 1) and Has(edges, 8, 9) and not Has(edges, 8, 2) and not Has(edges, 8, 10), "a zone-rule vertex links to vertices of its zone only")

c.dist[2][2][2] = 500
edges = G.GroundEdges(vertices, speed, 1.3, gated, RT.Walk)
ok((Line(portal, b) + Line(b, up)) * D < 500, "a stop of the region lies on a shorter straight detour")
Near(G.Dijkstra(vertices, edges, 1)[6], (Line(a, portal) * D + 500 + 77 + Line(down, e) * D) / speed,
    "a stored distance is not undercut through a stop of the region")
c.dist[2][2][2] = 30

local function Bound(col, row)
    local v = V(col, row, { 99 })
    RT.Bind({ v }, { [1] = c }, gates)
    return v
end
local p, q, zoned = Bound(1, 1), Bound(5, 1), V(40, 40, { 11 })
q.zones = { 11 }
local one = { [11] = true, [15] = true }
local function From(list) return G.Dijkstra(list, G.GroundEdges(list, speed, 1.3, one, RT.Walk), 1) end
local bridged = From({ p, q, zoned })
ok(bridged[3] < math.huge, "a vertex on the zone rules is reached from every region of its zone")
eq(bridged[2], math.huge, "but joins no two regions")
local gate = { kind = "gate", wx = p.wx, wy = p.wy, instance = 1, zones = { 11, 15 } }
local inCity = V(41, 41, { 15 })
ok(From({ p, q, gate })[2] < math.huge, "an unbound gate still joins the regions of its zone")
RT.BindGate(gate, c, info)
eq(gate.regions and gate.regions[1], 1, "a gate on a live region of its zone is bound to it")
eq(gate.zones[2], 15, "and keeps its zones")
local through = From({ p, q, gate, inCity })
eq(through[2], math.huge, "a bound gate joins no two regions")
Near(through[4], (Line(p, gate) * D + Line(gate, inCity) * 1.3) / speed, "and still leads into its city, on the zone rules' detour")
local wrong = { kind = "gate", wx = p.wx, wy = p.wy, instance = 1, zones = { 13, 15 } }
RT.BindGate(wrong, c, info)
eq(wrong.regions, nil, "a gate is not bound to a region of another zone")
local lost = { kind = "gate", wx = dead.wx, wy = dead.wy, instance = 1, zones = { 13, 15 } }
RT.BindGate(lost, c, info)
eq(lost.regions, nil, "nor to a region nothing reaches")
local over = { kind = "gate", instance = 1, zones = { 12, 15 } }
over.wx, over.wy = Cell(3, 1)
eq(RT.Region(c, over.wx, over.wy, function(id) return id == 2 end), 2, "a region the caller refuses is passed over")
over.wx, over.wy = Cell(8, 1)
eq(RT.Region(c, over.wx, over.wy, function(id) return id == 1 end), nil, "but only within the snap")
eq(RT.Region(c, over.wx, over.wy), 3, "a gate standing on ground nothing reaches")
RT.BindGate(over, c, info)
eq(over.regions and over.regions[1], 2, "is bound to the nearest live region of its zone")
local far = { kind = "gate", instance = 1, zones = { 11, 15 } }
far.wx, far.wy = Cell(8, 1)
RT.BindGate(far, c, info)
eq(far.regions, nil, "not to one further than the snap")
