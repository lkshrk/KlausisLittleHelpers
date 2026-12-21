local TT = dofile(".tools/tests/tomtom_stub.lua")
ns.UI = { Defer = function(_, fn) fn() end }
local saved = {}
for _, k in ipairs({ "C_Map", "C_Timer", "TomTom", "debugprofilestop" }) do saved[k] = { rawget(_G, k) } end
_G.C_Map = { GetMapInfo = function() return {} end }
local timers, clock = {}, 0
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function Frames()
    local n = 0
    while #timers > 0 and n < 200 do
        n = n + 1
        table.remove(timers, 1)()
    end
    return n
end

local added, callbacks = 0, {}
local tomtom = {
    AddWaypoint = function(_, m, x, y, o)
        clock = clock + 1
        added = added + 1
        local handle = { m, x, y, o.title }
        if callbacks.WaypointAdded then callbacks.WaypointAdded("WaypointAdded", handle) end
        return handle
    end,
    RegisterCallback = function(_, event, fn) callbacks[event] = fn end,
}
_G.TomTom = TT(tomtom)
addon("Features/RepFinder/Givers.lua"); addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua")
addon("Core/Guidance/Game.lua"); addon("Features/RepFinder/Map.lua"); addon("Features/RepFinder/MapMarks.lua")
local R = ns.RepFinder

local refreshes = 0
local function Shown() return true end
local page = { IsShown = Shown, fm = {}, markAll = { Refresh = function() refreshes = refreshes + 1 end },
    detail = { mapButton = { Update = function() end } } }
R.window = { IsShown = Shown, page = page }

local quests = {}
for i = 1, 40 do
    quests[i] = { id = i, canStart = true, giver = { name = "Giver" .. i, mapID = 1447, x = i / 100, y = 0.5 } }
end
local fm = { faction = { id = 576 }, groups = { zones = { { name = "Azshara", quests = quests } } } }
Frames()
refreshes = 0

_G.debugprofilestop = function() return clock end
local done = 0
R.MarkAll(fm, function() done = done + 1 end)
ok(added > 0 and added < 40, "Mark all adds only the marks that fit in its frame: " .. added)
ok(Frames() >= 5, "and the rest over the next frames")
eq(added, 40, "every giver is marked")
eq(refreshes, 1, "the page refreshes its Mark all state once, when the marks are all there")
eq(done, 1, "and the caller hears once")

for k, v in pairs(saved) do _G[k] = v[1] end
R.window = nil
