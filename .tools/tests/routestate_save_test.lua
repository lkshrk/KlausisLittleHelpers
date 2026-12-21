local store = {}
ns.CharData = function(key) store[key] = store[key] or {}; return store[key] end
local savedCopy = rawget(_G, "CopyTable")
local copies = 0
_G.CopyTable = function(t)
    copies = copies + 1
    local c = {}
    for k, v in pairs(t) do c[k] = type(v) == "table" and _G.CopyTable(v) or v end
    return c
end
addon("Features/TurnInRoute/RouteState.lua")
local St = ns.RouteState

local function Point(name, x) return { kind = "stop", name = name, zone = "Zone", mapID = 1, x = x, y = 0, wx = x, wy = 0, instance = 0 } end
local function Leg(n)
    local stop = Point("S" .. n, n)
    stop.quests, stop.questIds, stop.levels, stop.sourceKeys = { "A", "B" }, { n * 10, n * 10 + 1 }, { 1, 2 }, { "quests", "quests" }
    local path = {}
    for i = 1, 20 do path[i] = { wx = i, wy = n, zones = { 1 } } end
    return { number = n, stop = stop, time = 5, steps = {
        { kind = "ground", from = Point("a", 0), to = Point("b", n), path = path },
        { kind = "flight", from = Point("c", 1), to = Point("d", 2), hops = { 1, 2 } },
    } }
end
for n = 1, 5 do St.legs[n] = Leg(n) end
St.SetStart(Point("start", 0))
St.SetMeta({ "quests" })

St.Save()
local first = St.Saved()
eq(#first.legs, 5, "every open leg is saved")
eq(#first.legs[2].steps[1].path, 20, "with its path")
copies = 0
St.Save()
local second = St.Saved()
ok(second ~= first, "each save writes a new route table")
eq(second.legs[3], first.legs[3], "an unchanged leg is not copied again")
eq(copies, 1, "a save of an unchanged route copies only the source list: " .. copies)

St.legs[2].steps[2].passed, St.legs[2].steps[2].taken = true, true
table.remove(St.legs[4].stop.questIds, 1); table.remove(St.legs[4].stop.quests, 1)
table.remove(St.legs[4].stop.levels, 1); table.remove(St.legs[4].stop.sourceKeys, 1)
St.legs[5].done = true
St.Save()
local third = St.Saved()
eq(#third.legs, 4, "a done leg is left out")
eq(third.legs[2].steps[2].passed, true, "a passed step is saved again")
eq(third.legs[2].steps[2].taken, true)
eq(third.legs[2].steps[1], second.legs[2].steps[1], "its other steps are kept")
eq(table.concat(third.legs[4].stop.questIds, ","), "41", "a stop that lost a quest is saved again")
eq(third.legs[4].stop.sourceKeys[1], "quests")
eq(third.legs[1], second.legs[1], "the other legs are kept")
St.legs[1].stop.levels = { 9, 9 }
St.Save()
eq(St.Saved().legs[1].stop.levels[1], 9, "a stop given new lists is saved again")
St.legs[1].time = 7
St.Save()
eq(St.Saved().legs[1].time, 7, "a new leg time is saved")

St.SetStart(nil)
St.Save()
eq(St.Saved(), nil, "no route start, no saved route")
_G.CopyTable = savedCopy
