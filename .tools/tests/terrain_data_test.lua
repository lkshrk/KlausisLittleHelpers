addon("Data/Terrain.lua")
addon("Data/ZoneGates.lua")
local T = ns.Terrain
ok(type(T) == "table", "Terrain data")

local function At(c, row, col)
    if row < 0 or row >= c.rows or col < 0 or col >= c.cols then return 0 end
    local runs, at = c.grid[row + 1], 0
    for i = 1, #runs, 2 do
        at = at + runs[i + 1]
        if col < at then return runs[i] end
    end
    return 0
end

local function Lookup(c, x, y)
    local col = math.floor((c.left - x) / c.cell)
    local row = math.floor((c.top - y) / c.cell)
    for radius = 0, 3 do
        for dr = -radius, radius do
            for dc = -radius, radius do
                local id = At(c, row + dr, col + dc)
                if id ~= 0 and math.max(math.abs(dr), math.abs(dc)) == radius then return id end
            end
        end
    end
    return 0
end

local function Dist(ax, ay, bx, by)
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

-- Walks around a mountain stay below this; a distance scaled by the cell size would not.
local MAX_RATIO, MAX_EXTRA = 5, 1000
-- Mount Hyjal and Shen'dralas: Kalimdor zone maps that Data/ZoneGates.lua leaves out as unconfirmed.
local EXTRA_ZONES = { [1414] = { [2482] = true, [2652] = true }, [1415] = {} }

local function Node(c, region, ref)
    if ref > 0 then
        local p = c.portals[ref]
        if p and (p[1] == region or p[2] == region) then return p[3], p[4] end
    else
        local l = c.links[-ref]
        if l and l[1] == region then return l[3], l[4] end
        if l and l[2] == region then return l[5], l[6] end
    end
end

local function CheckZones(c, ui)
    local bad = 0
    for _, z in ipairs(c.zones) do
        local listed = ns.Data.ZoneGates.zones[z]
        if not (z == 0 or (listed and listed.continent == ui) or EXTRA_ZONES[ui][z]) then bad = bad + 1 end
    end
    return bad
end

local function CheckGrid(c)
    local bad, seen = 0, false
    if #c.grid ~= c.rows then bad = bad + 1 end
    for _, runs in ipairs(c.grid) do
        local width = 0
        for i = 1, #runs, 2 do
            local id, count = runs[i], runs[i + 1]
            if id ~= 0 and not c.zones[id] then bad = bad + 1 end
            if id ~= 0 then seen = true end
            if count < 1 then bad = bad + 1 end
            width = width + count
        end
        if width ~= c.cols then bad = bad + 1 end
    end
    return bad + (seen and 0 or 1)
end

local function CheckJoins(c)
    local bad = 0
    for _, p in ipairs(c.portals) do
        if not (c.zones[p[1]] and c.zones[p[2]] and p[1] ~= p[2]) then bad = bad + 1 end
    end
    for _, l in ipairs(c.links) do
        if not (c.zones[l[1]] and c.zones[l[2]] and l[1] ~= l[2]) then bad = bad + 1 end
        if l[7] + 2 < Dist(l[3], l[4], l[5], l[6]) then bad = bad + 1 end
        if type(l[8]) ~= "string" or l[8]:find("[\128-\255]") then bad = bad + 1 end
    end
    return bad
end

local function CheckCoverage(c)
    local count, listed = {}, {}
    local function Add(region, ref)
        count[region] = (count[region] or 0) + 1
        listed[region .. ":" .. ref] = false
    end
    for i, p in ipairs(c.portals) do Add(p[1], i); Add(p[2], i) end
    for i, l in ipairs(c.links) do Add(l[1], -i); Add(l[2], -i) end
    for region, entry in pairs(c.dist) do
        for _, ref in ipairs(entry[1]) do
            if listed[region .. ":" .. ref] == false then listed[region .. ":" .. ref] = true end
        end
    end
    local bad = 0
    for key, found in pairs(listed) do
        local region = tonumber(key:match("^(%-?%d+):"))
        if not found and (c.dist[region] or count[region] > 1) then bad = bad + 1 end
    end
    return bad
end

local function CheckDistances(c)
    local bad = 0
    for region, entry in pairs(c.dist) do
        local nodes, d = entry[1], entry[2]
        if not c.zones[region] or #d ~= #nodes * (#nodes - 1) / 2 then bad = bad + 1 end
        local k = 0
        for i = 1, #nodes do
            for j = i + 1, #nodes do
                k = k + 1
                local ax, ay = Node(c, region, nodes[i])
                local bx, by = Node(c, region, nodes[j])
                local v = d[k]
                if not (ax and bx) or type(v) ~= "number" or v ~= v or v == math.huge then
                    bad = bad + 1
                else
                    local s = Dist(ax, ay, bx, by)
                    if v + 2 < s or v > MAX_RATIO * s + MAX_EXTRA then bad = bad + 1 end
                end
            end
        end
    end
    return bad
end

local function Copy(c, field, value)
    local out = {}
    for k, v in pairs(c) do out[k] = v end
    out[field] = value
    return out
end

for _, ui in ipairs({ 1414, 1415 }) do
    local c = T[ui]
    local tag = " continent " .. ui
    ok(type(c) == "table", tag)
    ok(#c.zones > 0, "regions" .. tag)
    eq(CheckZones(c, ui), 0, "region zones belong to the continent" .. tag)
    eq(CheckGrid(c), 0, "grid rows cover the columns with existing regions" .. tag)
    eq(CheckJoins(c), 0, "portals and links join two regions, links cost at least the straight line" .. tag)
    eq(CheckCoverage(c), 0, "every portal and link end is a distance node of its region" .. tag)
    eq(CheckDistances(c), 0, "distances finite, at least the straight line and at most the bound" .. tag)
end

local K = T[1414]
local zones = {}
for i, z in ipairs(K.zones) do zones[i] = z end
zones[1] = 1415
ok(CheckZones(Copy(K, "zones", zones), 1414) > 0, "seeded: a zone of the other continent is caught")
local grid = {}
for i, row in ipairs(K.grid) do grid[i] = row end
grid[1] = { #K.zones + 1, K.cols }
ok(CheckGrid(Copy(K, "grid", grid)) > 0, "seeded: an unknown region in the grid is caught")
local dist, dropped = {}, nil
for region, entry in pairs(K.dist) do
    if not dropped and #entry[1] > 2 then
        local nodes, d = {}, {}
        for i = 2, #entry[1] do nodes[#nodes + 1] = entry[1][i] end
        dist[region], dropped = { nodes, d }, region
    else
        dist[region] = entry
    end
end
ok(dropped and CheckCoverage(Copy(K, "dist", dist)) > 0, "seeded: a portal missing from its region's distances is caught")
local scaled = {}
for region, entry in pairs(K.dist) do
    local d = {}
    for i, v in ipairs(entry[2]) do d[i] = v * 10 end
    scaled[region] = { entry[1], d }
end
ok(CheckDistances(Copy(K, "dist", scaled)) > 0, "seeded: distances ten times too long are caught")

local floor = Lookup(K, -1300, -7300)
eq(K.zones[floor], 1449, "Un'Goro floor region")
local reached = {}
for _, p in ipairs(K.portals) do
    if p[1] == floor then reached[K.zones[p[2]]] = true end
    if p[2] == floor then reached[K.zones[p[1]]] = true end
end
for _, l in ipairs(K.links) do
    if l[1] == floor then reached[K.zones[l[2]]] = true end
    if l[2] == floor then reached[K.zones[l[1]]] = true end
end
ok(reached[1446], "Un'Goro floor reaches Tanaris")
ok(reached[1451], "Un'Goro floor reaches Silithus")
local others = 0
for zone in pairs(reached) do
    if zone ~= 1446 and zone ~= 1451 then others = others + 1 end
end
eq(others, 0, "Un'Goro floor reaches no other zone")
local crater = K.dist[floor]
eq(crater and #crater[1], 2, "Un'Goro floor has two distance nodes")
local walk = crater and crater[2][1]
ok(walk and walk >= 2800 and walk <= 3400, "Un'Goro ramp to Silithus pass walk is 2800 to 3400 yards: " .. tostring(walk))
