local charStore = {}
ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
eq(ns.RouteTravel.PlayerPosition(), nil)
local RP = ns.RoutePlanner
local a = { name = "N", mapID = 1, x = 0.5, y = 0.5, quests = { "Q1" }, questIds = { 1 } }
local b = { name = "N", mapID = 1, x = 0.5, y = 0.5, quests = { "W1" }, questIds = { 9 } }
local m = RP.MergeStops({ { a }, { b } })
eq(#m, 1); eq(#m[1].questIds, 2)
eq(m[1].quests[2], "W1"); eq(#a.questIds, 1, "sources keep their stops")
a.levels = { 12 }
m = RP.MergeStops({ { a }, { b } })
eq(m[1].levels[1], 12); eq(m[1].levels[2], false)
eq(ns.RouteState.Meta().kind, "turnin")
local c = { name = "C", mapID = 1, x = 0.5004, y = 0.4996, quests = { "Q2" }, questIds = { 2 } }
local d = { name = "D", mapID = 2, x = 0.5, y = 0.5, quests = { "Q3" }, questIds = { 3 } }
m = RP.MergeStops({ { a, d }, { c } })
eq(#m, 2); eq(#m[1].questIds, 2, "same spot within 0.1 %"); eq(m[2].mapID, 2)
local p = { name = "P", mapID = 1, x = 0.5, y = 0.5, quests = { "P1" }, questIds = { 4 }, pickup = true }
eq(RP.MergeStops({ { p } })[1].pickup, true, "a lone pickup stop stays a pickup")
eq(RP.MergeStops({ { p }, { a } })[1].pickup, nil, "a pickup merged with a turn-in is not a pickup")
RP.RegisterSource("bad", { title = "Bad", order = 2, collect = function() error("boom") end })
RP.RegisterSource("good", { title = "Good", order = 1, collect = function() return { a }, 2 end })
local stops, unknown, count, failed = RP.Collect({ "good", "bad" })
eq(#stops, 1); eq(unknown, 2); eq(count, 1); eq(failed[1], "Bad")
eq(RP.Sources()[1].key, "good"); eq(RP.Sources()[2].title, "Bad")
eq(#RP.Collect({ "missing" }), 0)
eq(table.concat(RP.WaypointSteps("add", true), ","), "remove-route,add")
eq(table.concat(RP.WaypointSteps("add", false), ","), "add")
eq(table.concat(RP.WaypointSteps("replace", true), ","), "remove-route,clear-all,add")
eq(table.concat(RP.WaypointSteps("replace", false), ","), "clear-all,add")
eq(table.concat(RP.WaypointSteps(false, true), ","), "remove-route")
eq(#RP.WaypointSteps(false, false), 0)
eq(RP.Active(), false)

local log, valid, nextUid = {}, {}, 0
local registry = { [1] = {} }
local TomTom = {
    AddWaypoint = function(_, mapID)
        nextUid = nextUid + 1
        local uid = { mapID, id = nextUid }
        valid[uid] = true
        registry[1][uid.id] = uid
        log[#log + 1] = "add"
        return uid
    end,
    RemoveWaypoint = function(_, uid) valid[uid] = nil; registry[1][uid.id] = nil; log[#log + 1] = "remove:" .. uid.id end,
    IsValidWaypoint = function(_, uid) log[#log + 1] = "valid"; return valid[uid] == true end,
    waypoints = registry,
    ClearAllWaypoints = function() log[#log + 1] = "hide-only" end,
    DefaultCallbacks = function() log[#log + 1] = "callbacks"; return { distance = {} } end,
    SetCrazyArrow = function() log[#log + 1] = "arrow" end,
    RegisterCallback = function() end,
    IsCrazyArrowEmpty = function() return true end,
    ClearCrazyArrowPoint = function() end,
}
local frame = { RegisterEvent = function() end, SetScript = function() end }
local saved = {}
local oldAddons = _G.C_AddOns
for k, v in pairs({
    IsInInstance = function() return false end, TomTom = TomTom, C_AddOns = { GetAddOnMetadata = function() return "v4.4.1-release" end }, WorldMapFrame = { IsShown = function() return false end },
    C_Timer = { After = function() end }, CreateFrame = function() return frame end,
    hooksecurefunc = function() end, CopyTable = function(t) local copy = {} for k2, v2 in pairs(t) do copy[k2] = v2 end return copy end,
    wipe = function(t) for k2 in pairs(t) do t[k2] = nil end return t end, KLH_CharDB = {},
}) do
    saved[k] = rawget(_G, k); _G[k] = v
end
local detached, windowOptions = 0, nil
ns.RouteWindow.Create = function(opts) windowOptions = opts; return { Render = function() end, Show = function() end, Hide = function() end,
    Detach = function() detached = detached + 1 end } end
ns.Print = function() end
RP.Init({ hbd = {}, onRefresh = function() end })
ns.RouteState.SetMeta({ 'repfinder' }, 'pickup')
eq(windowOptions.canReattach(), false, 'inactive Rep Finder route cannot reattach')
local function OnePlan()
    local stop = { kind = "stop", name = "N", zone = "Z", mapID = 1, x = 0.5, y = 0.5, quests = { "Q" }, questIds = { 1 } }
    return { start = { kind = "start", name = "Start" }, route = { { stop = stop, steps = {} } } }
end
local function Kinds()
    local out = {}
    for _, entry in ipairs(log) do
        if entry:sub(1, 7) == "remove:" then out[#out + 1] = "remove" elseif entry == "clear-all" or entry == "add" then out[#out + 1] = entry end
    end
    return table.concat(out, ",")
end
local function Removed()
    local out = {}
    for _, entry in ipairs(log) do
        if entry:sub(1, 7) == "remove:" then out[#out + 1] = tonumber(entry:sub(8)) end
    end
    return out
end
local function Same(x, y)
    table.sort(x); table.sort(y)
    return table.concat(x, ",") == table.concat(y, ",")
end
eq(RP.Start(OnePlan(), { waypoints = "add" }), 1); eq(RP.Active(), true)
ns.RouteState.SetMeta({ 'repfinder' }, 'pickup')
eq(windowOptions.canReattach(), true, 'active Rep Finder pickup route can reattach')
ns.RouteState.SetMeta({ 'repfinder-turnin' }, 'turnin')
eq(windowOptions.canReattach(), true, 'active Rep Finder turn-in route can reattach')
ns.RouteState.SetMeta({ 'questie' }, 'turnin')
eq(windowOptions.canReattach(), false, 'standalone route cannot reattach')
ns.RouteState.SetMeta({ 'repfinder', 'questie' }, 'turnin')
eq(windowOptions.canReattach(), false, 'mixed source route cannot reattach')
ns.RouteState.SetMeta(nil, 'turnin')
local detachBefore = detached
RP.Start(OnePlan(), { waypoints = "add", preservePlacement = true })
eq(detached, detachBefore, 'refresh keeps attached placement')
local userUid = { 1, id = 99 }
registry[1][99] = userUid; valid[userUid] = true
local previous = { nextUid }
wipe(log)
RP.Start(OnePlan(), { waypoints = "replace" })
eq(Kinds(), "remove,remove,add", "replace removes the route, then every remaining waypoint, then adds")
local removed = Removed()
ok(Same(removed, { previous[1], 99 }), "replace removes the previous start's uid and the user's")
eq(registry[1][99], nil, "user waypoint removed from TomTom.waypoints")
for _, entry in ipairs(log) do ok(entry ~= "hide-only", "never ClearAllWaypoints") end
previous = { nextUid }
wipe(log)
RP.Start(OnePlan(), { waypoints = "add" })
eq(Kinds(), "remove,add", "add never clears")
ok(Same(Removed(), previous), "add removes only the previous start's uid")
previous = { nextUid }
wipe(log)
RP.Start(OnePlan(), { waypoints = false })
eq(Kinds(), "remove", "false still removes the route's own waypoints")
ok(Same(Removed(), previous), "false removes the previous start's uid")
eq(RP.Start(OnePlan(), { waypoints = "add" }), 1)
_G.TomTom = nil
wipe(log)
RP.Start(OnePlan(), { waypoints = "replace" })
local beforeAbort = detached
RP.Abort()
ok(detached > beforeAbort, 'stopping detaches the route window')
RP.ShowEmpty('turnin', { 'questie' }, 'Empty')
eq(#log, 0, "no TomTom, no calls")
RP.Start(OnePlan(), {})
local beforeComplete = detached
windowOptions.onSkip(ns.RouteState.legs[1])
ok(detached > beforeComplete, 'completing detaches the route window')
RP.ShowEmpty('turnin', { 'questie' }, 'Empty')
eq(table.concat(RP.RestoreKeep({ 5, 6, 7 }, function(id) return id == 6 end), ","), "1,3", "restore drops only turned-in quests")
eq(#RP.RestoreKeep({}, function() return false end), 0)
local settings = { RepFinder = {}, TurnInRoute = { useShortestPath = false } }
ns.GetSettings = function(key) return settings[key] end
ns.UI = { Defer = function(_, fn) fn() end }
ns.RepFinderLogic = {}
addon("Features/RepFinder/State.lua")
addon("Features/RepFinder/Givers.lua")
addon("Features/RepFinder/Route.lua")
local R = ns.RepFinder
R.RegisterRouteSource()
local now, timers = 0, {}
_G.C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
local function Advance(to)
    while true do
        local index, due
        for i, t in ipairs(timers) do
            if t.at <= to and (not due or t.at < due) then index, due = i, t.at end
        end
        if not index then break end
        now = due
        table.remove(timers, index).fn()
    end
    now = to
end
local oldQuestLog = _G.C_QuestLog
_G.C_QuestLog = { GetLogIndexForQuestID = function() end }
ns.RouteTravel.Plan = function(destinations)
    local route = {}
    for _, stop in ipairs(destinations) do route[#route + 1] = { stop = stop, steps = {} } end
    return { start = { kind = "start", name = "Start" }, route = route, count = #destinations, routed = #destinations, total = 0, unknown = 0, unreachable = 0 }
end
local npc = { name = "NPC", mapID = 1, x = 0.5, y = 0.5 }
local quest = { id = 100, name = "Quest", giver = npc, canStart = true }
R.index = {}
R.BuildModel = function() return { byId = { [576] = { groups = { zones = { { quests = { quest } } } } } } } end
R.OpenFaction(576)
R.RouteQuest(quest)
eq(ns.RouteState.Meta().faction, 576, "real pickup planner records faction")
R.SelectionClosed()
Advance(100)
RP.RefreshRoute()
Advance(500)
eq(R.view.faction, 576, "refresh keeps closed faction while pickup route remains active")
RP.Abort()
Advance(799)
eq(R.view.faction, 576, "route end starts a full five minutes")
Advance(800)
eq(R.view.faction, nil, "selection expires at the five-minute boundary")
R.SelectionOpened()
R.OpenFaction(576)
R.RouteQuest({ id = 101, name = "Finish", inProgress = true, finisher = npc })
eq(ns.RouteState.Meta().faction, 576, "real finisher planner records faction")
R.SelectionClosed()
Advance(1200)
eq(R.view.faction, 576, "finisher protects closed selection")
RP.Abort()
Advance(1499)
eq(R.view.faction, 576, "finisher end starts fresh timeout")
Advance(1500)
eq(R.view.faction, nil, "finisher expiry reaches boundary")
R.SelectionOpened()
R.OpenFaction(576)
R.RouteQuest(quest)
R.SelectionClosed()
local oldMap, oldSP = _G.C_Map, ns.ShortestPath
local completeOrder
_G.C_Map = { GetBestMapForUnit = function() return 1 end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end }
ns.ShortestPath = { Available = function() return true end,
    Order = function(_, _, callback) completeOrder = callback; return function() end end }
settings.TurnInRoute.useShortestPath = true
RP.RefreshRoute()
ok(completeOrder ~= nil, "pickup refresh is pending")
settings.TurnInRoute.useShortestPath = false
RP.RegisterSource("unrelated", { collect = function() return { a } end })
RP.PlanSources({ "unrelated" }, settings.TurnInRoute, function() end)
eq(ns.RouteState.Meta().faction, nil, "unrelated replacement drops faction")
completeOrder({ route = {} })
eq(ns.RouteState.Meta().faction, nil, "stale refresh callback cannot restore faction")
Advance(1799)
eq(R.view.faction, 576, "unrelated replacement starts fresh timeout")
Advance(1800)
eq(R.view.faction, nil, "unrelated route does not extend timeout")
_G.C_Map, ns.ShortestPath = oldMap, oldSP
_G.C_QuestLog = oldQuestLog
for k, v in pairs(saved) do _G[k] = v end
_G.C_AddOns = oldAddons
