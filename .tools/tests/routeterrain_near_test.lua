addon("Features/TurnInRoute/RouteTerrainGrid.lua"); addon("Features/TurnInRoute/RouteTerrainField.lua"); addon("Features/TurnInRoute/RouteTerrainNear.lua")
addon("Features/TurnInRoute/RouteTerrain.lua")
local RN, RT = ns.RouteTerrainNear, ns.RouteTerrain
local saved = { RANGE = RN.RANGE, LIMIT = RN.LIMIT, BUDGET = RN.BUDGET }

local function Digit(d) return string.char(d > 56 and d + 37 or d + 35) end
local function Number(v, count)
    local out = ""
    for _ = 1, count do
        out = Digit(v % 90) .. out
        v = math.floor(v / 90)
    end
    return out
end
local function Bits(masks)
    local out = {}
    for i = 1, #masks, 2 do
        out[#out + 1] = masks[i + 1] and Number(masks[i] + masks[i + 1] * 65536, 5) or Number(masks[i], 3)
    end
    return table.concat(out)
end
local function Column(col, rows)
    local mask = 65535
    for row = 0, 3 do
        if rows[row] then mask = mask - 2 ^ (row * 4 + col) end
    end
    return mask
end

local wall = Column(1, { [0] = true, true, true, true })
local gap = Column(1, { [0] = true, true })
local function Terrain()
    return {
        instance = 1, left = 1000, top = 1000, cell = 40, rows = 4, cols = 6, zones = { 11, 12 },
        grid = { { 1, 5, 0, 1 }, { 1, 5, 0, 1 }, { 1, 5, 0, 1 }, { 1, 3, 2, 2, 0, 1 } },
        fine = {
            per = 4,
            runs = { Digit(2) .. Digit(1), Digit(2) .. Digit(1), Digit(2) .. Digit(1), Digit(2) .. Digit(3) },
            bits = { Bits({ wall }), Bits({ wall }), Bits({ wall }), Bits({ gap, 1, 65534 }) },
        },
    }
end
local function Point(col, row) return 1000 - col * 10 - 5, 1000 - row * 10 - 5 end
local function Yards(c, region, ac, ar, bc, br)
    local ax, ay = Point(ac, ar)
    local bx, by = Point(bc, br)
    return RN.Yards(c, region, ax, ay, bx, by)
end

local c = Terrain()
RN.Begin()
eq(Yards(c, 1, 2, 1, 7, 1), false, "nothing in the way: the line stands")
local around = Yards(c, 1, 5, 1, 13, 1)
ok(around and around > 285 and around < 305, "a one-cell wall is walked around through its gap: " .. tostring(around))
eq(Yards(c, 1, 13, 1, 5, 1), around, "the same both ways")
eq(Yards(c, 1, 9, 1, 5, 1), false, "a point on the wall snaps to the open cell beside it")
eq(Yards(c, 1, 30, 1, 5, 1), nil, "a point with no open cell in reach is unknown")
eq(Yards(c, 1, 5, 15, 11, 15), false, "the gap itself is open")
eq(Yards(c, 2, 17, 15, 19, 13), false, "a mask of one closed cell leaves the rest open")
eq(Yards(c, 2, 12, 12, 17, 13), nil, "cells of another region are not walked")
eq(RN.Yards({ rows = 1, cols = 1, cell = 40, left = 0, top = 0, grid = { { 1, 1 } } }, 1, -5, -5, -30, -30), nil, "no mask: unknown")

RN.BUDGET = 0
RN.Begin()
eq(Yards(c, 1, 5, 1, 13, 1), around, "a walk found before costs nothing again")
eq(Yards(c, 1, 5, 2, 13, 2), nil, "a spent budget leaves a new blocked pair unknown")
eq(Yards(c, 1, 2, 2, 7, 2), false, "and still sees a clear line")
RN.BUDGET = saved.BUDGET
RN.Begin()
ok(Yards(c, 1, 5, 2, 13, 2), "the next plan gets a fresh budget")

local function Walks(budget, ...)
    RN.BUDGET = budget
    local co = coroutine.create(function(...) RN.Begin(); return Yards(Terrain(), ...) end)
    local _, yards = coroutine.resume(co, ...)
    return yards
end
local cost = 1
while not Walks(cost, 1, 5, 1, 13, 1) do cost = cost + 1 end
RN.BUDGET = cost + math.floor(cost / 2)
local job = coroutine.create(function()
    RN.Begin()
    coroutine.yield()
    return Yards(Terrain(), 1, 5, 1, 13, 1)
end)
coroutine.resume(job)
RN.Begin()
Yards(Terrain(), 1, 5, 1, 13, 1)
Yards(Terrain(), 1, 5, 2, 13, 2)
local _, resumed = coroutine.resume(job)
RN.BUDGET = saved.BUDGET
ok(resumed, "a plan run while a job is paused does not spend the job's budget")

local short = Terrain()
RN.LIMIT = 5
RN.Begin()
eq(Yards(short, 1, 5, 1, 13, 1), nil, "a search over its limit is unknown")
RN.LIMIT = saved.LIMIT
eq(Yards(short, 1, 5, 1, 13, 1), nil, "and stays so")

local shut = Terrain()
shut.fine.bits[4] = Bits({ wall, 1, 65534 })
RN.Begin()
eq(Yards(shut, 1, 5, 1, 13, 1), nil, "a wall with no gap: unknown, the stored estimate decides")

local wet = Terrain()
wet.wet = { {}, {}, {}, { 0, 6 } }
RN.Begin()
local swum = Yards(wet, 1, 5, 1, 13, 1)
ok(swum > around + 5 and swum < around * RN.SWIM, "wet cells on the way are swum: " .. swum)

addon("Data/Maps/Terrain.lua")
for _, id in ipairs({ 1414, 1415 }) do
    local t = ns.Terrain[id]
    eq(t.fine.per, 4)
    eq(#t.fine.runs, t.rows, id .. ": one run text a row"); eq(#t.fine.bits, t.rows)
    local bad
    for row = 1, t.rows do
        local runs, bits = t.fine.runs[row], t.fine.bits[row]
        local total, unlike, pos, on = 0, 0, 1, false
        while pos <= #runs do
            local b = runs:byte(pos)
            local n = b > 91 and b - 37 or b - 35
            pos = pos + 1
            if n == 89 then
                local hi, lo = runs:byte(pos, pos + 1)
                n = (hi > 91 and hi - 37 or hi - 35) * 90 + (lo > 91 and lo - 37 or lo - 35)
                pos = pos + 2
            end
            total = total + n
            if on then unlike = unlike + n end
            on = not on
        end
        if total > t.cols or #bits ~= math.floor(unlike / 2) * 5 + unlike % 2 * 3 then
            bad = bad or row
        end
        for _, b in ipairs({ (runs .. bits):byte(1, -1) }) do
            if b < 35 or b > 126 or b == 92 or b == 93 then bad = bad or row end
        end
    end
    eq(bad, nil, id .. ": every row's runs fit the grid and its masks fit the runs")
end

local kalimdor = ns.Terrain[1414]
RN.Begin()
local org = RT.Region(kalimdor, -4573, 1795)
local cleft = RN.Yards(kalimdor, org, -4573, 1795, -4429, 1652)
ok(cleft and cleft > 840 and cleft < 900, "Orgrimmar: 203 yards apart through a canyon wall is 861 yards on foot: " .. tostring(cleft))
eq(RN.Yards(kalimdor, org, -4223, 1938, -4122, 1649), false, "Orgrimmar: along the Drag nothing is in the way")
local function Walk()
    local va = { wx = -4573, wy = 1795, instance = 1, regions = { org }, terrain = kalimdor }
    local vb = { wx = -4429, wy = 1652, instance = 1, regions = { org }, terrain = kalimdor }
    return RT.Walk(va, vb)
end
eq(Walk(), cleft, "two stops of one region take the walk around the wall")
RN.RANGE = 100
local far = Walk()
ok(far < cleft, "stops farther apart than the range keep the stored estimate: " .. far)
for k, v in pairs(saved) do RN[k] = v end
