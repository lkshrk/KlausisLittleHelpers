local charStore = {}
local savedGetSettings = ns.GetSettings
ns.IS_FOREVER = true
ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
ns.UI = { Defer = function(_, fn) fn() end }
for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
local RP = ns.RoutePlanner

local touched = {}
local function Stub(values)
    for k, v in pairs(values) do
        if touched[k] == nil then touched[k] = { rawget(_G, k) } end
        _G[k] = v
    end
end

local scripts, hooks, timers = {}, {}, {}
local watchedEvents = {}
local frame = setmetatable({ SetScript = function(_, name, fn) scripts[name] = fn end, RegisterEvent = function(_, e) watchedEvents[e] = true end },
    { __index = function() return function() end end })
local function RunTimers()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end

local valid, nextUid, arrows, callbacks = {}, 0, {}, {}
local throwNext = false
local registry = { [1] = {} }
local arrowClears, arrowLog = 0, {}
local clearError, closestAfterClear = false, nil
local currentArrow, refuseArrow, reentrantTarget = nil, false, nil
local function TargetChanged(uid)
    currentArrow = uid
    if reentrantTarget and uid ~= reentrantTarget then
        local replacement = reentrantTarget
        reentrantTarget = nil
        TargetChanged(replacement)
    end
    for _, fn in ipairs(callbacks.ArrowTargetChanged or {}) do fn("ArrowTargetChanged", uid) end
end
local TomTom = {
    AddWaypoint = function(_, mapID, x, y, opts)
        local key = mapID .. ":" .. x .. ":" .. y .. ":" .. tostring(opts.title)
        if registry[1][key] then return registry[1][key] end
        nextUid = nextUid + 1
        local uid = { mapID, x, y, title = opts.title, id = nextUid, key = key }
        valid[uid] = true
        registry[1][key] = uid
        return uid
    end,
    RemoveWaypoint = function(_, uid)
        if not valid[uid] then return end
        if throwNext then throwNext = false; error("boom") end
        valid[uid] = nil
        if currentArrow == uid then TargetChanged(nil) end
        registry[1][uid.key] = nil
        for _, fn in ipairs(callbacks.WaypointRemoved or {}) do fn("WaypointRemoved", uid) end
    end,
    IsValidWaypoint = function(_, uid) return valid[uid] == true end,
    waypoints = registry,
    IsCrazyArrowEmpty = function() return currentArrow == nil end,
    DefaultCallbacks = function() return { distance = {} } end,
    SetCrazyArrow = function(_, uid)
        if refuseArrow then return end
        arrows[#arrows + 1] = uid
        TargetChanged(uid)
    end,
    ClearCrazyArrowPoint = function(_, noClosest)
        if clearError then error("clear failed") end
        arrowClears = arrowClears + 1; arrowLog[#arrowLog + 1] = "clear"
        TargetChanged(nil)
        if not noClosest and closestAfterClear then TargetChanged(closestAfterClear) end
    end,
    SuppressFeature = function(_, owner, feature) arrowLog[#arrowLog + 1] = "suppress " .. owner .. " " .. feature end,
    ReleaseFeature = function(_, owner, feature) arrowLog[#arrowLog + 1] = "release " .. owner .. " " .. feature end,
    RegisterCallback = function(owner, event, fn)
        ok(owner ~= nil, "callback owner")
        callbacks[event] = callbacks[event] or {}
        table.insert(callbacks[event], fn)
    end,
}

local player = { wx = 0, wy = 0 }
local now, onTaxi, mounted, runSpeed = 100, false, false, 7
local faction = { [10] = 2, [20] = 2 }
local printed = {}
ns.UI = ns.UI or {}
local deferred, inCombat, combatQueue = {}, false, {}
ns.UI.Defer = function(key, fn)
    deferred[#deferred + 1] = key
    if inCombat then combatQueue[key] = fn else fn() end
end
Stub({
    TomTom = TomTom, KLH_CharDB = {},
    C_AddOns = { GetAddOnMetadata = function() return "v4.4.1-release" end },
    LibStub = function() return nil end,
    WorldMapFrame = { IsShown = function() return false end },
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    CreateFrame = function() return frame end,
    hooksecurefunc = function(name, fn) hooks[name] = fn end,
    CopyTable = function(t) local copy = {} for k, v in pairs(t) do copy[k] = v end return copy end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    C_QuestLog = { IsQuestFlaggedCompleted = function() return false end, GetLogIndexForQuestID = function() return nil end },
    GetUnitSpeed = function() return 0, runSpeed end,
    IsMounted = function() return mounted end,
    IsInInstance = function() return false, "none" end,
    GetInstanceInfo = function() end,
    UnitOnTaxi = function() return onTaxi end,
    GetTime = function() return now end,
    UnitFactionGroup = function() return "Alliance" end,
    Enum = { UIMapType = { Continent = 2 }, FlightPathFaction = { Horde = 0, Alliance = 1, Neutral = 2 } },
    C_Map = {
        GetBestMapForUnit = function() return 1414 end,
        GetPlayerMapPosition = function() return { GetXY = function() return 0.1, 0.1 end } end,
        GetMapInfo = function(id)
            if id == 1414 then return { mapID = 1414, name = "Kalimdor", mapType = 2 } end
            return { mapID = id, name = "Zone", mapType = 3, parentMapID = 1414 }
        end,
    },
    C_TaxiMap = {
        GetTaxiNodesForMap = function()
            return {
                { nodeID = 10, name = "A", position = { x = 0.01, y = 0 }, faction = faction[10] },
                { nodeID = 20, name = "B", position = { x = 9.99, y = 0 }, faction = faction[20] },
            }
        end,
        GetAllTaxiNodes = function()
            return {
                { slotIndex = 1, nodeID = 10, position = { x = 0.01, y = 0 } },
                { slotIndex = 2, nodeID = 20, position = { x = 9.99, y = 0 } },
            }
        end,
    },
    GetTaxiMapID = function() return 1414 end,
    GetNumRoutes = function() return 1 end,
    TaxiGetNodeSlot = function(_, _, isFrom) return isFrom and 1 or 2 end,
})
local hbd = {
    GetWorldCoordinatesFromZone = function(_, x, y, mapID) if mapID then return x * 1000, y * 1000, 0 end end,
    GetPlayerWorldPosition = function() return player.wx, player.wy, 0 end,
    GetAllMapIDs = function() return {} end,
    GetZoneCoordinatesFromWorld = function() end,
}
local entries, view, shown, winOpts = {}, nil, false, nil
ns.RouteWindow.Create = function(o) winOpts = o; return { Render = function(_, v) view = v; entries = v.blocks end, SetTitle = function() end, Show = function() shown = true end, Hide = function() shown = false end, IsShown = function() return shown end } end
ns.Print = function(msg) printed[#printed + 1] = msg end
ns.Transports = {}
ns.TaxiPaths = { [10] = { [20] = { 9980, 0, {} } } }
currentArrow = { title = "existing external" }
RP.Init({ hbd = hbd, onRefresh = function() end })
ok(scripts.OnEvent ~= nil, "event handler captured")
ok(hooks.TakeTaxiNode ~= nil, "taxi hook captured")
ok(callbacks.WaypointRemoved and callbacks.WaypointsReloaded, "TomTom callbacks registered")
timers = {}
do
    local routeUID = TomTom:AddWaypoint(1, 0.25, 0.25, { title = "Route" })
    local arrowsBefore = #arrows
    ns.RouteWaypoints.FollowArrow({ uid = routeUID, transit = {} })
    eq(#arrows, arrowsBefore, "preexisting external arrow prevents setting a valid route target")
    eq(currentArrow.title, "existing external", "initialization preserves a preexisting external arrow")
    TomTom:RemoveWaypoint(routeUID)
end
TargetChanged(nil)
local function Fire(event, ...) scripts.OnEvent(frame, event, ...) end

local function Kinds(plan)
    local kinds = {}
    for _, step in ipairs(plan.route[1].steps) do kinds[#kinds + 1] = step.kind end
    return table.concat(kinds, ",")
end
local function Far() return { { name = "Far", mapID = 1, x = 10, y = 0, quests = { "Q" }, questIds = { 1 } } } end
local plan = RP.Plan(Far(), {})
eq(Kinds(plan), "ground,flight,ground", "two taxi nodes: walk to A, fly to B, walk on")
eq(table.concat(plan.route[1].steps[2].hops, ","), "10,20")
faction[20] = 0
eq(Kinds(RP.Plan(Far(), {})), "ground", "Horde-only node excluded for Alliance")
faction[20] = 1
eq(Kinds(RP.Plan(Far(), {})), "ground,flight,ground", "Alliance node allowed for Alliance")
faction[20] = 2

local times = RP.TravelTimes({ { mapID = 1, x = 0, y = 7 }, { x = 1, y = 1 }, { mapID = 1, x = 10, y = 0 } }, {})
eq(#times, 3, "one time per point")
eq(times[2], math.huge, "a point without a map is unknown")
ok(times[3] < times[1], "the far point a flight reaches comes before the nearer one on foot")
ok(math.abs(times[1] - 7000 * 1.3 / 7) < 1, "ground time on the detoured straight line")
local savedPosition = hbd.GetPlayerWorldPosition
hbd.GetPlayerWorldPosition = function() end
eq(RP.TravelTimes({ { mapID = 1, x = 0, y = 7 } }, {}), nil, "no player position, no times")
hbd.GetPlayerWorldPosition = savedPosition
eq(RP.TravelTimes({}, {})[1], nil, "no points, empty times")

local function Point(kind, name, x, y)
    return { kind = kind, name = name, zone = "Zone", mapID = 1, x = x, y = y, wx = x * 1000, wy = y * 1000, instance = 0 }
end
local function Leg(name, x, ids)
    local stop = Point("stop", name, x, 0)
    stop.questIds, stop.quests = ids, {}
    for i, id in ipairs(ids) do stop.quests[i] = "Q" .. id end
    return {
        stop = stop,
        steps = { { kind = "flight", from = Point("taxi", "A", 0.01, 0), to = Point("taxi", "B", 9.99, 0), hops = { 10, 20 } } },
    }
end
local function TwoLegs()
    return { start = Point("start", "Start", 0, 0), route = { Leg("Nia", 9.5, { 1 }), Leg("Bo", 9.7, { 2, 3 }) } }
end

local activeSettings = { waypoints = "replace" }
ns.GetSettings = function() return activeSettings end
local function Said(text)
    for _, line in ipairs(printed) do if line:find(text, 1, true) then return true end end
    return false
end
local function PauseShown()
    return view.banner == "Paused until you leave the instance"
end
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
local instanceID = 429
Stub({ IsInInstance = function() return true, "party" end,
    GetInstanceInfo = function() return "Dire Maul", "party", 1, "", 5, 0, false, instanceID end })
local function DireMaul(id)
    RP.Abort()
    local dm = Leg("Lorekeeper Lydros", 5, { 77 })
    dm.steps = {}
    dm.stop.mapID = 234
    dm.stop.entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance", instanceID = id }
    local count = RP.Start({ start = Point("start", "Start", 0, 0), route = { dm } }, { waypoints = "add" })
    return entries[1].leg, count
end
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
RP.ShowEmpty()
eq(view.state, "empty"); eq(view.message.text, "Nothing to turn in.")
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
eq(watchedEvents.QUEST_ACCEPTED, nil, "accepting a quest removes no stop"); eq(watchedEvents.QUEST_TURNED_IN, true)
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

local function Fly(seconds, landX)
    charStore = {}
    onTaxi = true
    hooks.TakeTaxiNode(2)
    onTaxi = false
    now = now + seconds
    player.wx, player.wy = landX, 0
    Fire("PLAYER_CONTROL_GAINED")
    return charStore.turnInRoute and charStore.turnInRoute.taxiSpeed
end
ok(math.abs((Fly(9980 / 40, 9990) or 0) - 40) < 1e-9, "40 yd/s at the destination is learned")
eq(Fly(9980 / 100, 9990), nil, "100 yd/s is above the clamp")
eq(Fly(9980 / 10, 9990), nil, "10 yd/s is below the clamp")
eq(Fly(9980 / 40, 5000), nil, "landing away from the destination is ignored")
ok(math.abs((Fly(9980 / 40, 9990 + 60) or 0) - 40) < 1e-9, "landing within the radius counts")

charStore = {}
local function Mount(speed, taxi)
    mounted, runSpeed, onTaxi = true, speed, taxi == true
    Fire("PLAYER_MOUNT_DISPLAY_CHANGED")
    RunTimers()
    onTaxi = false
    return charStore.turnInRoute.mountSpeed
end
eq(Mount(14), 14)
eq(Mount(30), 30, "a sprint raises the speed for now")
for _ = 1, 4 do Mount(14) end
eq(Mount(14), 14, "and ages out after five samples")
eq(Mount(60, true), 14, "taxi speed is not a mount sample")
mounted, runSpeed = false, 50
Fire("PLAYER_MOUNT_DISPLAY_CHANGED")
RunTimers()
eq(charStore.turnInRoute.mountSpeed, 14, "not mounted, no sample")

RP.Abort()
local inside = Leg("Lorekeeper Lydros", 5, { 77 })
inside.steps = {}
inside.stop.entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance" }
eq(RP.Start({ start = Point("start", "Start", 0, 0), route = { inside } }, { waypoints = "add" }), 2, "entrance and giver waypoints")
local leg = entries[1].leg
eq(leg.steps[#leg.steps].kind, "entrance"); eq(leg.transit[1].uid.title, "1. Enter via Dire Maul entrance")
eq(arrows[#arrows], leg.transit[1].uid, "arrow points at the entrance first")
ok(entries[1].steps[1].text == "Enter via Dire Maul entrance", "route list names the entrance")
eq(charStore.turnInRoute.route.legs[1].steps[#leg.steps].kind, "entrance", "saved route keeps the entrance")
TomTom:RemoveWaypoint(leg.transit[1].uid); RunTimers()
eq(leg.steps[#leg.steps].passed, true); eq(arrows[#arrows], leg.uid, "then the giver")
Stub({ IsInInstance = function() return true, "party" end })
Fire("PLAYER_ENTERING_WORLD")
Stub({ IsInInstance = function() return false, "none" end })
Fire("PLAYER_ENTERING_WORLD")
eq(leg.steps[#leg.steps].passed, true, "an entrance passed by arrival stays passed on leaving the instance")
eq(leg.transit[1] and leg.transit[1].uid, nil, "and gets no waypoint again")
eq(arrows[#arrows], leg.uid, "the arrow stays on the giver")
eq(charStore.turnInRoute.route.legs[1].steps[#leg.steps].passed, true, "the saved route keeps it passed")
RP.Abort()
local world = hbd.GetWorldCoordinatesFromZone
hbd.GetWorldCoordinatesFromZone = function(_, x, y, mapID) if mapID == 1444 then return x * 1000, y * 1000, 0 end end
local instancePlan = RP.Plan({ { name = "Lorekeeper Lydros", mapID = 236, x = 0.5, y = 0.5, quests = { "Libram" }, questIds = { 77 },
    entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance" } } }, {})
eq(instancePlan.unknown, 0, "an instance giver is located by its entrance"); eq(#instancePlan.route, 1); eq(instancePlan.route[1].stop.wx, 590)
hbd.GetWorldCoordinatesFromZone = world

RP.Abort()
local own = Leg("Ordinary", 5, { 81 })
own.stop.entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Somewhere" }
local ownPlan = RP.Plan({ { name = "Ordinary", mapID = 1, x = 0.5, y = 0.5, quests = { "Q" }, questIds = { 81 }, entrance = own.stop.entrance } }, {})
eq(ownPlan.route[1].stop.wx, 500, "a stop with its own coordinates keeps its own location")

local function Guarded(entrance)
    RP.Abort()
    local g = Leg("Guarded", 5, { 82 })
    g.steps = {}
    g.stop.entrance = entrance
    RP.Start({ start = Point("start", "Start", 0, 0), route = { g } }, { waypoints = "add" })
    return entries[1].leg
end
eq(#Guarded({ x = 0.1, y = 0.1, name = "No map" }).steps, 0, "an entrance without a map adds no step")
eq(#Guarded({ mapID = 1444, x = 0.1, y = 0.1 }).steps, 0, "an entrance without a name adds no step")

local function SavedEntranceRoute()
    RP.Abort()
    local g = Leg("Lydros", 5, { 83 })
    g.steps = {}
    g.stop.entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance" }
    RP.Start({ start = Point("start", "Start", 0, 0), route = { g } }, { waypoints = "add" })
    return entries[1].leg
end
local fresh = SavedEntranceRoute()
local unpassedSave = CopyTable(charStore.turnInRoute.route)
TomTom:RemoveWaypoint(fresh.transit[1].uid); RunTimers()
local passedSave = CopyTable(charStore.turnInRoute.route)
eq(passedSave.legs[1].steps[1].passed, true, "passed entrance is saved as passed")

RP.Abort()
charStore.turnInRoute.route = CopyTable(unpassedSave)
RP.Restore()
local restoredLeg = entries[1].leg
eq(#restoredLeg.transit, 1, "restore adds the waypoint of an unpassed entrance")
eq(restoredLeg.transit[1].uid.title, "1. Enter via Dire Maul entrance")
eq(restoredLeg.stop.entrance and restoredLeg.stop.entrance.name, "Dire Maul entrance", "restore keeps the stop's entrance")

RP.Abort()
charStore.turnInRoute.route = CopyTable(passedSave)
RP.Restore()
restoredLeg = entries[1].leg
eq(#restoredLeg.transit, 0, "restore skips the waypoint of a passed entrance")
eq(restoredLeg.steps[1].passed, true)

RP.Abort()
passedSave.shortestPath = true
charStore.turnInRoute.route = CopyTable(passedSave)
RP.Restore()
local replanned = entries[1].leg
local entranceSteps = 0
for _, step in ipairs(replanned.steps) do if step.kind == "entrance" then entranceSteps = entranceSteps + 1 end end
eq(entranceSteps, 1, "a legacy Shortest Path save keeps one entrance step")
eq(replanned.steps[#replanned.steps].passed, true, "and keeps the entrance passed")
eq(#replanned.transit, 0, "and adds no waypoint for the passed entrance")
RP.Abort()

Stub({ IsInInstance = function() return true, "party" end })
eq(DireMaul(429).steps[1].passed, true)
local enteredSave = CopyTable(charStore.turnInRoute.route)
RP.Abort()
Stub({ IsInInstance = function() return false, "none" end })
charStore.turnInRoute.route = CopyTable(enteredSave)
RP.Restore()
restoredLeg = entries[1].leg
eq(restoredLeg.steps[1].passed, false, "restore outside the instance re-arms an entrance passed by entering it")
eq(#restoredLeg.transit, 1, "and adds its waypoint again")
eq(arrows[#arrows], restoredLeg.transit[1] and restoredLeg.transit[1].uid, "the arrow points at the entrance")
eq(charStore.turnInRoute.route.legs[1].steps[1].passed, false, "the saved route keeps it re-armed")
RP.Abort()
Stub({ IsInInstance = function() return true, "party" end })
charStore.turnInRoute.route = CopyTable(enteredSave)
shown = false
RP.Restore()
eq(entries[1].leg.steps[1].passed, true, "restore inside the instance keeps it passed")
eq(shown, true, "a restore shows the window")
ok(PauseShown(), "a route restored inside an instance is paused")
RP.Abort()
Stub({ IsInInstance = function() return false, "none" end })

ok(watchedEvents.TAXIMAP_OPENED, "the planner watches the flight map");
(function()
    local function AutoFlyPasses(flown)
        local at = 10
        local function TaxiNodes()
            local list = {}
            for i, id in ipairs({ 10, 20, 30 }) do list[i] = { slotIndex = i, nodeID = id, name = "N" .. id, state = id == at and 0 or 1 } end
            return list
        end
        Stub({ C_TaxiMap = { GetTaxiNodesForMap = C_TaxiMap.GetTaxiNodesForMap, GetAllTaxiNodes = TaxiNodes } })
        local function TwoFlights()
            local flightLeg = Leg("Far", 9.5, { 1 })
            flightLeg.steps = {
                { kind = "flight", from = Point("taxi", "N10", 0.01, 0), to = Point("taxi", "N20", 5, 0), hops = { 10, 20 } },
                { kind = "flight", from = Point("taxi", "N20", 5.01, 0), to = Point("taxi", "N30", 9, 0), hops = { 20, 30 } },
            }
            return { start = Point("start", "Start", 0, 0), route = { flightLeg } }
        end
        local function TakeOff(dest)
            Fire("TAXIMAP_OPENED")
            local slot = flown[#flown]
            hooks.TakeTaxiNode(slot)
            onTaxi = true
            Fire("PLAYER_CONTROL_LOST"); RunTimers()
            onTaxi, at = false, dest
            return slot
        end

        local savedTomTom = _G.TomTom
        _G.TomTom = nil
        at = 10
        RP.Start(TwoFlights(), {})
        local steps = entries[1].leg.steps
        eq(TakeOff(20), 2, "without TomTom the first flight is taken")
        eq(steps[1].passed, true, "taking off to a flight step's destination marks it passed")
        eq(steps[2].passed, nil, "and only that step")
        eq(TakeOff(30), 3, "the second flight in the same flightLeg is taken too")
        eq(steps[2].passed, true, "and marked passed on takeoff")
        eq(charStore.turnInRoute.route.legs[1].steps[2].passed, true, "the saved route keeps it passed")
        RP.Abort()
        _G.TomTom = savedTomTom

        at = 10
        RP.Start(TwoFlights(), { waypoints = "add" })
        local flightLeg = entries[1].leg
        eq(#flightLeg.transit, 2, "with TomTom both flights get transit waypoints")
        local firstUid, secondUid = flightLeg.transit[1].uid, flightLeg.transit[2].uid
        TakeOff(20)
        eq(flightLeg.steps[1].passed, true, "with TomTom the flight taken is passed")
        eq(flightLeg.steps[2].passed, nil, "the next flight is not marked as well")
        eq(valid[firstUid], nil, "the flight's own waypoint is removed"); eq(valid[secondUid], true, "the next flight keeps its waypoint")
        TakeOff(30)
        eq(flightLeg.steps[2].passed, true, "the second flight passes on its own takeoff")
        RP.Abort()

        at = 10
        RP.Start(TwoFlights(), { waypoints = "add" })
        flightLeg = entries[1].leg
        onTaxi = true; Fire("PLAYER_CONTROL_LOST"); RunTimers(); onTaxi = false
        eq(flightLeg.steps[1].passed, true, "a taxi without a known destination still passes the first flight waypoint")
        eq(flightLeg.steps[2].passed, nil)
        RP.Abort()
    end

    local function AutoFlyFindings(flown)
        local at = 10
        Stub({ C_TaxiMap = { GetTaxiNodesForMap = C_TaxiMap.GetTaxiNodesForMap, GetAllTaxiNodes = function()
            local list = {}
            for i, id in ipairs({ 10, 20, 30, 40 }) do list[i] = { slotIndex = i, nodeID = id, name = "N" .. id, state = id == at and 0 or 1, position = { x = i * 0.1, y = 0 } } end
            return list
        end } })
        local function Flight(id, from, to, hops)
            return { kind = "flight", from = Point("taxi", from, id * 0.01, 0), to = Point("taxi", to, id * 0.1, 0), hops = hops }
        end
        local function Route(...)
            local route = {}
            for i, steps in ipairs({ ... }) do
                route[i] = Leg("Stop" .. i, 9 + i * 0.1, { i })
                route[i].steps = steps
            end
            return { start = Point("start", "Start", 0, 0), route = route }
        end
        local function Open()
            local count = #flown
            Fire("TAXIMAP_OPENED")
            return flown[count + 1]
        end
        local function TakeOff(slot, dest)
            hooks.TakeTaxiNode(slot)
            onTaxi = true
            Fire("PLAYER_CONTROL_LOST"); RunTimers()
            onTaxi, at = false, dest
        end

        local savedDefault, savedAdd = TomTom.DefaultCallbacks, TomTom.AddWaypoint
        local reached = {}
        TomTom.DefaultCallbacks = function()
            return { distance = { [10] = function(_, uid) TomTom:RemoveWaypoint(uid) end } }
        end
        TomTom.AddWaypoint = function(self, mapID, x, y, opts)
            local uid = savedAdd(self, mapID, x, y, opts)
            reached[uid] = opts.callbacks.distance[10]
            return uid
        end
        at = 10
        RP.Start(Route({ Flight(1, "N10", "N20", { 10, 20 }) }), { waypoints = "add" })
        local flightLeg = entries[1].leg
        local transit = flightLeg.transit[1].uid
        reached[transit]("distance", transit); RunTimers()
        eq(flightLeg.steps[1].passed, true, "reaching the flight point clears its waypoint and passes the step")
        eq(Open(), 2, "auto-fly still flies at the flight master after the arrival clear")
        TakeOff(2, 20)
        eq(flightLeg.steps[1].taken, true, "taking that flight marks it taken")
        eq(Open(), nil, "a taken flight does not fly again")
        RP.Abort()
        TomTom.DefaultCallbacks, TomTom.AddWaypoint = savedDefault, savedAdd

        at = 10
        RP.Start(Route({ Flight(1, "N10", "N20", { 10, 20 }), { kind = "ground", from = Point("taxi", "N20", 0.1, 0), to = Point("taxi", "N30", 0.3, 0) }, Flight(3, "N30", "N40", { 30, 40 }) }), { waypoints = "add" })
        flightLeg = entries[1].leg
        TakeOff(2, 20)
        eq(flightLeg.steps[1].taken, true, "the first flight of an A-B, walk, C-D leg is taken")
        TakeOff(1, 10)
        eq(flightLeg.steps[3].passed, nil, "a taxi to a node no flight goes to passes nothing")
        eq(flightLeg.steps[3].taken, nil, "and takes nothing")
        RP.Abort()

        local savedTomTom = _G.TomTom
        _G.TomTom = nil
        at = 10
        RP.Start(Route({ { kind = "boat", from = Point("dock", "Menethil", 0.02, 0), to = Point("dock", "Theramore", 0.03, 0) },
            Flight(1, "N10", "N20", { 10, 20 }) }), {})
        eq(Open(), 2, "boat Menethil-Theramore, then fly Theramore-Gadgetzan without TomTom flies")
        RP.Abort()

        RP.Start(Route({ Flight(1, "N10", "N20", { 10, 20 }) }), {})
        hooks.TakeTaxiNode(2)
        for _ = 1, 21 do RunTimers() end
        onTaxi = true; Fire("PLAYER_CONTROL_LOST"); RunTimers(); onTaxi = false
        eq(entries[1].leg.steps[1].passed, nil, "a scripted taxi after a given-up takeoff takes nothing")
        RP.Abort()
        RP.Start(Route({ Flight(1, "N10", "N30", { 10, 30 }) }), {})
        hooks.TakeTaxiNode(3)
        now = now + 11
        onTaxi = true; Fire("PLAYER_CONTROL_LOST"); RunTimers(); onTaxi = false
        eq(entries[1].leg.steps[1].passed, nil, "a scripted taxi long after an untimed TakeTaxiNode takes nothing")
        RP.Abort()
        hooks.TakeTaxiNode(3)
        onTaxi = true; Fire("PLAYER_CONTROL_LOST"); RunTimers(); onTaxi = false
        RP.Start(Route({ Flight(1, "N10", "N30", { 10, 30 }) }), {})
        onTaxi = true; Fire("PLAYER_CONTROL_LOST"); RunTimers(); onTaxi = false
        eq(entries[1].leg.steps[1].passed, nil, "a taxi taken with no route leaves no target for a later one")
        RP.Abort()
        _G.TomTom = savedTomTom

        at = 10
        RP.Start(Route({ Flight(1, "N10", "N20", { 10, 20 }) }, { Flight(2, "N10", "N30", { 10, 30 }) }), { waypoints = "add" })
        eq(Open(), 2, "without a picked stop the first open leg's flight flies")
        RP.Abort()
        RP.Start(Route({ Flight(1, "N10", "N20", { 10, 20 }) }, { Flight(2, "N10", "N30", { 10, 30 }) }), { waypoints = "add" })
        winOpts.onArrow(entries[2].leg)
        eq(Open(), 3, "a picked stop's leg decides the flight")
        TakeOff(3, 30)
        eq(entries[2].leg.steps[1].taken, true, "the takeoff marks the picked leg's flight")
        eq(entries[1].leg.steps[1].taken, nil, "not the first leg's")
        RP.Abort()
    end

    local flown = {}
    Stub({
        Enum = { FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 } },
        IsShiftKeyDown = function() return false end,
        InCombatLockdown = function() return false end,
        TakeTaxiNode = function(slot) flown[#flown + 1] = slot end,
        C_TaxiMap = {
            GetTaxiNodesForMap = C_TaxiMap.GetTaxiNodesForMap,
            GetAllTaxiNodes = function()
                return { { slotIndex = 1, nodeID = 10, name = "A", state = 0 }, { slotIndex = 2, nodeID = 20, name = "B", state = 1 } }
            end,
        },
    })
    ns.GetSettings = function() return { autoFly = true } end
    Fire("TAXIMAP_OPENED")
    eq(#flown, 0, "no route: the flight map opens as usual")
    RP.Start(TwoLegs(), {})
    local printedBefore = #printed
    Fire("TAXIMAP_OPENED")
    eq(flown[1], 2, "an active route flies to its next flight destination")
    eq(printed[printedBefore + 1], "Quest Route: flying to B. Hold Shift at a flight master to choose yourself.", "and says so")
    ok(hooks.TakeTaxiNode == ns.RouteTravel.OnTakeTaxiNode, "flight timing still hooks TakeTaxiNode")
    RP.Abort()
    AutoFlyPasses(flown)
    AutoFlyFindings(flown)
end)()

ns.GetSettings = savedGetSettings
for k, saved in pairs(touched) do _G[k] = saved[1] end
