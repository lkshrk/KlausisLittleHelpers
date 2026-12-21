local TT = dofile(".tools/tests/tomtom_stub.lua")
local deferred
ns.UI = { Defer = function(_, fn) if deferred then deferred[#deferred + 1] = fn else fn() end end }
addon("Features/RepFinder/Givers.lua"); addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Core/Guidance/Game.lua"); addon("Features/RepFinder/Map.lua"); addon("Features/RepFinder/MapMarks.lua")
local R = ns.RepFinder
local LOST = 666
local savedMap = rawget(_G, "C_Map")
_G.C_Map = { GetMapInfo = function(m) return m ~= LOST and {} or nil end }

local added, removed, existing = {}, {}, {}
local function Key(m, x, y, t) return m .. ":" .. x .. ":" .. y .. ":" .. tostring(t) end
local tomtom
tomtom = {
    AddWaypoint = function(_, m, x, y, o)
        local handle = { m, x, y, o.title }
        added[#added + 1] = { m = m, x = x, y = y, opts = o, handle = handle }
        return handle
    end,
    WaypointExists = function(_, m, x, y, t) return existing[Key(m, x, y, t)] == true end,
    RemoveWaypoint = function(_, handle)
        removed[#removed + 1] = handle
        if tomtom.onRemoved then tomtom.onRemoved("WaypointRemoved", handle) end
    end,
}
tomtom.callbacks = {}
tomtom.RegisterCallback = function(owner, event, fn)
    assert(type(owner) == "table" and (event == "WaypointRemoved" or event == "WaypointAdded" or event == "WaypointsReloaded" or event == "ArrowTargetChanged"), event)
    tomtom.registrations = (tomtom.registrations or 0) + 1
    tomtom.callbacks[event] = fn
    if event == "WaypointRemoved" then tomtom.onRemoved = fn end
end
local savedTomTom, savedTimer = rawget(_G, "TomTom"), rawget(_G, "C_Timer")
local timers = {}
_G.C_Timer = { After = function(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end }
local function RunTimers()
    local due = timers
    timers = {}
    for _, t in ipairs(due) do t.fn() end
    return #due
end
_G.TomTom = TT(tomtom)

local function Npc(name, m, x, y) return { name = name, mapID = m, x = x, y = y } end
local ekkal, rabine, scaldaron = Npc("Ekkal", 1447, 0.42, 0.38), Npc("Rabine", 1448, 0.1, 0.2), Npc("Scaldaron", 2557, 0.31, 0.73)
local fm = { faction = { id = 576 }, groups = {
    zones = {
        { name = "Azshara", quests = {
            { id = 1, canStart = true, giver = ekkal },
            { id = 2, canStart = true, giver = Npc("Ekkal", 1447, 0.42, 0.38) },
            { id = 3, inProgress = true, giver = Npc("Busy", 1447, 0.5, 0.5) },
            { id = 4, canStart = true, giver = { name = "Nowhere", zone = "Other" } },
        } },
        { name = "Felwood", quests = { { id = 5, canStart = true, giver = rabine } } },
    },
    repeatable = { { id = 6, canStart = true, repeatable = true, giver = Npc("Again", 1448, 0.9, 0.9) } },
    later = { { id = 7, awaitsItem = true, startItem = { name = "Head" }, dropFrom = scaldaron },
        { id = 10, awaitsItem = true, repeatable = true, startItem = { name = "Again" }, dropFrom = Npc("Farmed", 2557, 0.5, 0.5) } },
} }

local branch = { id = 22, canStart = true, giver = Npc("Branch", 1, 0.3, 0.3) }
local folded = { faction = { id = 2 }, recs = { [22] = branch }, groups = { zones = { { quests = {
    { id = 21, canStart = true, giver = ekkal, entry = { members = { [21] = true, [22] = true } } },
} } } } }
eq(#R.MarkTargets(folded), 2, "all available folded branches are marked")
local targets = R.MarkTargets(fm)
eq(#targets, 3, "two givers deduplicated by point, the drop NPC; no repeatable (giver or drop), in-progress or unlocated quest")
eq(targets[1].title, "Ekkal"); eq(targets[1].mapID, 1447); eq(targets[1].x, 0.42); eq(targets[1].y, 0.38)
eq(targets[2].title, "Rabine"); eq(targets[3].title, "Scaldaron", "the drop NPC of a quest waiting for its item")
eq(#R.MarkTargets({ faction = { id = 1 }, groups = { zones = {}, repeatable = {}, later = {} } }), 0)
eq(#R.MarkTargets(nil), 0)
local lostGiver = Npc("Lost", LOST, 0.5, 0.5)
local behind = { faction = { id = 3 }, groups = { zones = { { quests = {
    { id = 31, canStart = true, giver = lostGiver },
    { id = 32, canStart = true, giver = Npc("Hinted", LOST, 0.6, 0.6),
        hint = { entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance" } } },
} } } } }
local lostTargets = R.MarkTargets(behind)
eq(#lostTargets, 1, "an NPC on a map the client lacks, without an entrance, is no mark target")
eq(lostTargets[1].mapID, 1444, "an NPC behind a known entrance marks the entrance, as the detail pin does")
eq(lostTargets[1].x, 0.59); eq(lostTargets[1].title, "Hinted via Dire Maul entrance")
eq(R.CanShowOnMap(behind.groups.zones[1].quests[1]), false, "the same verdict as the detail pin")
local unplaced = { id = 33, canStart = true, giver = { name = "Unplaced" },
    hint = { entrance = { mapID = 1445, x = 0.2, y = 0.3, name = "Cave mouth" } } }
local cave = R.MarkTargets({ faction = { id = 4 }, groups = { zones = { { quests = { unplaced } } } } })
eq(R.CanShowOnMap(unplaced), true, "a giver with no map of its own but a known entrance can be shown")
eq(#cave, 1, "and is a mark target too"); eq(cave[1].mapID, 1445); eq(cave[1].title, "Unplaced via Cave mouth")
local bare = { id = 34, canStart = true, giver = { name = "Bare", mapID = 1447 } }
eq(R.CanShowOnMap(bare), false); eq(#R.MarkTargets({ faction = { id = 5 }, groups = { zones = { { quests = { bare } } } } }), 0,
    "a giver without coordinates is neither shown nor marked")

eq(#R.Unmarked(targets), 3, "nothing marked yet")
R.MarkAll(fm)
eq(#added, 3); eq(added[1].opts.crazy, false, "never takes the arrow"); eq(added[1].opts.from, "KlausisLittleHelpers")
eq(added[1].opts.persistent, false); eq(added[1].opts.title, "Ekkal")

local other = { faction = { id = 529 }, groups = { zones = { { quests = {
    { id = 8, canStart = true, giver = Npc("Mine", 1, 0.1, 0.1) },
    { id = 9, canStart = true, giver = Npc("Theirs", 1, 0.2, 0.2) } } } } } }
existing[Key(1, 0.2, 0.2, "Theirs")] = true
local open = R.Unmarked(R.MarkTargets(other))
eq(#open, 1, "a target with a waypoint is not unmarked"); eq(open[1].title, "Mine")
R.MarkAll(other)
eq(#added, 4, "an existing waypoint is skipped"); eq(added[4].opts.title, "Mine")

existing[Key(1, 0.1, 0.1, "Mine")] = true
R.MarkAll(other); eq(#added, 4, "nothing new to add")
eq(#R.Unmarked(R.MarkTargets(other)), 0, "every target has a waypoint")

local jobs = {}
ns.UI.Defer = function(key, fn) jobs[key] = fn end
existing[Key(1, 0.1, 0.1, "Mine")] = nil
existing[Key(1, 0.2, 0.2, "Theirs")] = nil
added = {}
R.MarkAll(fm); R.MarkAll(other)
for _, fn in pairs(jobs) do fn() end
eq(#added, 5, "deferred marks for both factions are added")
ns.UI.Defer = function(_, fn) if deferred then deferred[#deferred + 1] = fn else fn() end end
added = {}
local done = 0
eq(select("#", R.MarkAll(fm, function() done = done + 1 end)), 0, "marking returns nothing"); eq(#added, 3)
eq(done, 0, "no extra callback when the marks are added at once")
added, deferred = {}, {}
R.MarkAll(fm, function() done = done + 1 end)
eq(#deferred, 1); eq(#added, 0, "in combat nothing is added yet"); eq(done, 0)
deferred[1](); deferred = nil
eq(#added, 3); eq(done, 1, "the caller redraws after the deferred add")
eq(tomtom.registrations, 4, "the provider callbacks are registered once each")
ok(tomtom.callbacks.WaypointAdded, "a waypoint added elsewhere refreshes the count too")

local redraws, shown, fullRedraws = 0, true, 0
local detailRec = { id = 1 }
R.window = { IsShown = function() return shown end, page = { fm = {}, IsShown = function() return true end,
    markAll = { Refresh = function() redraws = redraws + 1 end },
    detail = { rec = detailRec, mapButton = { Update = function(_, rec) eq(rec, detailRec, "the detail pin refreshes for its quest") end } } } }
local savedRedraw = R.Redraw
R.Redraw = function() fullRedraws = fullRedraws + 1 end
timers = {}
tomtom.onRemoved("WaypointRemoved", { 1 })
eq(redraws, 0, "the redraw waits for the next frame")
for i = 1, 5 do tomtom.onRemoved("WaypointRemoved", { i }) end
tomtom.callbacks.WaypointAdded("WaypointAdded", { 9 })
eq(#timers, 1, "a burst of callbacks queues one redraw"); eq(timers[1].delay, 0)
RunTimers(); eq(redraws, 1, "a burst of removals and adds redraws the shown window once")
tomtom.callbacks.WaypointAdded("WaypointAdded", { 9 }); RunTimers()
eq(redraws, 2, "a waypoint added elsewhere redraws the shown window")
tomtom.onRemoved("WaypointRemoved", { 1 })
shown = false
RunTimers()
eq(redraws, 2, "a window hidden before the frame ends is not redrawn")
tomtom.onRemoved("WaypointRemoved", { 1 }); RunTimers()
eq(redraws, 2, "a hidden window is not redrawn")
shown = true
tomtom.onRemoved("WaypointRemoved", { 1 }); RunTimers()
eq(redraws, 3, "after a skipped redraw the next callback redraws again")
eq(fullRedraws, 0, "a waypoint change refreshes the mark state without rebuilding the quest list")
R.window, R.Redraw = nil, savedRedraw

local plain = { AddWaypoint = function(_, m, x, y, o) added[#added + 1] = { handle = { m, x, y, o.title } }; return added[#added].handle end }
_G.TomTom = TT(plain)
added = {}
eq(#R.Unmarked(targets), 3, "without WaypointExists every target counts as unmarked")
R.MarkAll(fm); eq(#added, 3)

_G.TomTom = nil
added = {}
R.MarkAll(fm); eq(#added, 0); eq(#R.Unmarked(targets), 3)

local settings = { provider = "auto" }
ns.GetSettings = function() return settings end
_G.C_Map.SetUserWaypoint = function() end
_G.C_Map.ClearUserWaypoint = function() end
_G.C_Map.CanSetUserWaypointOnMap = function() return true end
local savedPoint, savedTrack = rawget(_G, "UiMapPoint"), rawget(_G, "C_SuperTrack")
_G.UiMapPoint = { CreateFromCoordinates = function() return {} end }
_G.C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end }
local GAME_TIP = "Game waypoint shows one waypoint at a time. Choose TomTom in the General settings."
added = {}
eq(ns.Waypoints.Provider().key, "game", "without TomTom the game provider resolves")
eq(ns.Waypoints.ManyMarksReason(), "Install TomTom to mark many places.", "TomTom missing")
R.MarkAll(fm); eq(#added, 0, "the game provider marks one place at a time, so Mark all adds nothing")
_G.TomTom = TT(tomtom)
settings.provider = "game"
eq(ns.Waypoints.ManyMarksReason(), GAME_TIP, "TomTom there but not chosen")
local realAddAll, addAllCalls = ns.Waypoints.AddAll, 0
ns.Waypoints.AddAll = function(...) addAllCalls = addAllCalls + 1; return realAddAll(...) end
R.MarkAll(fm); eq(#added, 0, "a click adds nothing while the game provider is chosen")
eq(addAllCalls, 0, "and Wp.AddAll is not even called")
ns.Waypoints.AddAll = realAddAll
_G.C_AddOns.GetAddOnMetadata = function() return "v4.3.12" end
settings.provider = "auto"
eq(ns.Waypoints.Provider().key, "game", "an old TomTom falls back to the game provider")
eq(ns.Waypoints.ManyMarksReason(), "Update TomTom to 4.4.0 or newer.", "an old TomTom is not reported missing")
R.MarkAll(fm); eq(#added, 0)
_G.C_AddOns.GetAddOnMetadata = function() return "v4.5.0-release" end
settings.provider = "tomtom"
R.MarkAll(fm); eq(#added, 3, "with TomTom chosen the marks are added")
eq(ns.Waypoints.ManyMarksReason(), nil)

local shownWindow, redraws2 = true, 0
R.window = { IsShown = function() return shownWindow end }
R.Redraw = function() redraws2 = redraws2 + 1 end
ns.Waypoints.ProviderChanged()
settings.provider = "game"
ns.Waypoints.ProviderChanged()
eq(redraws2, 1, "a provider change redraws the shown Rep Finder")
shownWindow = false
settings.provider = "tomtom"
ns.Waypoints.ProviderChanged()
eq(redraws2, 1, "a hidden window is left alone")
R.window, R.Redraw = nil, nil
_G.UiMapPoint, _G.C_SuperTrack = savedPoint, savedTrack

local function Offenders(read)
    local bad = {}
    local list = io.popen("find Features -name '*.lua'")
    for path in list:lines() do
        local f = io.open(path, "rb")
        if f then
            local text = read and read(path) or f:read("*a")
            f:close()
            if text:find("HasTomTom", 1, true) then bad[#bad + 1] = path end
        end
    end
    list:close()
    return bad
end
eq(#Offenders(), 0, "no feature names HasTomTom")
ok(#Offenders(function() return "x = R.HasTomTom()" end) > 0, "the scan fails on a seeded violation")
_G.TomTom, _G.C_Timer, _G.C_Map = savedTomTom, savedTimer, savedMap
