addon("Data/Maps/Terrain.lua")
addon("Features/TurnInRoute/RouteTerrainGrid.lua"); addon("Features/TurnInRoute/RouteTerrainField.lua"); addon("Features/TurnInRoute/RouteTerrainNear.lua")
addon("Features/TurnInRoute/RouteTerrain.lua")
local RT, RF = ns.RouteTerrain, ns.RouteTerrainField

local DIGITS = {}
for code = 35, 126 do
    if code ~= 92 and code ~= 93 then DIGITS[#DIGITS + 1] = string.char(code) end
end
eq(#DIGITS, 90, "ninety digits")
local function Text(values)
    local out = {}
    for i, v in ipairs(values) do out[i] = DIGITS[math.floor(v / 90) + 1] .. DIGITS[v % 90 + 1] end
    return table.concat(out)
end

local c = {
    instance = 1, left = 1000, top = 1000, cell = 10, rows = 6, cols = 8,
    zones = { 11 },
    grid = { { 1, 8 }, { 1, 8 }, { 1, 2, 0, 2, 1, 4 }, { 1, 2, 0, 2, 1, 4 }, { 1, 8 }, { 1, 8 } },
    portals = { { 1, 2, 1000, 1000 } }, links = {}, dist = {}, swim = {},
    field = { block = 2, unit = 3, [1] = { 0, 0, { 1, 7 }, { { 0, 4 }, { 0, 1, 2, 2 }, { 0, 4 } },
        Text({ 0, 10, 20, 30, 10, 200, 40, 20, 30, 40, 50 }), Text({ 100, 90, 62, 70, 90, 60, 50, 80, 70, 60, 8099 }) } },
}
local function At(x, y, extra)
    local v = extra or {}
    v.wx, v.wy, v.terrain, v.regions = x, y, c, { 1 }
    return v
end
eq(RF.Size(c), 20, "a block is two cells")
eq(RF.Index(c, 1, 7), 2); eq(RF.Index(c, 1, 3), nil, "a ref without a field"); eq(RF.Index(c, 2, 1), nil, "a region without fields")
eq(RF.Reach(c, 2, 990, 990), nil)
local reach = RF.Reach(c, 1, 990, 990)
eq(reach[1], 0, "at a block centre the block's own value"); eq(reach[2], 300)
reach = RF.Reach(c, 1, 980, 990)
eq(reach[1], 15, "halfway between two centres the mean of both, in yards")
reach = RF.Reach(c, 1, 930, 930)
eq(reach[2], 8099 * 3, "the largest value two characters hold")
reach = RF.Reach(c, 1, 951, 971)
eq(reach[1], 600, "a neighbour more than SPREAD blocks of walking away is behind a wall and left out of the blend")
ok(reach[2] > 180 and reach[2] < 186, "while a field without the wall blends: " .. reach[2])
reach = RF.Reach(c, 1, 970, 970)
ok(reach ~= nil and reach[1] == 30, "a point on no block of the region takes the nearest block's value unblended: " .. tostring(reach and reach[1]))
eq(RF.Reach(c, 1, 700, 700), nil, "and none when no block is within reach")
eq(RF.Apart({ 10, 500, 70 }, { 40, 100, 60 }), 400, "the largest difference to one node bounds the walk between two points")

local node = At(1000, 1000, { node = 1 })
local far = At(930, 930)
eq(RT.Walk(node, far), 150, "a stop to a node costs the node's field at the stop")
eq(RT.Walk(far, node), 150, "either way")
local hidden = At(951, 971)
eq(RT.Walk(node, hidden), 600, "also where the straight line is short")
local close = At(990, 990)
local line = math.sqrt(200)
c.field[1][5] = Text({ 30, 10, 20, 30, 10, 200, 40, 20, 30, 40, 50 })
ok(math.abs(RT.Walk(node, close) - line * RT.DETOUR) < 1e-9, "within one block of the node the line estimate caps the field")
c.field[1][5] = Text({ 0, 10, 20, 30, 10, 200, 40, 20, 30, 40, 50 })
RF.Reach(c, 1, 990, 990)
eq(RT.Walk(node, At(990, 990)), line, "and no walk is under its straight line")
local a, b = At(990, 990), At(950, 970)
eq(RT.Walk(a, b), 600, "two stops are at least as far apart as their walks to one node differ")
local d, e = At(990, 990), At(970, 990)
ok(math.abs(RT.Walk(d, e) - 30) < 1e-9, "or their line times the field detour when that is longer: " .. RT.Walk(d, e))
local other = At(1000, 1000, { node = 3 })
ok(math.abs(RT.Walk(other, far) - math.sqrt(9800) * RT.DETOUR) < 1e-9, "a node without a field keeps the line estimate")
local saved = c.field
c.field = nil
ok(math.abs(RT.Walk(node, At(930, 930)) - math.sqrt(9800) * RT.DETOUR) < 1e-9, "data without fields keeps the line estimate")
c.field = saved

local function Blocks(entry)
    local n = 0
    for _, spans in ipairs(entry[4]) do
        local last = -1
        for k = 1, #spans, 2 do
            ok(spans[k] > last and spans[k + 1] > 0, "block runs ascend")
            last = spans[k] + spans[k + 1]
            n = n + spans[k + 1]
        end
    end
    return n
end
for ui, t in pairs(ns.Terrain) do
    eq(t.field.block, 4); eq(t.field.unit, 3)
    local nodes, fields = {}, 0
    local function Node(region, ref) nodes[region .. ":" .. ref] = true end
    for i, p in ipairs(t.portals) do Node(p[1], i); Node(p[2], i) end
    for i, l in ipairs(t.links) do Node(l[1], -i); Node(l[2], -i) end
    for region, entry in pairs(t.dist) do
        for _, ref in ipairs(entry[1]) do Node(region, ref) end
    end
    for region, entry in pairs(t.field) do
        if type(region) == "number" then
            local blocks = Blocks(entry)
            ok(blocks > 0 and entry[1] >= 0 and entry[2] >= 0, "a field has blocks on the grid")
            eq(#entry, 4 + #entry[3], "one string per ref in region " .. region)
            for i, ref in ipairs(entry[3]) do
                ok(nodes[region .. ":" .. ref] or ref > #t.portals, "a field ref is a node of its region: " .. region .. ":" .. ref)
                eq(#entry[4 + i], blocks * 2, "two characters a block")
                ok(not entry[4 + i]:find("[^#-Z%[%^_-~]"), "only the ninety digits")
                fields = fields + 1
            end
        end
    end
    for key in pairs(nodes) do
        local region, ref = key:match("^(%d+):(-?%d+)$")
        ok(RF.Index(t, tonumber(region), tonumber(ref)), "every node of " .. ui .. " has a field: " .. key)
    end
    ok(fields > 200, "fields of " .. ui .. ": " .. fields)
end

local kalimdor = ns.Terrain[1414]
local function Real(t, region, ref, x, y) return RF.Reach(t, region, x, y)[RF.Index(t, region, ref)] end
local shore
for i, p in ipairs(kalimdor.portals) do
    if math.abs(p[3] + 5531) < 3 and math.abs(p[4] - 1867) < 3 then shore = i end
end
ok(shore, "the Durotar - Azshara shore portal")
local coast = RT.Region(kalimdor, -5559, 2299)
eq(kalimdor.zones[coast], 1447, "south Azshara")
local walk = Real(kalimdor, coast, shore, -5559, 2299)
ok(walk > 3500 and walk < 4200, "433 yards across the cliffs is a walk of 3900 yards on the fine grid: " .. walk)
local ledge
for i, l in ipairs(kalimdor.links) do
    if l[8] == "Mount Hyjal ledge" then ledge = i end
end
local upper = RT.Region(kalimdor, -4014, 5563)
ok(upper == kalimdor.links[ledge][1] or upper == kalimdor.links[ledge][2], "the summit entrance stands on the ledge's upper region")
walk = Real(kalimdor, upper, -ledge, -4014, 5563)
ok(walk > 4100 and walk < 4600, "the ledge to the Hyjal Summit entrance is 4350 yards of road for 2100 in a line: " .. walk)
local pairsSeen, off = 0, 0
for _, t in pairs(ns.Terrain) do
    for region, entry in pairs(t.dist) do
        local refs, k = entry[1], 0
        local function Place(ref)
            if ref < 0 then
                local l = t.links[-ref]
                if l[1] == region then return l[3], l[4] end
                return l[5], l[6]
            end
            local point = ref > #t.portals and t.fixed[ref - #t.portals] or t.portals[ref]
            if ref > #t.portals then return point[1], point[2] end
            return point[3], point[4]
        end
        for i = 1, #refs do
            for j = i + 1, #refs do
                k = k + 1
                local values = RF.Reach(t, region, Place(refs[j]))
                local seen = values and values[RF.Index(t, region, refs[i])]
                pairsSeen = pairsSeen + 1
                if not seen or math.abs(seen - entry[2][k]) > math.max(150, entry[2][k] * 0.1) then off = off + 1 end
            end
        end
    end
end
eq(pairsSeen, 1654, "every stored node pair")
ok(off <= pairsSeen * 0.03, "a field read where a node stands agrees with the stored distance for 97 of 100 pairs: " .. off .. " off")
