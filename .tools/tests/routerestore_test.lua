_G.LibStub = _G.LibStub or function() return { New = function() return { char = {}, global = {}, profile = { features = {} } } end } end
assert(setfenv(assert(loadfile(".tools/tests/routewiring_fixture.lua")), getfenv(1)))()
local RP = ns.RoutePlanner
eq(turnInRefresh, 1, "turn-in refresh calls the turn-in handler")
eq(#timers, 1, "init schedules the restore")
_G.TomTom = TomTom
charStore = { turnInRoute = { route = OldRoute() } }
RP.RegisterSource("restore-failed", { collect = function() error("unavailable") end })
RP.PlanSources({ "restore-failed" }, {})
timers[1]()
eq(RP.Active(), true, "failed planning does not prevent delayed restore")
RP.Abort()
charStore = { turnInRoute = { route = OldRoute() } }
RP.RegisterSource("restore-empty", { collect = function() return {} end })
RP.PlanSources({ "restore-empty" }, {})
eq(charStore.turnInRoute.route, nil, "successful empty request clears saved route")
RP.Restore()
eq(RP.Active(), false, "empty request cannot resurrect route on reload")
RP.RegisterSource("restore-new", { collect = function() return {
    { name = "New", mapID = 1, x = 0.5, y = 0.5, quests = { "New" }, questIds = { 9 } },
} end })
charStore = { turnInRoute = { route = OldRoute() } }
RP.PlanSources({ "restore-new" }, {}, function() end)
timers[1]()
eq(entries[1].leg.stop.questIds[1], 9, "a route planned before the delayed restore wins over the saved one")
eq(charStore.turnInRoute.route.legs[1].stop.questIds[1], 9, "and is saved")
RP.Abort()
RP.RegisterSource("restore-new2", { collect = function() return {
    { name = "New", mapID = 1, x = 0.5, y = 0.5, quests = { "Two" }, questIds = { 10 } },
} end })
RP.PlanSources({ "restore-new", "restore-new2" }, {}, function() end)
eq(table.concat(charStore.turnInRoute.route.legs[1].stop.sourceKeys, ","), "restore-new,restore-new2", "source keys survive plan, start and save")
RP.Abort()
charStore = { turnInRoute = { route = OldRoute() } }
RP.Restore()
local firstLeg, secondLeg = entries[1].leg, entries[2].leg
winOpts.onSkip(firstLeg)
winOpts.onSkip(secondLeg)
eq(view.state, "finished", "completed route shows finished state")
RP.PlanSources({ "restore-failed" }, {})
eq(view.state, "finished", "failed collection retains finished state")
RP.PlanSources({ "restore-empty" }, {})
eq(view.state, "finished", "empty collection retains finished state")
RP.Abort()

local legacyFaction = OldRoute()
legacyFaction.faction = 576
Restore(legacyFaction)
eq(ns.RouteState.Meta().faction, nil, "a saved Rep Finder faction is not read")
eq(ns.RouteState.Meta().kind, nil)
ns.RouteState.Save()
eq(charStore.turnInRoute.route.faction, nil, "nor saved again")
eq(entries[1].leg.stop.levels[1], false)
RP.Abort()
local tele = OldRoute()
tele.legs[1].steps[1].kind, tele.legs[1].steps[1].spellID = "teleport", 3561
tele.legs[1].stop.entrance = Point("entrance", "Raid entrance", 0.3, 0.3)
tele.legs[1].stop.entrance.raid = true
ns.RouteState.SetMeta({ "turnin" })
RP.Start({ start = tele.start, route = tele.legs }, { waypoints = false })
eq(charStore.turnInRoute.route.legs[1].steps[1].spellID, 3561)
eq(charStore.turnInRoute.route.kind, nil, "a saved route has no kind")
local savedTeleport = charStore.turnInRoute.route
eq(savedTeleport.legs[1].steps[3].from.raid, true, "saves synthetic raid entrance step")
RP.Abort()
Restore(savedTeleport)
eq(entries[1].leg.steps[1].spellID, 3561)
eq(entries[1].leg.steps[3].from.raid, true, "restores synthetic raid entrance step")
eq(entries[1].leg.stop.entrance.raid, true)
eq(ns.RouteState.Meta().keys[1], "turnin")
RP.Abort()
wipe(log)
local route = OldRoute()
eq(route.waypoints, nil, "old format has no waypoints field")
Restore(route)
eq(RP.Active(), true, "restored route is active")
eq(#entries, 2, "both legs kept")
eq(entries[1].leg.number, 1); eq(entries[2].leg.number, 2)
eq(entries[1].leg.steps[1].kind, "flight"); eq(entries[1].leg.steps[1].hops[2], 20)
eq(Count("add"), 3, "one flight and one stop for leg 1, only the stop for leg 2 (flight passed)")
ok(entries[1].leg.uid ~= nil and entries[2].leg.uid ~= nil, "legs hold their stop waypoint")
eq(#entries[1].leg.transit, 1); eq(#entries[2].leg.transit, 0)
eq(charStore.turnInRoute.route.waypoints, true, "route re-saved with the waypoint flag")
eq(#charStore.turnInRoute.route.legs, 2)
eq(RP.LegCount(), 2, "LegCount counts the legs left")
shown = false
RP.ShowWindow()
eq(shown, true, "ShowWindow shows the Quest Route window while a route is active")
local hubRefreshes = 0
ns.Hub = { Refresh = function() hubRefreshes = hubRefreshes + 1 end }
firstLeg, secondLeg = entries[1].leg, entries[2].leg
winOpts.onSkip(firstLeg)
eq(RP.LegCount(), 1, "a visited leg no longer counts")
ok(hubRefreshes > 0, "and the hub was refreshed")
hubRefreshes = 0
winOpts.onArrow(secondLeg)
ok(hubRefreshes > 0, "a render with the route's legs refreshes the hub")
hubRefreshes = 0
RP.Abort()
ok(hubRefreshes > 0, "clearing the route refreshes the hub")
eq(RP.LegCount(), 0, "and leaves no legs")
ns.Hub = nil
eq(RP.Active(), false)
eq(RP.LegCount(), 0)
shown = nil
RP.ShowWindow()
ok(not shown, "ShowWindow does nothing without a route")
hubRefreshes = 0
ns.Hub = { Refresh = function() hubRefreshes = hubRefreshes + 1 end }
Restore(OldRoute())
ok(hubRefreshes > 0, "a restored route refreshes the hub")
ns.Hub = nil
RP.Abort()

wipe(log)
_G.TomTom = nil
Restore(OldRoute())
eq(RP.Active(), true, "restores without TomTom")
eq(#entries, 2)
eq(#log, 0, "no TomTom call when it is absent")
eq(charStore.turnInRoute.route.waypoints, true, "the route still wants marks for a provider that has them")
RP.Abort()

_G.TomTom = setmetatable({}, { __index = function(_, k) log[#log + 1] = "touch:" .. k end })
Restore(OldRoute())
eq(RP.Active(), true, "restores with a TomTom lacking AddWaypoint")
eq(#entries, 2)
ok(#log >= 1, "TomTom capability is probed")
for _, item in ipairs(log) do eq(item, "touch:AddWaypoint", "no other TomTom method is touched") end
eq(log[1], "touch:AddWaypoint")
RP.Abort()
_G.TomTom = TomTom

completed = { [11] = true, [21] = true, [22] = true }
route = OldRoute()
route.legs[1].stop.quests, route.legs[1].stop.questIds = { "QA", "QB", "QF" }, { 10, 11, 12 }
route.legs[1].stop.levels = { 10, false, 30 }
route.legs[2].stop.quests, route.legs[2].stop.questIds = { "QC", "QD" }, { 21, 22 }
route.legs[3] = {
    number = 3,
    stop = (function()
        local stop = Point("stop", "Cy", 0.8, 0.8)
        stop.quests, stop.questIds = { "QE" }, { 30 }
        return stop
    end)(),
    steps = {},
}
Restore(route)
eq(#entries, 2, "fully turned-in stop is gone")
local first, last = entries[1].leg.stop, entries[2].leg.stop
eq(#first.questIds, 2); eq(first.questIds[2], 12); eq(#first.quests, 2); eq(first.quests[2], "QF")
eq(first.questIds[1], 10); eq(first.quests[1], "QA")
eq(#first.levels, 2); eq(first.levels[1], 10); eq(first.levels[2], 30)
eq(last.name, "Cy"); eq(last.questIds[1], 30, "id not flagged completed is kept")
ok(not has(entries, nil, nil, function(e) return e.leg.stop.name == "Bo" end), "second stop dropped")
eq(#charStore.turnInRoute.route.legs, 2)
RP.Abort()
completed = {}

local foundBooks = { [1] = true }
RP.RegisterSource("books-all", { title = "Books", collect = function() return {} end, refresh = true,
    done = function(id) return foundBooks[id] == true end })
RP.RegisterSource("quests", { title = "Quests", collect = function() return {} end })
completed = { [2] = true }
route = OldRoute()
route.keys = { "books-all" }
Restore(route)
eq(#entries, 1, "a books route drops the stops its source calls done")
eq(entries[1].leg.stop.questIds[1], 2, "and keeps the rest, whatever the quest log says")
eq(table.concat(ns.RouteState.Meta().keys, ","), "books-all", "a restored books route stays a books route")
eq(table.concat(charStore.turnInRoute.route.keys, ","), "books-all")
do
    RP.Abort()
    _G.CopyTable = _G.CopyTable or function(t) local copy = {} for k, v in pairs(t) do copy[k] = v end return copy end
    completed = { [1] = true }
    local oldSave = OldRoute()
    local stop = oldSave.legs[1].stop
    stop.quests, stop.questIds, stop.sourceKeys = { "Q1", "Q5" }, { 1, 5 }, { "a", "b" }
    oldSave.keys = { "a", "b" }
    Restore(oldSave)
    local kept = entries[1].leg.stop
    eq(table.concat(kept.questIds, ","), "5"); eq(table.concat(kept.sourceKeys, ","), "b", "restore filters source keys with the quests")
    RP.Abort()
    oldSave = OldRoute()
    oldSave.legs[1].stop.quests, oldSave.legs[1].stop.questIds = { "Q1", "Q5" }, { 1, 5 }
    Restore(oldSave)
    eq(entries[1].leg.stop.sourceKeys, nil, "an old save gains no source keys")
    RP.Abort()
    completed = { [2] = true }
end
RP.Abort()
route = OldRoute()
route.keys = { "quests" }
Restore(route)
eq(#entries, 1, "a turn-in route still asks the quest log")
eq(entries[1].leg.stop.questIds[1], 1)
eq(table.concat(ns.RouteState.Meta().keys, ","), "quests")
RP.Abort()
route = OldRoute()
route.keys = { "books-unregistered" }
Restore(route)
eq(#entries, 1, "an unregistered source falls back to the quest log")
eq(entries[1].leg.stop.questIds[1], 1)
RP.Abort()
route = OldRoute()
route.keys, route.kind = { "books-all" }, "pickup"
Restore(route)
eq(RP.Active(), false, "an old pickup save is still dropped")
eq(charStore.turnInRoute.route, nil)
completed = { [1] = true, [2] = true }
foundBooks = { [1] = true }
route = OldRoute()
route.keys = { "books-all", "quests" }
Restore(route)
eq(#entries, 1, "an unkeyed quest on a mixed route goes only when every source calls it done")
eq(entries[1].leg.stop.questIds[1], 2, "the quest only the quest log calls done stays")
RP.Abort()
completed = {}

Cleanup()
