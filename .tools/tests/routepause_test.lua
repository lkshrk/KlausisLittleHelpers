assert(setfenv(assert(loadfile(".tools/tests/routeevents_fixture.lua")), getfenv(1)))()
local RP = ns.RoutePlanner
TargetChanged(nil)
local savedWorld = hbd.GetWorldCoordinatesFromZone
hbd.GetWorldCoordinatesFromZone = function(_, x, y, mapID) if mapID ~= 236 then return x * 1000, y * 1000, 0 end end
local playerMap, realMap, fakeMap = 237, C_Map, {}
for k, v in pairs(C_Map) do fakeMap[k] = v end
fakeMap.GetBestMapForUnit = function() return playerMap end
fakeMap.GetMapGroupID = function(mapID) return ({ [236] = 5, [237] = 5, [999] = 7 })[mapID] end
Stub({ C_Map = fakeMap })
Stub({ IsInInstance = function() return false, "none" end })
RP.Start({ start = Point("start", "Start", 0, 0), route = { Leg("Erroring", 5, { 95 }) } }, { waypoints = "add" })
wipe(printed)
clearError = true
Stub({ IsInInstance = function() return true, "party" end })
local enterOk, enterErr = pcall(Fire, "PLAYER_ENTERING_WORLD")
clearError = false
ok(not enterOk and tostring(enterErr):find("clear failed", 1, true), "the arrow error surfaces when entering an instance")
ok(Said("Route paused until you leave the instance."), "the pause notice still prints")
ok(PauseShown(), "the route is paused")
ok(view.banner == "Paused until you leave the instance", "the pause note still shows")
RP.Abort()
Stub({ IsInInstance = function() return true, "party" end })
local already = Leg("Lorekeeper Lydros", 5, { 77 })
already.steps = {}
already.stop.mapID = 236
already.stop.entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance" }
RP.Start({ start = Point("start", "Start", 0, 0), route = { already } }, { waypoints = "add" })
local insideLeg = entries[1].leg
eq(insideLeg.steps[1].passed, true, "a route started inside the instance passes the entrance at once")
eq(#insideLeg.transit, 0, "and adds no entrance waypoint")
RP.Abort()
playerMap = 999
local elsewhere = Leg("Lorekeeper Lydros", 5, { 77 })
elsewhere.steps = {}
elsewhere.stop.mapID = 236
elsewhere.stop.entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance" }
RP.Start({ start = Point("start", "Start", 0, 0), route = { elsewhere } }, { waypoints = "add" })
ok(not entries[1].leg.steps[1].passed, "another instance leaves the entrance unpassed")
Fire("PLAYER_ENTERING_WORLD")
ok(not entries[1].leg.steps[1].passed, "and entering it again still does")
RP.Abort()
playerMap = 237
Stub({ IsInInstance = function() return false, "none" end })
local knownInfo = fakeMap.GetMapInfo
fakeMap.GetMapInfo = function(id) if id ~= 234 then return knownInfo(id) end end
playerMap = nil
instanceID = 429
Stub({ IsInInstance = function() return true, "party" end,
    GetInstanceInfo = function() return "Dire Maul", "party", 1, "", 5, 0, false, instanceID end })
local dmLeg = DireMaul(429)
eq(dmLeg.steps[1].passed, true, "Dire Maul passes its entrance with no player map")
eq(dmLeg.uid, nil, "no waypoint for a stop on a map the client lacks")
eq(#dmLeg.transit, 0, "and the passed entrance keeps no waypoint")
instanceID = 999
local dmCount
dmLeg, dmCount = DireMaul(429)
ok(not dmLeg.steps[1].passed, "another instance does not pass the Dire Maul entrance")
eq(dmCount, 1, "only the entrance waypoint is added")
eq(dmLeg.uid, nil)
local function NoMapDireMaul(id, mapID)
    RP.Abort()
    local dm = Leg("Lorekeeper Lydros", 5, { 77 })
    dm.steps = {}
    dm.stop.mapID = nil
    dm.stop.entrance = { mapID = mapID, x = 0.59, y = 0.45, name = "Dire Maul entrance", instanceID = id }
    RP.Start({ start = Point("start", "Start", 0, 0), route = { dm } }, { waypoints = "add" })
    return entries[1].leg
end
local noMapLeg = NoMapDireMaul(nil, 1444)
ok(noMapLeg.steps[1] and noMapLeg.steps[1].kind == "entrance", "a stop with no map still gets its entrance step")
ok(not noMapLeg.steps[1].passed, "an entrance without an instance id does not pass when the stop has no map")
RP.Abort()
instanceID = 429
Stub({ IsInInstance = function() return false, "none" end })
local function DireMaulThenNext(withNext)
    RP.Abort()
    local dm = Leg("Lorekeeper Lydros", 5, { 77 })
    dm.steps = {}
    dm.stop.mapID = 234
    dm.stop.entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance", instanceID = 429 }
    local route = { dm }
    if withNext then local nxt = Leg("Next", 6, { 78 }); nxt.steps = {}; route[2] = nxt end
    RP.Start({ start = Point("start", "Start", 0, 0), route = route }, { waypoints = "add" })
    Stub({ IsInInstance = function() return true, "party" end })
    Fire("PLAYER_ENTERING_WORLD")
    Stub({ IsInInstance = function() return false, "none" end })
    Fire("PLAYER_ENTERING_WORLD")
    return entries
end
local listed = DireMaulThenNext(true)
local dmTransit = listed[1].leg.transit[1]
eq(dmTransit and dmTransit.uid.title, "1. Enter via Dire Maul entrance", "leaving before the pickup adds the entrance waypoint again")
eq(arrows[#arrows], dmTransit and dmTransit.uid, "and the TomTom arrow points at it, not at the next stop")
eq(charStore.turnInRoute.route.legs[1].steps[1].passed, false, "the saved route keeps it re-armed")
RP.Abort()
listed = DireMaulThenNext(false)
eq(arrows[#arrows], listed[1].leg.transit[1] and listed[1].leg.transit[1].uid, "without a next stop the arrow points at the entrance again")
RP.Abort()
local reach, beyond = Leg("Reachable", 6, { 85 }), Leg("Beyond", 7, { 86 })
reach.steps = {}
beyond.stop.mapID = 234
beyond.stop.entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance", instanceID = 429 }
beyond.steps = { { kind = "entrance", passed = true, to = beyond.stop,
    from = { kind = "entrance", name = "Dire Maul entrance", mapID = 1444, x = 0.59, y = 0.45, instanceID = 429 } } }
RP.Start({ start = Point("start", "Start", 0, 0), route = { reach, beyond } }, { waypoints = "add" })
eq(arrows[#arrows], entries[1].leg.uid, "arrow on the reachable stop")
local clearsOutside = arrowClears
Fire("QUEST_TURNED_IN", 85)
eq(#entries, 1, "the unreachable stop is left")
eq(arrowClears, clearsOutside + 1, "turning in the last reachable stop clears the arrow outside an instance")
ok(not PauseShown(), "the left stop shows no pause")
RP.Abort()
RP.Start({ start = Point("start", "Start", 0, 0), route = { Leg("Unmarked", 6, { 87 }) } }, { waypoints = false })
local clearsUnmarked = arrowClears
Fire("QUEST_TURNED_IN", 87)
eq(arrowClears, clearsUnmarked, "an arrow KLH never set is not cleared")
RP.Abort()
local pa, pb = Leg("Quest giver A", 5, { 91 }), Leg("Quest giver B", 6, { 92 })
pa.steps, pb.steps = {}, {}
pa.stop.hint = "Take the portal in the cellar"
RP.Start({ start = Point("start", "Start", 0, 0), route = { pa, pb } }, { waypoints = "add" })
local first = entries[1].leg
eq(arrows[#arrows], first.uid, "arrow starts on the first stop")
local arrowTotal, clears = #arrows, arrowClears
wipe(printed)
wipe(arrowLog)
Stub({ IsInInstance = function() return true, "party" end })
Fire("PLAYER_ENTERING_WORLD")
eq(arrowClears, clears + 1, "entering an instance clears the arrow")
eq(table.concat(arrowLog, ","), "suppress KlausisLittleHelpers arrow.setclosest,clear,release KlausisLittleHelpers arrow.setclosest",
    "the clear runs with TomTom's closest waypoint suppressed")
eq(#arrows, arrowTotal, "and sets no new one")
ok(Said("Route paused until you leave the instance."), "pause notice")
ok(entries[1].hint == "Take the portal in the cellar", "the stop's hint is the current step line")
ok(PauseShown(), "route is paused")
wipe(printed)
Fire("ZONE_CHANGED_NEW_AREA")
ok(not Said("paused"), "a second zone event inside does not repeat the notice")
Stub({ IsInInstance = function() return false, "none" end })
Fire("PLAYER_ENTERING_WORLD")
ok(Said("Route resumed."), "resume notice")
eq(arrows[#arrows], first.uid, "leaving puts the arrow back on the current stop")
ok(entries[1].hint == "Take the portal in the cellar", "the hint stays after resuming")
clearError = true
wipe(arrowLog)
local clearOk, clearErr = pcall(ns.RouteWaypoints.SetPaused, true)
clearError = false
ok(not clearOk and tostring(clearErr):find("clear failed", 1, true), "an arrow clear error surfaces")
eq(table.concat(arrowLog, ","), "suppress KlausisLittleHelpers arrow.setclosest,release KlausisLittleHelpers arrow.setclosest",
    "the feature is released even when the clear errors")
ns.RouteWaypoints.SetPaused(false)
local hintSave = CopyTable(charStore.turnInRoute.route)
RP.Abort()
charStore.turnInRoute.route = hintSave
RP.Restore()
eq(entries[1] and entries[1].leg.stop.hint, "Take the portal in the cellar", "a saved hint survives restore")
pa.stop.hint = nil
RP.Abort()
Stub({ IsInInstance = function() return true, "party" end })
wipe(printed)
Fire("PLAYER_ENTERING_WORLD")
ok(not Said("paused"), "no pause without a route")
RP.Start({ start = Point("start", "Start", 0, 0), route = { Leg("Plain", 5, { 93 }) } }, { waypoints = "add" })
ok(view.banner == "Paused until you leave the instance" and entries[1].hint == nil, "no hint shows the generic line")
Stub({ IsInInstance = function() return false, "none" end })
Fire("PLAYER_ENTERING_WORLD")
RP.Abort()
ok(#deferred > 0, "pause and resume go through ns.UI.Defer")
RP.Start({ start = Point("start", "Start", 0, 0), route = { Leg("Combat", 5, { 94 }) } }, { waypoints = "add" })
local combatClears = arrowClears
wipe(printed)
inCombat = true
Stub({ IsInInstance = function() return true, "party" end })
Fire("PLAYER_ENTERING_WORLD")
Fire("ZONE_CHANGED_NEW_AREA")
eq(arrowClears, combatClears, "in combat the arrow is not cleared yet")
ok(not Said("paused"), "no notice in combat")
ok(not PauseShown(), "not paused in combat")
inCombat = false
local queued = 0
for _ in pairs(combatQueue) do queued = queued + 1 end
eq(queued, 1, "both zone events share one deferred entry")
for key, fn in pairs(combatQueue) do combatQueue[key] = nil; fn() end
eq(arrowClears, combatClears + 1, "after combat the arrow is cleared once")
local notices = 0
for _, line in ipairs(printed) do if line == "Route paused until you leave the instance." then notices = notices + 1 end end
eq(notices, 1, "one pause notice after combat")
ok(PauseShown(), "paused after combat")
Stub({ IsInInstance = function() return false, "none" end })
Fire("PLAYER_ENTERING_WORLD")
RP.Abort()
local noMap = { mapID = 1444, x = 0.1, y = 0.1, name = "Cave" }
RP.Abort()
local cave = Leg("Cave giver", 5, { 79 })
cave.steps = {}
cave.stop.mapID = 234
cave.stop.entrance = noMap
Stub({ IsInInstance = function() return true, "party" end })
RP.Start({ start = Point("start", "Start", 0, 0), route = { cave } }, { waypoints = "add" })
ok(not entries[1].leg.steps[1].passed, "without an instance id an entrance on an unknown map never passes")
Stub({ IsInInstance = function() return false, "none" end })
RP.Abort()
Stub({ IsInInstance = function() return false, "none" end })
fakeMap.GetMapInfo = knownInfo
Stub({ C_Map = realMap })
hbd.GetWorldCoordinatesFromZone = savedWorld
RP.Abort()
Cleanup()
