assert(setfenv(assert(loadfile(".tools/tests/routeevents_fixture.lua")), getfenv(1)))()
local RP = ns.RoutePlanner
ok(scripts.OnEvent ~= nil, "event handler captured")
ok(hooks.TakeTaxiNode ~= nil, "taxi hook captured")
ok(callbacks.WaypointRemoved and callbacks.WaypointsReloaded, "TomTom callbacks registered")
do
    local routeUID = TomTom:AddWaypoint(1, 0.25, 0.25, { title = "Route" })
    local arrowsBefore = #arrows
    ns.RouteWaypoints.FollowArrow({ uid = routeUID, transit = {} })
    eq(#arrows, arrowsBefore, "preexisting external arrow prevents setting a valid route target")
    eq(currentArrow.title, "existing external", "initialization preserves a preexisting external arrow")
    TomTom:RemoveWaypoint(routeUID)
end
TargetChanged(nil)

eq(RP.Start(TwoLegs(), { waypoints = "add" }), 4, "two transits and two stops")
local one, two = entries[1].leg, entries[2].leg
ok(one.transit[1].uid ~= two.transit[1].uid, "same flight in two legs keeps two waypoints")
ok(one.transit[1].uid.title:find("^1%. Fly to B"), one.transit[1].uid.title)
ok(two.transit[1].uid.title:find("^2%. Fly to B"), two.transit[1].uid.title)
eq(arrows[#arrows], one.transit[1].uid, "arrow on the first transit")
local external = TomTom:AddWaypoint(1, 0.3, 0.3, { title = "External" })
reentrantTarget = external
ns.RouteWaypoints.PointAt(two)
eq(currentArrow, external, "nested listener replaces the target")
eq(ns.RouteWaypoints.ArrowLeg(), nil, "stale outer notification does not claim target")
local nestedClears = arrowClears
ns.RouteWaypoints.SetPaused(true)
eq(currentArrow, external, "pause preserves nested replacement")
eq(arrowClears, nestedClears)
ns.RouteWaypoints.SetPaused(false)
ns.RouteWaypoints.FollowArrow(one)
TomTom:SetCrazyArrow(external)
eq(ns.RouteWaypoints.ArrowLeg(), nil, "external selection is not a route leg")
Fire("QUEST_TURNED_IN", 2)
eq(currentArrow, external, "ordinary quest refresh preserves external selection")
eq(ns.RouteWaypoints.ArrowLeg(), nil, "external selection remains unhighlighted after refresh")
Fire("QUEST_TURNED_IN", 1)
eq(currentArrow, external, "advancing the followed leg preserves external guidance")
ns.RouteWaypoints.SetPaused(true)
ns.RouteWaypoints.SetPaused(false)
ns.RouteWaypoints.FollowArrow(two)
eq(currentArrow, external, "resuming preserves external guidance")
ns.RouteWaypoints.PointAt(two)
eq(ns.RouteWaypoints.ArrowLeg(), two, "explicit route selection resumes guidance")
RP.Start(TwoLegs(), { waypoints = "add" })
one, two = entries[1].leg, entries[2].leg
TomTom:SetCrazyArrow(external)
refuseArrow = true
ns.RouteWaypoints.PointAt(two)
eq(ns.RouteWaypoints.ArrowLeg(), nil, "a refused selection does not claim guidance")
local externalClears = arrowClears
ns.RouteWaypoints.SetPaused(true)
eq(currentArrow, external, "pause preserves external target")
eq(arrowClears, externalClears)
ns.RouteWaypoints.SetPaused(false)
ns.RouteWaypoints.FollowArrow(one)
eq(currentArrow, external, "refused follow preserves external target")
refuseArrow = false
ns.RouteWaypoints.PointAt(one)
eq(ns.RouteWaypoints.ArrowLeg(), one, "explicit selection retries after refusal")
TomTom:SetCrazyArrow(external)
externalClears = arrowClears
RP.Start(TwoLegs(), { waypoints = "add" })
eq(currentArrow, external, "replacement preserves external target")
eq(arrowClears, externalClears)
RP.Start(TwoLegs(), { waypoints = "add" })
TomTom:SetCrazyArrow(external)
externalClears = arrowClears
RP.Abort()
eq(currentArrow, external, "abort preserves external target")
eq(arrowClears, externalClears)
RP.Start(TwoLegs(), { waypoints = "add" })
one, two = entries[1].leg, entries[2].leg
do
local W = ns.RouteWaypoints
local oldTomTom = _G.TomTom
eq(W.Guided(), true, "TomTom guides the route")
eq(W.Marks(), true, "and marks every point")
local previousVersion = _G.C_AddOns.GetAddOnMetadata
_G.C_AddOns.GetAddOnMetadata = function() return "v4.3.0" end
eq(W.Guided(), false, "an old TomTom does not guide the route")
_G.C_AddOns.GetAddOnMetadata = previousVersion
local legacySets = 0
_G.TomTom = {
    AddWaypoint = function() end,
    IsValidWaypoint = function() return true end,
    SetCrazyArrow = function() legacySets = legacySets + 1 end,
}
eq(W.Guided(), false, "missing callback disables route integration even on a new version")
W.PointAt(two)
eq(legacySets, 0, "unsupported TomTom does not receive route guidance")
eq(W.ArrowLeg(), nil, "unsupported guidance is not claimed")
_G.TomTom = oldTomTom
W.Init(RP)
W.PointAt(one)
W.FollowArrow(one)
W.PointAt(two)
eq(W.ArrowLeg(), two, "clicked leg is highlighted")
W.PointAt({ transit = {} })
eq(W.ArrowLeg(), two, "failed click preserves the live clicked leg")
W.FollowArrow(one)
eq(W.ArrowLeg(), two, "refresh after failed click preserves guidance")
local shallowCopy = CopyTable
_G.CopyTable = function(t)
    local function deep(v)
        if type(v) ~= "table" then return v end
        local copy = {}
        for k, item in pairs(v) do copy[deep(k)] = deep(item) end
        return copy
    end
    return deep(t)
end
TomTom:RemoveWaypoint(two.transit[1].uid)
eq(W.ArrowLeg(), nil, "an invalid arrow is not highlighted before refresh")
RunTimers()
eq(W.ArrowLeg(), one, "refresh falls back from a removed clicked transit")
eq(two.transit[1].uid, nil, "removed transit UID identity survives the queue")
eq(two.steps[1].passed, true, "removed transit is marked passed")
_G.CopyTable = shallowCopy
end
local W = ns.RouteWaypoints
W.PointAt(two)
TomTom:RemoveWaypoint(two.uid)
RunTimers()
eq(W.ArrowLeg(), one, "removing the clicked stop also restores the followed arrow")
W.RebuildLeg(two)
W.PointAt(two)
Fire("QUEST_TURNED_IN", 2)
eq(W.ArrowLeg(), two, "partial turn-in keeps clicked stop")
Fire("QUEST_TURNED_IN", 3)
eq(W.ArrowLeg(), one, "turning in the clicked stop returns to the followed leg")
W.SetPaused(true)
eq(W.ArrowLeg(), nil, "paused route has no highlighted arrow")
W.SetPaused(false)
W.FollowArrow(one)
RP.Abort()
RP.Start(TwoLegs(), { waypoints = "add" })
eq(shown, true, "starting opens the route window")
eq(view.state, "active"); eq(view.count, "2 stops left")
winOpts.onArrow(entries[2].leg)
eq(entries[2].current, true, "clicking a route block marks the arrow target")
do
local setsBeforeClear = #arrows
TomTom:ClearCrazyArrowPoint(false)
eq(entries[2].current, false, "external clear removes displayed selection")
eq(currentArrow, nil, "clear without closest leaves the arrow empty")
eq(#arrows, setsBeforeClear, "clear does not reclaim the arrow")
winOpts.onArrow(entries[2].leg)
local closest = {}
closestAfterClear = closest
setsBeforeClear = #arrows
TomTom:ClearCrazyArrowPoint(false)
closestAfterClear = nil
eq(entries[2].current, false, "closest waypoint does not select a route leg")
eq(currentArrow, closest, "closest waypoint remains externally owned")
eq(#arrows, setsBeforeClear, "closest waypoint is not replaced by the route")
end
winOpts.onArrow(entries[2].leg)
shown = false
Fire("QUEST_TURNED_IN", 1)
eq(shown, false, "turn-in does not reopen a hidden window")
eq(RP.Active(), true, "hiding is not stopping")
Fire("QUEST_TURNED_IN", 2)
Fire("QUEST_TURNED_IN", 3)
eq(view.state, "finished"); eq(view.message.title, "Route complete.")
eq(view.stopTip, nil); eq(charStore.turnInRoute.route, nil)
eq(shown, false, "finishing does not reopen the window")
RP.Start(TwoLegs(), { waypoints = "add" })
eq(shown, true, "a new route reopens the window")
winOpts.onStop()
eq(shown, false, "stop hides the window")
local sourceRefresh = 0
RP.RegisterSource("legacy", { kind = "pickup", refresh = function() sourceRefresh = sourceRefresh + 1 end, collect = function() return {} end })
ns.RouteState.SetMeta({ "legacy" })
winOpts.onRefresh()
eq(sourceRefresh, 0, "Refresh plans turn-ins, never a source's own refresh")
ns.RouteState.SetMeta(nil)
local alignment = TwoLegs()
local aligned = alignment.route[1].stop
aligned.questIds, aligned.quests, aligned.levels = { 1, 2, 4 }, { "A", "B", "C" }, { 12, false, 33 }
RP.Start(alignment, { waypoints = "add" })
one, two = entries[1].leg, entries[2].leg
local arrowCount = #arrows

Fire("QUEST_TURNED_IN", 2)
eq(#entries, 2, "partial turn-in keeps both legs")
eq(#arrows, arrowCount, "a refresh with the same first leg leaves a hand-pointed arrow alone")
eq(aligned.questIds[2], 4); eq(aligned.quests[2], "C"); eq(aligned.levels[2], 33)
eq(#aligned.levels, 2)
Fire("QUEST_TURNED_IN", 4)

TomTom:RemoveWaypoint(one.uid)
RunTimers()
eq(RP.Active(), true, "removing a stop waypoint by hand keeps the route")
eq(#entries, 2, "and keeps the leg"); eq(one.uid, nil, "leg forgets the removed uid")
TomTom:RemoveWaypoint(one.transit[1].uid)
RunTimers()
eq(one.transit[1].uid, nil)
eq(charStore.turnInRoute.route.legs[1].steps[1].passed, true, "hand-removed transit counts as passed")

Fire("QUEST_TURNED_IN", 1)
eq(#entries, 1, "turning in the first stop drops its leg")
eq(arrows[#arrows], two.transit[1].uid, "first leg changed: arrow moves on")

wipe(printed)
local clearsOnAbort = arrowClears
RP.Abort()
eq(arrowClears, clearsOnAbort + 1, "abort clears the owned arrow")
eq(W.ArrowLeg(), nil)
eq(RP.Active(), false)
eq(#printed, 1, "own removals do not re-enter the route"); eq(printed[1], "Route stopped.")

RP.Start(TwoLegs(), { waypoints = "add" })
local clearsOnReplace = arrowClears
RP.Start(TwoLegs(), { waypoints = false })
eq(arrowClears, clearsOnReplace + 1, "replacement without waypoints clears the owned arrow")
eq(W.ArrowLeg(), nil, "an unmarked route does not highlight a leg")
RP.Start(TwoLegs(), { waypoints = "add" })
one = entries[1].leg
local oldTransit = one.transit[1].uid
local burst = {}
for uid in pairs(valid) do burst[#burst + 1] = uid end
for _, uid in ipairs(burst) do
    valid[uid] = nil
    registry[1][uid.key] = nil
    for _, fn in ipairs(callbacks.WaypointRemoved) do fn("WaypointRemoved", uid) end
end
for _, fn in ipairs(callbacks.WaypointsReloaded) do fn("WaypointsReloaded") end
RunTimers()
eq(one.steps[1].passed, nil, "a reload burst does not mark transits passed")
eq(RP.Active(), true)
ok(one.transit[1] and one.transit[1].uid ~= oldTransit and valid[one.transit[1].uid], "reload re-adds the transit waypoint")
ok(one.uid and valid[one.uid], "reload re-adds the stop waypoint")
TomTom:RemoveWaypoint(one.transit[1].uid)
RunTimers()
eq(one.steps[1].passed, true, "a lone removal after a reload still counts as passed")
RP.Abort()

RP.Start(TwoLegs(), { waypoints = "add" })
throwNext = true
RP.Abort()
eq(throwNext, false, "RemoveWaypoint was attempted and threw")
RP.Start(TwoLegs(), { waypoints = "add" })
one = entries[1].leg
TomTom:RemoveWaypoint(one.transit[1].uid)
RunTimers()
eq(one.steps[1].passed, true, "ownRemoval resets after a throwing RemoveWaypoint")
RP.Abort()

TomTom.waypoints = "broken"
RP.Start(TwoLegs(), { waypoints = "replace" })
eq(RP.Active(), true, "replace survives a non-table TomTom.waypoints")
TomTom.waypoints = { [1] = "broken" }
RP.Start(TwoLegs(), { waypoints = "replace" })
eq(RP.Active(), true, "replace survives non-table entries")
TomTom.waypoints = registry
RP.Abort()

RP.Start({ start = Point("start", "Start", 0, 0), route = { Leg("Nia", 9.5, { 7 }) } }, { waypoints = false })
eq(RP.Active(), true)
wipe(printed)
Fire("QUEST_TURNED_IN", 7)
eq(RP.Active(), false, "last turn-in ends the route")
eq(charStore.turnInRoute.route, nil, "and clears the saved route")
eq(printed[1], "Route complete.")

local acceptPlan = { start = Point("start", "Start", 0, 0), route = { Leg("Giver", 9.5, { 8 }), Leg("Nia", 9.7, { 9 }) } }
acceptPlan.route[1].stop.pickup = true
RP.Start(acceptPlan, { waypoints = false })
eq(watchedEvents.QUEST_ACCEPTED, true, "accepting a quest only queues a sweep"); eq(watchedEvents.QUEST_TURNED_IN, true)
eq(#entries, 2)
RP.Abort()

local acceptedLog = C_QuestLog
Stub({ C_QuestLog = {
    IsQuestFlaggedCompleted = function() return false end,
    GetLogIndexForQuestID = function(id) return (id == 8 or id == 9) and 1 or nil end,
} })
local acceptedPlan = { start = Point("start", "Start", 0, 0), route = { Leg("Giver", 9.5, { 8 }), Leg("Nia", 9.7, { 9 }) } }
acceptedPlan.route[1].stop.pickup = true
RP.Start(acceptedPlan, { waypoints = false })
eq(#entries, 2, "a stop whose quest is in the log stays in the route")
eq(charStore.turnInRoute.route.legs[1].stop.pickup, nil, "the saved route keeps no pickup flag")
local legacy = charStore.turnInRoute.route
legacy.kind = "pickup"
RP.Abort()
charStore.turnInRoute.route = legacy
RP.Restore()
eq(#entries, 0, "a saved pickup route from an older version is not restored")
eq(charStore.turnInRoute.route, nil, "and is dropped")
RP.Abort()
legacy.kind = nil
legacy.legs[1].stop.pickup = true
charStore.turnInRoute.route = legacy
RP.Restore()
eq(#entries, 0, "a legacy untyped pickup route is not restored")
eq(charStore.turnInRoute.route, nil, "the untyped pickup route is dropped")
legacy.legs[1].stop.pickup = nil
local oldTurnIn = { start = legacy.start, legs = legacy.legs, kind = "turnin", faction = 576 }
charStore.turnInRoute.route = oldTurnIn
RP.Restore()
eq(#entries, 2, "a turn-in route saved by an older version still restores")
_G.C_QuestLog = acceptedLog
RP.Abort()

RP.RegisterSource("givers", { title = "Givers", noun = { "quest giver", "quest givers" }, empty = "No quest giver to route to.",
    collect = function() return {} end })
local nounMessage
RP.PlanSources({ "givers" }, {}, function(message) nounMessage = message end)
eq(nounMessage, "No quest giver to route to.", "a source sets its own empty text")
RP.RegisterSource("givers", { title = "Givers", noun = { "quest giver", "quest givers" }, empty = "No quest giver to route to.",
    collect = function() return { { name = "Nowhere", quests = { "Q" }, questIds = { 11 } } } end })
RP.PlanSources({ "givers" }, {}, function(message) nounMessage = message end)
eq(nounMessage, "No known location for the 1 quest giver.", "a source sets its own noun")
RP.RegisterSource("givers", { title = "Givers", noun = { "quest giver", "quest givers" },
    collect = function() return { { name = "Here", mapID = 1, x = 0.5, y = 0, quests = { "Q" }, questIds = { 11 }, pickup = true } } end })
RP.PlanSources({ "givers" }, {}, function(message) nounMessage = message end)
ok(nounMessage:find("^Route to 1 quest giver, ") ~= nil, nounMessage)
RP.Abort()
RP.RegisterSource("givers", { title = "Givers", noun = { "quest giver", "quest givers" },
    collect = function() return { { name = "Near", mapID = 1, x = 0.01, y = 0, quests = { "Q" }, questIds = { 11 }, pickup = true } } end })
RP.PlanSources({ "givers" }, {}, function(message) nounMessage = message end)
eq(nounMessage, "Route to 1 quest giver, under a minute.", "a short route says so")
ok(entries[1] and entries[1].stop.pickup == nil and entries[1].quests[1].title == "Q", "a stop flagged pickup routes as a plain stop")
RP.Abort()
RP.RegisterSource("plain", { title = "Plain", collect = function() return { { name = "Nowhere", quests = { "Q", "R" }, questIds = { 11, 12 } } } end })
RP.PlanSources({ "plain" }, {}, function(message) nounMessage = message end)
eq(nounMessage, "No known location for any of the 2 turn-ins.", "default wording")

Cleanup()
