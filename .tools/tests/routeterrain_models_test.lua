local K = setfenv(loadfile(".tools/tests/routeterrain_kit.lua"), getfenv(1))()
local EASTERN, KALIMDOR = 1415, 1414
local TV, RT = ns.RouteTravel, ns.RouteTerrain
local ToWorld, Start, Stop, Through = K.ToWorld, K.Start, K.Stop, K.Through
local eastern, kalimdor = ns.Terrain[EASTERN], ns.Terrain[KALIMDOR]
local kInfo = RT.Info(kalimdor, K.gateData, K.gatePoints)
local eInfo = RT.Info(eastern, K.gateData, K.gatePoints)

local function Walk(continent, fromMap, fx, fy, toMap, tx, ty)
    local ax, ay = ToWorld(fromMap, fx, fy)
    local bx, by = ToWorld(toMap, tx, ty)
    Start(continent, fromMap, ax, ay)
    local stop = Stop(toMap, bx, by)
    eq(TV.Plan({ stop }, {}).routed, 1)
    local _, took, through = Through()
    local names = {}
    for _, v in ipairs(through) do names[v.name] = (names[v.name] or 0) + 1 end
    return took, names, stop.regions and stop.regions[1]
end
local function Near(took, want, what) ok(math.abs(took - want) < 10, what .. ": " .. took) end
local function Link(c, name)
    for _, l in ipairs(c.links) do
        if l[8] == name then return l end
    end
end

local took, names, region = Walk(KALIMDOR, 1452, 0.61, 0.38, 1452, 0.5762, 0.8808)
ok(region and kInfo.live[region], "Zelizax on the Darkwhisper Gorge floor stands on connected ground")
eq(names["Darkwhisper Gorge cave"], 4, "reached from Everlook through two of the gorge's caves")
Near(took, 441, "in seven and a half minutes")
took, names, region = Walk(KALIMDOR, 1452, 0.61, 0.38, 1452, 0.5398, 0.9039)
ok(region and kInfo.live[region], "Earthcaller Franzahl at the gorge's far end stands on connected ground")
eq(names["Darkwhisper Gorge cave"], 8, "four caves from Everlook")
Near(took, 531, "in nine minutes")
took, names = Walk(KALIMDOR, 2482, 0.55, 0.828, 1452, 0.5398, 0.9039)
ok(names["Darkwhisper Gorge tunnel"] and names["Darkwhisper Gorge cave"], "and Bluebell reaches him through the tunnel and one cave")
Near(took, 241, "in four minutes")
local tunnel = Link(kalimdor, "Darkwhisper Gorge tunnel")
ok(tunnel and tunnel[7] < 150, "the tunnel is its own length, the gorge is walked on its floor")
ok(kalimdor.zones[tunnel[1]] == 1452 and kalimdor.zones[tunnel[2]] == 2482, "from a Winterspring piece to Mount Hyjal")

local lift = { 0.3569, 0.6308 }
local rises = {
    { "Spirit Rise bridge", 287.1, -980.8, 61 },
    { "Elder Rise bridge", -281.6, -1039.4, 76 },
    { "Hunter Rise bridge", -93.8, -1464.6, 57 },
}
local liftX, liftY = ToWorld(1456, lift[1], lift[2])
local central = RT.Region(kalimdor, liftX, liftY)
for _, rise in ipairs(rises) do
    took, names, region = Walk(KALIMDOR, 1456, lift[1], lift[2], 1456, rise[2], rise[3])
    ok(region and region ~= central and kalimdor.zones[region] == 1456 and kInfo.live[region], rise[1] .. ": the rise is its own connected region")
    eq(names[rise[1]], 2, "reached from the south lift over its bridge")
    Near(took, rise[4], "in about a minute")
end

took, names, region = Walk(EASTERN, 1426, 0.47, 0.52, 1426, 0.843, 0.409)
ok(region and eInfo.live[region], "North Gate Outpost stands on connected ground")
eq(names["North Gate Outpost tunnel"], 2, "reached from Kharanos through its tunnel")
Near(took, 311, "in five minutes")
took = Walk(EASTERN, 1418, 0.04, 0.46, 1418, 0.30, 0.30)
Near(took, 130, "the mountain top above the Badlands stays unbound: Kargath walks below it on the zone rule")
took, names = Walk(EASTERN, 1434, 0.259, 0.596, 1434, 0.289, 0.579)
eq(next(names), nil, "the two sides of the Stranglethorn chasm are one region")
Near(took, 33, "crossed over its bridge in half a minute, not around the chasm in two")
took, names = Walk(EASTERN, 1421, 0.498, 0.283, 1421, 0.496, 0.308)
eq(next(names), nil, "the two sides of the Silverpine chasm are one region")
ok(took < 20, "crossed over its bridge in ten seconds, not around the chasm in a minute: " .. took)
took, names, region = Walk(KALIMDOR, 1411, 0.52, 0.43, 1411, 0.540, 0.236)
ok(region and kInfo.live[region], "Drygulch Ravine stands on connected ground")
eq(names["Drygulch Ravine cave"], 2, "reached from Razor Hill through its cave")
Near(took, 143, "in under two and a half minutes")
took, names, region = Walk(KALIMDOR, 1447, 0.45, 0.75, 1447, 0.7255, 0.8524)
ok(region and kInfo.live[region], "Elder Skygleam at the Ravencrest Monument stands on connected ground")
eq(names["Ravencrest Monument bridge"], 4, "reached over two of its bridges")
Near(took, 225, "in under four minutes")
took, names, region = Walk(EASTERN, 1426, 0.47, 0.52, 1426, 0.30, 0.695)
ok(region and eInfo.live[region], "Coldridge Valley stands on connected ground")
eq(names["Coldridge Pass"], 2, "reached from Kharanos through Coldridge Pass")
Near(took, 170, "in under three minutes")
took, names = Walk(EASTERN, 1430, 0.40, 0.355, 1430, 0.46, 0.34)
eq(names["Deadwind Pass bridge"], 2, "Deadwind Pass is crossed over its rock bridge")
Near(took, 25, "in half a minute")
took, names = Walk(EASTERN, 2548, 0.378, 0.345, 2548, 0.374, 0.383)
eq(next(names), nil, "the two mouths of the Riverglades cave are one region")
Near(took, 153, "walked around the ridge: the cave holds the Krol'dok Stronghold portal and is no way through")
took, names = Walk(EASTERN, 1417, 0.455, 0.884, 1417, 0.488, 0.879)
eq(next(names), nil, "the rope bridge east of the Thandol Span is crossed without the span")
ok(took < 22, "in under twenty seconds: " .. took)
took, names, region = Walk(EASTERN, 1431, 0.75, 0.46, 1431, 0.464, 0.476)
ok(region and eInfo.live[region], "the Twilight Grove stands on connected ground")
eq(names["Twilight Grove path"], 2, "reached from Darkshire by its south path")
Near(took, 169, "in under three minutes")
for _, who in ipairs({ { "the flight master", 0.4506, 0.4917, 169 }, { "Cliffwatcher Longhorn", 0.4567, 0.5072, 167 } }) do
    took, names, region = Walk(KALIMDOR, 1441, 0.33, 0.30, 1441, who[2], who[3])
    ok(region and kInfo.live[region] and kalimdor.zones[region] == 1441, who[1] .. " of Freewind Post stands on the mesa top")
    eq(names["Freewind Post lift"], 2, who[1] .. " is reached by the lift")
    Near(took, who[4], who[1] .. " from under the Great Lift, the ride counted")
end
K.Done()
