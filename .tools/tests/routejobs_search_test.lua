addon("Features/TurnInRoute/TurnInRouteGraph.lua")
addon("Features/TurnInRoute/RouteSearch.lua")
addon("Features/TurnInRoute/RouteTerrainGrid.lua")
addon("Features/TurnInRoute/RouteTerrainField.lua")
addon("Features/TurnInRoute/RouteTerrainNear.lua")
addon("Features/TurnInRoute/RoutePath.lua")
local G, P = ns.RouteGraph, ns.RoutePath

local savedTimer, savedClock = _G.C_Timer, _G.debugprofilestop
local queue, clock = {}, 0
_G.C_Timer = { After = function(_, fn) queue[#queue + 1] = fn end }
local function InJob(fn)
    clock = 0
    _G.debugprofilestop = function() clock = clock + 1; return clock end
    local frames, result = 0, nil
    ns.Async.Run("KLH_SearchTest", function() result = { fn() } end)
    while #queue > 0 do
        frames = frames + 1
        table.remove(queue, 1)()
    end
    _G.debugprofilestop = nil
    return frames, result
end

math.randomseed(5)
local cost, keys = {}, {}
for a = 1, 12 do
    keys[a], cost[a] = a, {}
    for b = 1, 12 do cost[a][b] = a == b and 0 or math.random(1, 100) end
end
local path, total = G.ShortestPath(cost, keys)
local frames, result = InJob(function() return G.ShortestPath(cost, keys) end)
ok(frames > 0, "the exact order of 12 stops yields inside a job: " .. frames .. " frames")
eq(table.concat(result[1], ","), table.concat(path, ","), "and finds the same order")
eq(result[2], total, "at the same cost")

local cols = 200
local function Move(_, _, row, col, length)
    if row < 0 or row >= cols or col < 0 or col >= cols then return nil end
    if col == 100 and row > 10 then return nil end
    return length, 0
end
local whole = P.Run(P.Begin(cols, 150, 20, 150, 180, Move, 1, 100000), math.huge)
ok(type(whole) == "table" and #whole > 0, "a search around a wall finds a way")
frames, result = InJob(function() return P.Run(P.Begin(cols, 150, 20, 150, 180, Move, 1, 100000), math.huge) end)
ok(frames > 0, "a path search yields inside a job: " .. frames .. " frames")
eq(table.concat(result[1], ","), table.concat(whole, ","), "and finds the same cells")

local s = P.Begin(cols, 150, 20, 150, 180, Move, 1, 100000)
clock = 0
_G.debugprofilestop = function() clock = clock + 1; return clock end
ns.Async.Run("KLH_SearchTest", function() P.Run(s, math.huge) end)
ns.Async.Cancel("KLH_SearchTest")
queue = {}
_G.debugprofilestop = nil
ok(s.settled > 0, "the cancelled search got under way")
local cells = P.Run(s, math.huge)
eq(table.concat(cells or {}, ","), table.concat(whole, ","), "a search left by a cancelled job carries on to the same cells")

_G.C_Timer, _G.debugprofilestop = savedTimer, savedClock
