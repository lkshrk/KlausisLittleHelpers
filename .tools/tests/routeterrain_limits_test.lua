local K = setfenv(loadfile(".tools/tests/routeterrain_kit.lua"), getfenv(1))()
local EASTERN, KALIMDOR = 1415, 1414
local TV, RT = ns.RouteTravel, ns.RouteTerrain
local ToWorld, Start, Stop, Through, Line = K.ToWorld, K.Start, K.Stop, K.Through, K.Line
local SPEED = 7
local eastern, kalimdor = ns.Terrain[EASTERN], ns.Terrain[KALIMDOR]
local info = RT.Info(eastern, K.gateData, K.gatePoints)

local function LinkEnd(name, zone)
    for _, l in ipairs(eastern.links) do
        if l[8] == name then
            if eastern.zones[l[1]] == zone then return l[1], l[3], l[4] end
            return l[2], l[5], l[6]
        end
    end
end
local gorge, bx, by = LinkEnd("Blackrock Mountain", 1427)
local px, py = ToWorld(1427, 0.7663, 0.5667)
local pass = RT.Region(eastern, px, py)
ok(gorge ~= nil and gorge == pass, "Searing Gorge's two ways out stand on one region")
ok(info.live[gorge], "which is connected")
local cells, largest = {}, 0
for _, row in ipairs(eastern.grid) do
    for k = 1, #row, 2 do cells[row[k]] = (cells[row[k]] or 0) + row[k + 1] end
end
for region, zone in ipairs(eastern.zones) do
    if zone == 1427 then largest = math.max(largest, cells[region] or 0) end
end
eq(cells[gorge], largest, "the gorge floor is the zone's largest region")
Start(EASTERN, 1427, bx, by)
local badlands = Stop(1427, px, py)
local plan = TV.Plan({ badlands }, {})
eq(plan.routed, 1, "Blackrock Mountain to the Badlands pass is planned")
local _, seconds, nodes = Through()
eq(#nodes, 0, "inside one region, through no node")
ok(math.abs(seconds - RT.Walk(K.seen[1], K.seen[2]) / SPEED) < 1e-6, "at the in-region walk: " .. seconds)
ok(seconds >= Line(bx, by, px, py) / SPEED, "never under the straight line")
ok(seconds < 200, "minutes, not the quarter of an hour around the rim")

local brillX, brillY = ToWorld(1420, 0.61, 0.52)
local cityX, cityY = ToWorld(1458, 0.66, 0.44)
Start(EASTERN, 1420, brillX, brillY)
local city = Stop(1458, cityX, cityY)
plan = TV.Plan({ city }, {})
eq(plan.routed, 1, "Brill to the Undercity is planned")
eq(city.regions, nil, "the Undercity keeps the zone rules")
eq(city.zones and city.zones[1], 1458, "and is not released")
local bound = 0
for _, v in ipairs(K.seen) do
    if v.kind == "gate" then
        local region = v.regions and v.regions[1]
        ok(region and info.live[region], "a city gate stands on a connected region: " .. v.name)
        bound = bound + 1
        if v.name == "Undercity lifts" then
            eq(eastern.zones[region], 1420, "the lifts are bound to Tirisfal Glades")
            local crossed, took = Through()
            eq(crossed[1458], "gate", "the Undercity is entered through its lifts")
            local outside = RT.Walk(K.seen[1], v)
            ok(outside >= Line(brillX, brillY, v.wx, v.wy), "the walk to the lifts is at least the straight line")
            ok(math.abs(took - (outside + ns.RouteCities.Walk(v, K.seen[2])) / SPEED) < 1e-6,
                "Brill to the lifts on terrain, then over the city graph: " .. took)
        end
    end
end
eq(bound, 4, "all four city gates")

local function Stored(c, region, a, b)
    local list, yards = c.dist[region][1], c.dist[region][2]
    local index = 0
    for i = 1, #list do
        for j = i + 1, #list do
            index = index + 1
            if (list[i] == a and list[j] == b) or (list[i] == b and list[j] == a) then return yards[index] end
        end
    end
end
local swim
for _, g in ipairs(K.gatePoints) do if g.name == "Wheeler's Grange swim" then swim = g end end
local near = {}
for i, p in ipairs(eastern.portals) do
    local za, zb = eastern.zones[p[1]], eastern.zones[p[2]]
    if (za == swim.zones[1] and zb == swim.zones[2]) or (za == swim.zones[2] and zb == swim.zones[1]) then
        near[#near + 1] = { i = i, p = p, yards = Line(swim.wx, swim.wy, p[3], p[4]) }
    end
end
table.sort(near, function(a, b) return a.yards < b.yards end)
ok(#near >= 2, "the swim border has two portals")
local first, second = near[1], near[2]
local shared = (first.p[1] == second.p[1] or first.p[1] == second.p[2]) and first.p[1] or first.p[2]
local stored = Stored(eastern, shared, first.i, second.i)
local line = Line(first.p[3], first.p[4], second.p[3], second.p[4])
ok(stored and stored > line * 1.4 and stored < line * 1.56, "a stored distance through water costs about half as much again: " .. tostring(stored) .. " for " .. line)

eq(RT.Region(kalimdor, -5600, -9900), nil, "deep sea is no ground")
eq(RT.Region(eastern, 3000, -6000), nil, "deep sea is no ground on the other continent")

local function Walk(continent, fromMap, fx, fy, toMap, tx, ty)
    local ax, ay = ToWorld(fromMap, fx, fy)
    local cx, cy = ToWorld(toMap, tx, ty)
    Start(continent, fromMap, ax, ay)
    local stop = Stop(toMap, cx, cy)
    eq(TV.Plan({ stop }, {}).routed, 1)
    local crossed, took, through = Through()
    return crossed, took, through, stop, Line(ax, ay, cx, cy)
end
local function Priced(c, through, stop)
    local chain, yards = { K.seen[1] }, 0
    for i = #through, 1, -1 do chain[#chain + 1] = through[i] end
    chain[#chain + 1] = K.seen[2]
    eq(chain[#chain].wx, stop.x)
    for k = 2, #chain do
        local a, b = chain[k - 1], chain[k]
        local both
        for _, r in ipairs(a.regions) do
            for _, t in ipairs(b.regions) do
                if r == t then both = r end
            end
        end
        local leg = RT.Walk(a, b)
        if a.node and b.node then eq(leg, Stored(c, both, a.node, b.node), "two nodes keep their stored distance") end
        ok(leg >= Line(a.wx, a.wy, b.wx, b.wy), "a leg is never under its straight line")
        yards = yards + leg
    end
    return yards / SPEED
end
local function Swim(name, c, continent, a, fx, fy, b, tx, ty, expected, gated)
    local crossed, took, through, stop = Walk(continent, a, fx, fy, b, tx, ty)
    ok(stop.regions ~= nil, name .. ": walked on terrain, not released")
    ok(#through >= 1 and crossed[a] and crossed[b], name .. ": crosses on terrain")
    for _, v in ipairs(through) do eq(v.kind, "portal", name .. ": through portals only") end
    ok(math.abs(took - expected) < 5, name .. ": terrain time " .. took)
    ok(math.abs(took - Priced(c, through, stop)) < 1e-6, name .. ": the time is the sum of its legs")
    K.settings.terrainPaths = false
    crossed, took = Walk(continent, a, fx, fy, b, tx, ty)
    K.settings.terrainPaths = true
    eq(crossed[a], "gate", name .. ": zone gates alone use the swim gate")
    ok(math.abs(took - gated) < 5, name .. ": gate time " .. took)
end
Swim("Stranglethorn coast to Sentinel Hill", eastern, EASTERN, 1434, 0.20, 0.15, 1436, 0.56, 0.47, 351, 322)
Swim("Orgrimmar gate to south Azshara", kalimdor, KALIMDOR, 1411, 0.455, 0.13, 1447, 0.45, 0.90, 796, 299)
local function Lake(name, a, fx, fy, b, tx, ty, expected, dry)
    local _, took, through, stop, direct = Walk(EASTERN, a, fx, fy, b, tx, ty)
    ok(math.abs(took - expected) < 3, name .. ": " .. took)
    ok(math.abs(took - Priced(eastern, through, stop)) < 1e-6, name .. ": the time is the sum of its legs")
    if dry then
        eq(#through, 0, name .. ": inside one region")
        ok(math.abs(direct * RT.DETOUR / SPEED - dry) < 3 and took > dry + 5, name .. ": dearer than the dry line of " .. dry .. " s")
    end
end
Lake("Thelsamar to the Farstrider Lodge across the Loch", 1432, 0.35, 0.47, 1432, 0.82, 0.63, 233, 218)
Lake("Lakeshire to the south shore of Lake Everstill", 1433, 0.30, 0.45, 1433, 0.36, 0.72, 75, 68)
Lake("The Sepulcher to Alterac over Lordamere Lake", 1421, 0.43, 0.41, 1416, 0.30, 0.65, 310)
local crossed, _, through = Walk(EASTERN, 1436, 0.56, 0.47, 1431, 0.74, 0.46)
eq(#through, 1, "Sentinel Hill to Darkshire: one crossing")
ok(crossed[1436] and crossed[1431] and not crossed[1434], "over the river into Duskwood, not by the coast swim")

local short, long
for i, p in ipairs(eastern.portals) do
    local za, zb = eastern.zones[p[1]], eastern.zones[p[2]]
    if (za == 1436 and zb == 1434) or (za == 1434 and zb == 1436) then
        local water = eastern.swim[i] and eastern.swim[i][1] + eastern.swim[i][2]
        if water and (not short or water < eastern.swim[short][1] + eastern.swim[short][2]) then short = i end
        if water and (not long or water > eastern.swim[long][1] + eastern.swim[long][2]) then long = i end
    end
end
ok(short and long and short ~= long, "the coast has a short and a long swim")
local EXTRA = ns.RouteTerrainGrid.SWIM_EXTRA
eq(EXTRA, 0.48, "swimming at 4.72 yards a second against running at 7")
eq(math.floor((eastern.swim[short][1] + eastern.swim[short][2]) / EXTRA + 0.5), 219, "219 yards of water, the swim extra of it surcharge")
eq(math.floor((eastern.swim[long][1] + eastern.swim[long][2]) / EXTRA + 0.5), 617)
ok(info.portals[short] and not info.portals[long], "the long swim is closed while a short one joins the pair")
local function Coast()
    local _, _, used = Walk(EASTERN, 1436, 0.30, 0.80, 1434, 0.13, 0.25)
    eq(#used, 1, "Westfall coast to Stranglethorn coast: one crossing")
    return used[1].node
end
eq(Coast(), short, "the short swim is taken although the long one lies on the straight line")
local limit = RT.LONG_SWIM
RT.LONG_SWIM = 1e6
ok(RT.Info(eastern, K.gateData, K.gatePoints).portals[long], "without the limit the long swim is open")
RT.LONG_SWIM = limit
K.Done()
