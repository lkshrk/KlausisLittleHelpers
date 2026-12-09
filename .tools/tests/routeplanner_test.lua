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
eq(ns.RouteState.Meta().kind, nil, "routes have no kind")
local c = { name = "C", mapID = 1, x = 0.5004, y = 0.4996, quests = { "Q2" }, questIds = { 2 } }
local d = { name = "D", mapID = 2, x = 0.5, y = 0.5, quests = { "Q3" }, questIds = { 3 } }
m = RP.MergeStops({ { a, d }, { c } })
eq(#m, 2); eq(#m[1].questIds, 2, "same spot within 0.1 %"); eq(m[2].mapID, 2)
RP.RegisterSource("bad", { title = "Bad", order = 2, collect = function() error("boom") end })
RP.RegisterSource("good", { title = "Good", order = 1, collect = function() return { a }, 2 end })
local stops, unknown, count, failed = RP.Collect({ "good", "bad" })
eq(#stops, 1); eq(unknown, 2); eq(count, 1); eq(failed[1], "Bad")
eq(RP.Sources()[1].key, "good"); eq(RP.Sources()[2].title, "Bad")
eq(#RP.Collect({ "missing" }), 0)
do
    local keyed = { name = "K", mapID = 7, x = 0.1, y = 0.1, quests = { "K" }, questIds = { 71 }, sourceKeys = { "k" } }
    local bare = { name = "K", mapID = 7, x = 0.1, y = 0.1, quests = { "B" }, questIds = { 72 } }
    local mk = RP.MergeStops({ { keyed }, { bare } })
    eq(mk[1].sourceKeys, nil, "a stop with an unkeyed quest has no source keys at all"); eq(mk[1].seen, nil, "no scratch field leaks")
    eq(table.concat(RP.MergeStops({ { keyed } })[1].sourceKeys, ","), "k")
end
do
    local at = { name = "T", mapID = 5, x = 0.3, y = 0.3, quests = { "A1", "A2" }, questIds = { 1, 2 } }
    local bt = { name = "T", mapID = 5, x = 0.3, y = 0.3, quests = { "B3", "B1" }, questIds = { 3, 1 } }
    RP.RegisterSource("a", { title = "A", collect = function() return { at } end })
    RP.RegisterSource("b", { title = "B", collect = function() return { bt } end })
    local tagged, _, n = RP.Collect({ "a", "b" })
    eq(#tagged, 1); eq(table.concat(tagged[1].questIds, ","), "1,2,3"); eq(n, 3)
    eq(table.concat(tagged[1].sourceKeys, ","), "a,a,b", "collect tags source keys")
    eq(at.sourceKeys, nil, "sources keep their stops")
    _G.CopyTable = function(t) local copy = {} for k, v in pairs(t) do copy[k] = v end return copy end
    ns.RouteState.SetMeta({ "a", "b" })
    ns.RouteState.SetStart({ kind = "start", name = "S" })
    ns.RouteState.legs[1] = { number = 1, stop = tagged[1], steps = {} }
    ns.RouteState.Save()
    eq(table.concat(charStore.turnInRoute.route.legs[1].stop.sourceKeys, ","), "a,a,b", "save keeps source keys")
    ns.RouteState.legs[1] = nil
    ns.RouteState.SetStart(nil)
    ns.RouteState.Save()
end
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
    AddWaypoint = function(_, mapID, _, _, opts)
        nextUid = nextUid + 1
        local uid = { mapID, id = nextUid, from = opts and opts.from }
        valid[uid] = true
        registry[1][uid.id] = uid
        log[#log + 1] = "add"
        return uid
    end,
    RemoveWaypoint = function(_, uid) valid[uid] = nil; registry[1][uid.id] = nil; log[#log + 1] = "remove:" .. uid.id end,
    IsValidWaypoint = function(_, uid) log[#log + 1] = "valid"; return valid[uid] == true end,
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
local windowOptions, renders, turnIns = nil, 0, 0
local titles, lastView = {}, nil
ns.RouteWindow.Create = function(opts) windowOptions = opts; return { Render = function(_, v) renders = renders + 1; lastView = v end, SetTitle = function(_, text) titles[#titles + 1] = text end, Show = function() end, Hide = function() end } end
ns.Print = function() end
ns.RepFinder = { RouteChanged = function() error("the planner calls no Rep Finder hook") end }
RP.Init({ hbd = {}, onRefresh = function() turnIns = turnIns + 1 end })
assert(windowOptions, "RP.Init creates the route window")
eq(windowOptions.canReattach, nil, "the route window never reattaches to the Rep Finder")
eq(RP.AttachRepFinder, nil); eq(RP.PlacementIntent, nil)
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
do
    local hub, refreshes = ns.Hub, 0
    ns.Hub = { Refresh = function() if RP.LegCount() > 0 then refreshes = refreshes + 1 end end }
    eq(RP.LegCount(), 0, "no route before the start")
    refreshes = 0
    eq(RP.Start(OnePlan(), { waypoints = "add" }), 1); eq(RP.Active(), true)
    ok(refreshes > 0, "starting a route refreshes the hub once its legs exist")
    ns.Hub = hub
end
local userUid = { 1, id = 99, from = "KlausisLittleHelpers" }
registry[1][99] = userUid; valid[userUid] = true
local previous = { nextUid }
local ownUid = ns.Waypoints.Provider().mark({ mapID = 1, x = 0.2, y = 0.2 }, "Own", {})
wipe(log)
RP.Start(OnePlan(), { waypoints = "replace" })
eq(Kinds(), "remove,remove,add", "replace removes the route, then every other KLH waypoint, then adds")
local removed = Removed()
ok(Same(removed, { previous[1], ownUid.id }), "replace removes the previous start's uid and KLH's other mark")
eq(registry[1][99], userUid, "a waypoint KLH did not add stays, even with its from name")
registry[1][99], valid[userUid] = nil, nil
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
RP.Abort()
eq(#log, 0, "no TomTom, no calls")
RP.Start(OnePlan(), {})
windowOptions.onSkip(ns.RouteState.legs[1])
eq(table.concat(RP.RestoreKeep({ 5, 6, 7 }, function(id) return id == 6 end), ","), "1,3", "restore drops only turned-in quests")
eq(#RP.RestoreKeep({}, function() return false end), 0)
local doneFn = function() return true end
RP.RegisterSource("worded", { title = "Books", collect = function() return {} end, done = doneFn, refresh = true,
    verb = "Route books", windowTitle = "Book Route", refreshTip = "Refresh books", finishedText = "All found." })
local worded = ns.RouteSources.Get("worded")
eq(worded.title, "Books"); eq(worded.done, doneFn); eq(worded.refresh, true); eq(worded.verb, "Route books")
eq(worded.windowTitle, "Book Route"); eq(worded.refreshTip, "Refresh books"); eq(worded.finishedText, "All found.")
wipe(titles)
RP.Abort()
local function Keyed(keys)
    ns.RouteState.SetMeta(keys)
    RP.Start(OnePlan(), {})
end
Keyed({ 'worded' })
eq(titles[#titles], "Book Route", "a single source's window title")
eq(lastView.words.verb, "Route books"); eq(lastView.refreshTip, "Refresh books")
Keyed({ 'worded', 'questie' })
eq(titles[#titles], "Quest Route", "a multi-source route gets the default title"); eq(lastView.words.verb, "Turn in", "and the default words")
Keyed({ 'questie' })
eq(titles[#titles], "Quest Route", "a source without a title restores the default")
RP.Abort()

local function TwoStops()
    local one = { kind = "stop", name = "A", zone = "Z", mapID = 1, x = 0.2, y = 0.2, quests = { "Q1" }, questIds = { 1 } }
    local two = { kind = "stop", name = "B", zone = "Z", mapID = 1, x = 0.6, y = 0.6, quests = { "Q2", "Q3" }, questIds = { 2, 3 }, levels = { 5, 6 } }
    return { start = { kind = "start", name = "Start" }, route = { { stop = one, steps = {} }, { stop = two, steps = {} } } }
end
RP.Start(TwoStops(), {})
local legs = ns.RouteState.legs
renders = 0
RP.StopDone(1)
eq(renders, 1, "a one-quest leg drops with one refresh")
eq(legs[1].done, true); eq(legs[2].done, nil); eq(RP.Active(), true)
renders = 0
RP.StopDone(2)
eq(renders, 1, "a two-quest stop refreshes once")
eq(legs[2].done, nil, "and keeps its leg")
eq(table.concat(legs[2].stop.questIds, ","), "3"); eq(legs[2].stop.quests[1], "Q3"); eq(legs[2].stop.levels[1], 6)
eq(legs[2].stop.sourceKeys, nil, "a stop without source keys stays without")
renders = 0
RP.StopDone(99)
eq(renders, 0, "an unknown quest changes nothing")
RP.Abort()
do
    local plan = TwoStops()
    plan.route[2].stop.sourceKeys = { "b", "c" }
    RP.Start(plan, {})
    RP.StopDone(2)
    eq(table.concat(ns.RouteState.legs[2].stop.sourceKeys, ","), "c", "removing a quest removes its source key")
    eq(#ns.RouteState.legs[2].stop.questIds, 1)
    ns.RouteState.Save()
    eq(table.concat(charStore.turnInRoute.route.legs[2].stop.sourceKeys, ","), "c", "and the save stays aligned")
end
RP.Abort()
eq(ns.RouteShortestPath, nil, "no Shortest Path hand-off module")
eq(RP.UsingShortestPath, nil); eq(RP.SettingsChanged, nil)
do
    local stale, available = 0, true
    local savedProvider = ns.ShortestPathProvider
    ns.ShortestPathProvider = {
        available = function() return available end,
        CancelStale = function() stale = stale + 1 end,
    }
    RP.RegisterSource("legacy", { title = "Legacy", collect = function() return {} end, done = function() return false end })
    local function Legacy()
        local plan = TwoStops()
        local route = { start = plan.start, legs = {}, waypoints = true, shortestPath = true, keys = { "legacy" } }
        for i, entry in ipairs(plan.route) do route.legs[i] = { number = i, stop = entry.stop, steps = entry.steps } end
        return route
    end
    _G.TomTom = TomTom
    wipe(log)
    charStore.turnInRoute = { route = Legacy() }
    RP.Restore()
    eq(#legs, 2, "legacy shortestPath restore keeps both legs")
    eq(legs[1].stop.name, "A"); eq(legs[2].stop.name, "B")
    eq(Kinds(), "add,add", "legacy shortestPath restore marks each stop under TomTom")
    eq(stale, 1, "restore cancels a stale Shortest Path journey once")
    local resaved = charStore.turnInRoute.route
    eq(resaved.shortestPath, nil, "the next save writes no shortestPath field")
    eq(resaved.waypoints, true)
    ns.RouteState.Save()
    eq(charStore.turnInRoute.route.shortestPath, nil, "nor does a later save")
    RP.Abort()
    local off = Legacy()
    off.waypoints = false
    charStore.turnInRoute = { route = off }
    wipe(log)
    RP.Restore()
    eq(#legs, 2); eq(Kinds(), "", "waypoints = false adds no marks")
    RP.Abort()
    charStore.turnInRoute = {}
    stale = 0
    RP.Restore()
    eq(stale, 1, "a stale journey is cancelled without a saved route too")
    eq(RP.Active(), false)
    available = false
    RP.Restore()
    eq(stale, 1, "an unavailable provider is not asked")
    ns.ShortestPathProvider = nil
    ok(pcall(RP.Restore), "restore runs without the provider")
    ns.ShortestPathProvider = savedProvider
    _G.TomTom = nil
end

local profile = { useHearth = true }
local originalPlan, originalSettings = RP.PlanSources, ns.GetSettings
ns.GetSettings = function(key) eq(key, "TurnInRoute"); return profile end
local planned = {}
RP.PlanSources = function(keys, settings, done, getter) planned[#planned + 1] = { keys = keys, settings = settings, done = done, getter = getter } end
RP.RegisterSource("books-here", { title = "Here", collect = function() return {} end, refresh = true })
RP.RegisterSource("quests", { title = "Quests", collect = function() return {} end })
RP.RegisterSource("writs", { title = "Writs", collect = function() return {} end, refresh = function() end })
eq(ns.RouteSources.Get("writs").refresh, nil, "only refresh = true is kept")
turnIns = 0
ns.RouteState.SetMeta({ "books-here" })
RP.RefreshRoute()
eq(#planned, 1, "a refresh source replans its keys"); eq(turnIns, 0, "without the turn-in refresh")
eq(table.concat(planned[1].keys, ","), "books-here"); eq(planned[1].settings, profile)
eq(planned[1].done, ns.Print); eq(planned[1].getter(), profile)
for _, keys in ipairs({ { "quests", "writs" }, { "books-here", "quests" }, { "writs" }, { "unregistered" }, {} }) do
    ns.RouteState.SetMeta(keys)
    RP.RefreshRoute()
end
ns.RouteState.SetMeta(nil)
RP.RefreshRoute()
eq(#planned, 1, "other routes never replan by source"); eq(turnIns, 6, "they use the turn-in refresh")
RP.PlanSources, ns.GetSettings = originalPlan, originalSettings
ns.RepFinder = nil
for k, v in pairs(saved) do _G[k] = v end
_G.C_AddOns = oldAddons
