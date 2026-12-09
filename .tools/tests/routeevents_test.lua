local charStore = {}
local savedGetSettings = ns.GetSettings
ns.IS_FOREVER = true
ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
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

local pendingCallback, pendingCancelled
ns.ShortestPath = {
    Available = function() return true end,
    Order = function(_, _, done)
        pendingCallback = done
        return function() pendingCancelled = true end
    end,
}
RP.RegisterSource("pending", { title = "Pending", kind = "pickup", refresh = function() end, collect = function()
    return { { name = "Pending", mapID = 1, x = 0.5, y = 0.5, quests = { "Q" }, questIds = { 99 } } }
end })
local pendingDone = false
RP.PlanSources({ "pending" }, {}, function() pendingDone = true end)
RP.Abort()
ok(pendingCancelled, "abort cancels pending route planning without active legs")
pendingCallback(nil)
eq(pendingDone, false, "late planning callback cannot start a route after abort")

ns.ShortestPath.Order = function(_, _, done) pendingCallback = done end
local handlelessStarted
RP.PlanSources({ "pending" }, {}, function(_, routeStarted) handlelessStarted = routeStarted end)
local printCount = #printed
Fire("QUEST_REMOVED", 99)
pendingCallback(nil)
eq(handlelessStarted, true, "quest removal leaves handle-less planning alive")
eq(#printed, printCount, "quest removal does not announce cancellation without a handle")
RP.Abort()
ns.ShortestPath.Order = function() return function() end end
RP.PlanSources({ "pending" }, {}, function() end)
Fire("QUEST_REMOVED", 99)
eq(printed[#printed], "Your quests changed while routing. Route again.", "a source without a noun keeps the quest text")
RP.RegisterSource("pendingBooks", { title = "Books", noun = { "book", "books" }, collect = function()
    return { { name = "Shelf", mapID = 1, x = 0.5, y = 0.5, quests = { "B" }, questIds = { 98 } } }
end })
RP.PlanSources({ "pendingBooks" }, {}, function() end)
Fire("QUEST_REMOVED", 98)
eq(printed[#printed], "Your books changed while routing. Route again.", "a single source with a noun names it")
do
    local callerKeys = { "pendingBooks" }
    RP.PlanSources(callerKeys, {}, function() end)
    callerKeys[2] = "pending"
    Fire("QUEST_REMOVED", 98)
    eq(printed[#printed], "Your books changed while routing. Route again.", "changing the caller's keys later keeps the noun")
end
RP.PlanSources({ "pending", "pendingBooks" }, {}, function() end)
Fire("QUEST_REMOVED", 98)
eq(printed[#printed], "Your quests changed while routing. Route again.", "several sources keep the quest text")
RP.Abort()
do
    RP.RegisterSource("pendingShelf", { title = "Shelf", noun = { "book", "books" }, questLog = false, collect = function()
        return { { name = "Shelf", mapID = 1, x = 0.5, y = 0.5, quests = { "B" }, questIds = { 97 } } }
    end })
    local cancelled = false
    ns.ShortestPath.Order = function() return function() cancelled = true end end
    local count = #printed
    RP.PlanSources({ "pendingShelf" }, {}, function() end)
    Fire("QUEST_TURNED_IN", 4242)
    Fire("QUEST_REMOVED", 4243)
    eq(cancelled, false, "a book plan survives an unrelated quest turn-in"); eq(#printed, count, "and says nothing")
    RP.PlanSources({ "pendingShelf", "pending" }, {}, function() end)
    Fire("QUEST_TURNED_IN", 4242)
    eq(cancelled, true, "a plan with a quest log source still cancels")
    RP.Abort()
end
ns.ShortestPath = nil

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

local spStatus, watched, submissions, cancels = "empty", nil, {}, 0
local activeSettings = { useShortestPath = true, waypoints = "replace" }
ns.GetSettings = function() return activeSettings end
ns.ShortestPath = {
    Available = function() return true end,
    Status = function() return spStatus end,
    Watch = function(fn) watched = fn; return function() watched = nil end end,
    CancelOwned = function() if spStatus == "owned" then cancels = cancels + 1; spStatus = "empty"; return true end return false end,
    Order = function(_, _, done)
        local p = TwoLegs(); p.routed, p.total, p.unknown, p.unreachable = 3, 60, 2, 1
        done(p); return function() end
    end,
    Start = function(planToStart, _, done)
        submissions[#submissions + 1] = planToStart
        spStatus = "owned"
        done(true)
        return function() end
    end,
}
RP.Start(TwoLegs(), { waypoints = "add" })
local resultMessage
RP.PlanSources({ "pending" }, activeSettings, function(message) resultMessage = message end)
ok(resultMessage:find("1 turn-in can't be reached.", 1, true), "SPF success reports unreachable turn-ins")
ok(resultMessage:find("2 turn-ins have no known location.", 1, true), "SPF success reports unknown turn-ins")
ok(resultMessage:find(", guided by Shortest Path.", 1, true), resultMessage)
ok(watched ~= nil, "accepted journey is watched")
eq(RP.UsingShortestPath(), true, "accepted SPF journey owns guidance")
eq(ns.RouteState.Meta().kind, nil, "a source registered with kind pickup plans as a plain source")
eq(ns.RouteState.Meta().keys[1], "pending")
eq(ns.RouteSources.Get("pending").refresh, nil, "a source keeps no refresh of its own")
eq(ns.RouteSources.Get("pending").kind, nil, "nor a kind")
eq(next(valid), nil, "handoff removes KLH TomTom waypoints")
activeSettings.useShortestPath = false
if RP.SettingsChanged then RP.SettingsChanged() end
eq(RP.UsingShortestPath(), false, "disabling SPF leaves active guidance")
eq(cancels, 1, "disabling SPF cancels owned journey")
ok(next(valid) ~= nil, "disabling SPF restores configured KLH waypoints")
activeSettings.useShortestPath = true
RP.PlanSources({ "pending" }, activeSettings, function() end)
cancels = 0
local before = #submissions
spStatus = "pending"
assert(watched)("pending")
eq(RP.UsingShortestPath(), true, "owned loading retains SPF guidance")
Fire("QUEST_REMOVED", 2)
eq(#submissions, before, "held-stop update waits while SPF loads")
spStatus = "owned"
assert(watched)("owned")
eq(#submissions, before + 1, "held-stop update resumes once ownership is visible")
before = #submissions
Fire("QUEST_REMOVED", 1)
eq(#submissions, before + 1, "stop removal resubmits held stops")
eq(#submissions[#submissions].route, 1, "quest removal resubmits remaining stops")
RP.Abort()
eq(cancels, 1, "abort cancels owned SPF journey")
RP.PlanSources({ "pending" }, activeSettings, function() end)
local foreignWaypoint = TomTom:AddWaypoint(1, 0.7, 0.7, { title = "Other" })
shown = false
spStatus = "foreign"
assert(watched)("foreign")
eq(shown, false, "Shortest Path fallback keeps the hidden window hidden")
eq(valid[foreignWaypoint], nil, "fallback honors replace waypoint preference")
eq(RP.UsingShortestPath(), false, "foreign replacement switches to fallback")
eq(charStore.turnInRoute.route.kind, nil, "fallback saves no route kind")
eq(charStore.turnInRoute.route.keys[1], "pending", "fallback saves the original source")
do
local fallbackUIDs, fallbackCount = {}, 0
for _, leg in ipairs(ns.RouteState.legs) do
    if leg.uid then fallbackUIDs[leg.uid] = true; eq(valid[leg.uid], true, "fallback leg waypoint is registered") end
end
for uid in pairs(valid) do
    fallbackCount = fallbackCount + 1
    ok(fallbackUIDs[uid], "fallback leaves only its own leg waypoints")
end
ok(fallbackCount > 0, "foreign replacement rebuilds KLH waypoints")
end
eq(cancels, 1, "foreign replacement is not cancelled")
RP.Abort()
RP.PlanSources({ "pending" }, activeSettings, function() end)
local obsoleteWatch = watched
spStatus = "pending"
RP.Abort()
eq(cancels, 1, "abort defers cancellation while owned journey loads")
assert(watched)("pending")
eq(cancels, 1, "pending notification does not cancel")
spStatus = "owned"
assert(watched)("owned")
eq(cancels, 2, "deferred abort cancels owned journey when visible")
RP.PlanSources({ "pending" }, activeSettings, function() end)
assert(obsoleteWatch)("empty")
eq(RP.UsingShortestPath(), true, "obsolete watch cannot disturb a newer journey")
local asyncDone, asyncCancelled
ns.ShortestPath.Start = function(_, _, done)
    asyncDone = done
    return function() asyncCancelled = true end
end
Fire("QUEST_REMOVED", 1)
RP.Abort()
ok(asyncCancelled, "abort cancels pending held-stop resubmission")
asyncDone(false)
eq(RP.Active(), false, "late resubmission cannot recreate aborted route")
local liveSettings = { useShortestPath = true }
local liveCallback, starts = nil, 0
ns.GetSettings = function() return liveSettings end
ns.ShortestPath.Order = function(_, _, done) liveCallback = done; return function() end end
ns.ShortestPath.Start = function() starts = starts + 1 end
RP.PlanSources({ "pending" }, liveSettings, function() end, function() return liveSettings end)
liveSettings = { useShortestPath = false }
local latePlan = TwoLegs(); latePlan.routed, latePlan.total = 3, 60
assert(liveCallback)(latePlan)
eq(starts, 0, "profile switch prevents late SPF submission")
RP.Abort()
local popupData, popupHidden
Stub({
    StaticPopupDialogs = {},
    StaticPopup_Show = function(_, _, _, data) popupData = data; return {} end,
    StaticPopup_Hide = function() popupHidden = true end,
})
ns.ShortestPath.Order = function(_, _, done) done(latePlan); return function() end end
local answered
ns.ShortestPath.Start = function(_, confirm, done)
    confirm({ owner = "Other", destination = "There" }, function(answer) answered = answer; done(false, "declined") end)
    return function() end
end
RP.PlanSources({ "pending" }, {}, function() end)
ok(popupData ~= nil, "foreign SPF journey prompts before replacement")
eq(_G.StaticPopupDialogs.KLH_ROUTE_REPLACE_SHORTEST_PATH.text, "Shortest Path already has a route. Replace it with this one?")
if popupData then
    _G.StaticPopupDialogs.KLH_ROUTE_REPLACE_SHORTEST_PATH.OnCancel(nil, popupData)
    eq(answered, false, "decline is passed to adapter")
end
RP.Abort()
popupData = nil
RP.PlanSources({ "pending" }, {}, function() end)
if popupData then
    _G.StaticPopupDialogs.KLH_ROUTE_REPLACE_SHORTEST_PATH.OnAccept(nil, popupData)
    eq(answered, true, "acceptance is passed to adapter")
end
RP.Abort()
local popupSettings = { useShortestPath = true }
answered = nil
popupData = nil
RP.PlanSources({ "pending" }, popupSettings, function() end, function() return popupSettings end)
popupSettings.useShortestPath = false
_G.StaticPopupDialogs.KLH_ROUTE_REPLACE_SHORTEST_PATH.OnAccept(nil, popupData)
eq(answered, false, "disabling SPF before confirmation never accepts replacement")
RP.Abort()
popupSettings = { useShortestPath = true }
local originalSettings = popupSettings
answered, popupData = nil, nil
RP.PlanSources({ "pending" }, originalSettings, function() end, function() return popupSettings end)
popupSettings = { useShortestPath = true }
_G.StaticPopupDialogs.KLH_ROUTE_REPLACE_SHORTEST_PATH.OnAccept(nil, popupData)
eq(answered, false, "profile switch before confirmation never accepts replacement")
RP.Abort()
popupData = nil
RP.PlanSources({ "pending" }, {}, function() end)
local oldPopup = popupData
Fire("QUEST_REMOVED", 99)
ok(popupHidden, "quest removal hides pending replacement confirmation")
RP.Abort()
ok(popupHidden, "abort hides pending replacement confirmation")
if oldPopup then
    answered = nil
    _G.StaticPopupDialogs.KLH_ROUTE_REPLACE_SHORTEST_PATH.OnAccept(nil, oldPopup)
    eq(answered, nil, "aborted confirmation cannot submit")
end
ns.ShortestPath = nil

local updates, journey, submittedRoutes, actualCancels = {}, nil, {}, 0
local actualAPI = { version = 2 }
actualAPI.Estimate = function(_, x, _, _, toX) return math.abs(x - toX) * 100 + 1 end
actualAPI.NavigateRoute = function(owner, stops)
    journey = { owner = owner, stops = stops }
    submittedRoutes[#submittedRoutes + 1] = stops
    return true
end
actualAPI.CurrentStop = function(owner)
    if journey and journey.owner == owner then return 1 end
    return nil, "none"
end
local loading = false
local watchers = {}
local function watcher() for _, fn in pairs(CopyTable(watchers)) do fn() end end
actualAPI.Journey = function() if loading then return nil, "loading" end if journey then return journey end return nil, "none" end
actualAPI.JourneyState = function() return { busy = journey ~= nil, owner = journey and journey.owner, pending = loading } end
actualAPI.Cancel = function(owner)
    if journey and journey.owner == owner then journey = nil; actualCancels = actualCancels + 1; return true end
    return false
end
actualAPI.Active = function() return journey ~= nil end
actualAPI.Ended = function() return nil end
actualAPI.Subscribe = function(callback) local key = {}; watchers[key] = callback; return function() watchers[key] = nil end end
Stub({
    ShortestPathForever = { API = actualAPI },
    InCombatLockdown = function() return false end,
    CreateFrame = function()
        return { SetScript = function(_, script, fn) if script == "OnUpdate" then updates[1] = fn end end }
    end,
})
addon("Features/TurnInRoute/ShortestPath.lua")
local function Said(text)
    for _, line in ipairs(printed) do if line:find(text, 1, true) then return true end end
    return false
end
local function PauseShown()
    return view.banner == "Paused until you leave the instance"
end
local function RunUpdates()
    local count = 0
    while updates[#updates] and count < 100 do updates[#updates](); count = count + 1 end
    ok(count < 100, "real SPF ordering completes")
end
RP.RegisterSource("integration", { collect = function()
    return {
        { name = "One", zone = "Zone", mapID = 1, x = 0.2, y = 0.2, quests = { "One" }, questIds = { 101 } },
        { name = "Two", zone = "Zone", mapID = 1, x = 0.3, y = 0.3, quests = { "Two" }, questIds = { 102 } },
    }
end })
local integrated = false
RP.PlanSources({ "integration" }, {}, function(_, started) integrated = started end)
eq(#submittedRoutes, 0, "real adapter orders across frames before submission")
RunUpdates()
ok(integrated, "real adapter and planner start route")
eq(#submittedRoutes[1], 2, "real adapter submits every stop")
ok(submittedRoutes[1][1].hold and submittedRoutes[1][2].hold, "submitted stops are held")
eq(RP.UsingShortestPath(), true, "real SPF journey owns route")
eq(next(valid), nil, "real SPF journey suppresses KLH TomTom waypoints")
local savedSPRoute, savedJourney = charStore.turnInRoute.route, journey
RP.Abort()
charStore.turnInRoute.route, journey = savedSPRoute, savedJourney
actualCancels = 0
ns.GetSettings = function() return { useShortestPath = true, waypoints = "add" } end
RP.Restore()
eq(shown, true, "restoring a route shows the window")
eq(view.state, "active", "restoring renders the route")
eq(RP.UsingShortestPath(), true, "restore retains enabled owned SPF journey")
eq(actualCancels, 0, "restore does not cancel owned SPF journey")
eq(next(valid), nil, "restore does not add fallback waypoints for SPF")
RP.Abort()
charStore.turnInRoute.route, journey = savedSPRoute, savedJourney
loading = true
RP.Restore()
eq(RP.UsingShortestPath(), true, "restore retains pending SPF journey")
Fire("QUEST_REMOVED", 101)
eq(#submittedRoutes, 1, "pending restore defers journey update")
loading = false
watcher()
eq(#submittedRoutes, 2, "pending restore updates once journey loads")
eq(#submittedRoutes[2], 1, "restored journey update excludes removed quest")
RP.Abort()
savedSPRoute.shortestPath = nil
charStore.turnInRoute.route, journey = savedSPRoute, savedJourney
actualCancels = 0
local restoreSettings = { useShortestPath = false, waypoints = "add" }
ns.GetSettings = function() return restoreSettings end
RP.Restore()
eq(actualCancels, 1, "restore cancels surviving owned SPF journey when disabled")
ok(next(valid) ~= nil, "restored SPF route gains KLH waypoints")
ok(entries[1] and #entries[1].leg.steps > 0, "restored SPF route is replanned for KLH")
RP.Abort()
charStore.turnInRoute.route = savedSPRoute
savedSPRoute.shortestPath = true
journey = { owner = "Other", goal = { map = 1, x = 0.4, y = 0.4 } }
RP.Restore()
eq(journey.owner, "Other", "restoring SPF route never cancels foreign journey")
eq(actualCancels, 1, "foreign restore does not call owned cancellation")
RP.Abort()
journey = nil
actualCancels = 0
RP.PlanSources({ "integration" }, {}, function() end)
RunUpdates()
wipe(submittedRoutes)
Fire("QUEST_REMOVED", 101)
eq(#submittedRoutes, 1, "quest removal resubmits through real adapter")
eq(#submittedRoutes[1], 1, "resubmission retains remaining stop")
RP.Abort()

RP.RegisterSource("entranced", { collect = function()
    return {
        { name = "Lorekeeper Lydros", zone = "Zone", mapID = 236, x = 0.5, y = 0.5, quests = { "Libram" }, questIds = { 201 },
            entrance = { mapID = 1444, x = 0.6, y = 0.6, name = "Dire Maul entrance" } },
        { name = "Two", zone = "Zone", mapID = 1, x = 0.3, y = 0.3, quests = { "Two" }, questIds = { 202 } },
    }
end })
local cancelsBefore = actualCancels
local savedWorld = hbd.GetWorldCoordinatesFromZone
hbd.GetWorldCoordinatesFromZone = function(_, x, y, mapID) if mapID ~= 236 then return x * 1000, y * 1000, 0 end end
wipe(submittedRoutes)
RP.PlanSources({ "entranced" }, { useShortestPath = true }, function() end)
RunUpdates()
local function Targets(route)
    local found = {}
    for i, stop in ipairs(route) do found[i] = stop.map end
    return found
end
ok(RP.UsingShortestPath(), "instance giver route goes to Shortest Path")
local lydros = entries[1] and entries[1].leg.stop.name == "Lorekeeper Lydros" and entries[1].leg or entries[2].leg
eq(lydros.stop.wx, 600, "Shortest Path branch keeps the entrance-derived world position")
local submitted = Targets(submittedRoutes[1])
eq(#submitted, 2, "Shortest Path submits both nonnil targets")
ok((submitted[1] == 1444 and submitted[2] == 1) or (submitted[1] == 1 and submitted[2] == 1444), "Shortest Path targets the entrance and the other stop")
ok(submitted[1] ~= 236 and submitted[2] ~= 236, "Shortest Path never targets the instance map")
wipe(submittedRoutes)
Fire("QUEST_REMOVED", 202)
local resubmitted = submittedRoutes[1] and Targets(submittedRoutes[1])
eq(resubmitted and resubmitted[1], 1444, "journey update keeps targeting the entrance")
local function lydrosPassed()
    for _, e in ipairs(entries) do
        for _, step in ipairs(e.leg.steps) do if step.kind == "entrance" and step.passed then return true end end
    end
    return false
end
local playerMap, realMap, fakeMap = 999, C_Map, {}
for k, v in pairs(C_Map) do fakeMap[k] = v end
fakeMap.GetBestMapForUnit = function() return playerMap end
fakeMap.GetMapGroupID = function(mapID) return ({ [236] = 5, [237] = 5, [999] = 7 })[mapID] end
Stub({ C_Map = fakeMap })
Stub({ IsInInstance = function() return true, "party" end })
wipe(submittedRoutes)
Fire("PLAYER_ENTERING_WORLD")
eq(#submittedRoutes, 0, "another instance leaves the entrance unpassed")
ok(not lydrosPassed(), "and the entrance stays unpassed")
playerMap = 237
Fire("PLAYER_ENTERING_WORLD")
eq(#submittedRoutes, 0, "inside the instance Shortest Path stays paused")
local passedEntrance = false
for _, step in ipairs(lydros.steps) do if step.kind == "entrance" and step.passed then passedEntrance = true end end
ok(passedEntrance, "entering the instance marks the entrance passed")
Stub({ IsInInstance = function() return false, "none" end })
Fire("PLAYER_ENTERING_WORLD")
local entered = submittedRoutes[1] and Targets(submittedRoutes[1])
eq(entered and entered[1], 1444, "leaving the instance before the pickup sends Shortest Path to the entrance again")
ok(not lydrosPassed(), "and re-arms the entrance")
RP.Abort()
Stub({ IsInInstance = function() return false, "none" end })
RP.PlanSources({ "entranced" }, { useShortestPath = true }, function() end)
RunUpdates()
Stub({ IsInInstance = function() return true, "party" end })
Fire("PLAYER_ENTERING_WORLD")
local sawRoute, sawJourney = charStore.turnInRoute.route, journey
eq(sawJourney, nil, "the pause cancels the owned journey")
RP.Abort()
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
local function Deep(t)
    if type(t) ~= "table" then return t end
    local copy = {}
    for k, v in pairs(t) do copy[k] = Deep(v) end
    return copy
end
local sawCopy = Deep(sawRoute)
RP.Abort()
charStore.turnInRoute.route, journey = sawRoute, sawJourney
local settingsBefore = ns.GetSettings
ns.GetSettings = function() return { useShortestPath = true, waypoints = "add" } end
wipe(submittedRoutes)
RP.Restore()
eq(RP.UsingShortestPath(), true, "a reload inside the instance keeps Shortest Path")
ok(PauseShown(), "and the restored route is paused")
eq(#submittedRoutes, 0, "nothing is submitted inside the instance")
Stub({ IsInInstance = function() return false, "none" end })
Fire("PLAYER_ENTERING_WORLD")
eq(#submittedRoutes, 1, "leaving submits the restored route once")
local restoredTargets = submittedRoutes[1] and Targets(submittedRoutes[1])
local seen = {}
for _, map in ipairs(restoredTargets or {}) do seen[map] = true end
ok(seen[1444] and not seen[236], "leaving re-arms the restored route's passed entrance")
wipe(submittedRoutes)
Fire("QUEST_REMOVED", 202)
restoredTargets = submittedRoutes[1] and Targets(submittedRoutes[1])
eq(restoredTargets and restoredTargets[1], 1444, "the re-armed entrance stays the target")
eq(restoredTargets and #restoredTargets, 1)
RP.Abort()
charStore.turnInRoute.route, journey = Deep(sawCopy), nil
local savedQuestLog = C_QuestLog
Stub({ IsInInstance = function() return true, "party" end,
    C_QuestLog = { IsQuestFlaggedCompleted = function(id) return id == 202 end, GetLogIndexForQuestID = function() return nil end } })
wipe(submittedRoutes)
RP.Restore()
eq(#submittedRoutes, 0, "a route that changed while away is not submitted inside the instance")
Stub({ C_QuestLog = savedQuestLog, IsInInstance = function() return false, "none" end })
Fire("PLAYER_ENTERING_WORLD")
restoredTargets = submittedRoutes[1] and Targets(submittedRoutes[1])
eq(#submittedRoutes, 1, "it is submitted on leaving")
eq(restoredTargets and restoredTargets[1], 1444, "and targets the re-armed entrance")
eq(restoredTargets and #restoredTargets, 1)
RP.Abort()
journey = nil
Stub({ IsInInstance = function() return false, "none" end })
RP.PlanSources({ "integration" }, { useShortestPath = true }, function() end)
RunUpdates()
ok(RP.UsingShortestPath() and journey ~= nil, "integration route owns a journey")
loading = true
local cancelsAtPause, clearsAtPause = actualCancels, arrowClears
Stub({ IsInInstance = function() return true, "party" end })
Fire("PLAYER_ENTERING_WORLD")
ok(PauseShown(), "a pending journey is paused too")
eq(arrowClears, clearsAtPause, "the pause leaves an arrow KLH did not set alone")
wipe(submittedRoutes)
loading = false
watcher()
eq(journey, nil, "a journey that loads inside the instance is cancelled")
eq(actualCancels, cancelsAtPause + 1)
eq(#submittedRoutes, 0, "and nothing is submitted inside")
Stub({ IsInInstance = function() return false, "none" end })
Fire("PLAYER_ENTERING_WORLD")
eq(#submittedRoutes, 1, "leaving submits the route once")
eq(RP.UsingShortestPath(), true)
RP.Abort()
journey = nil
RP.PlanSources({ "integration" }, { useShortestPath = true }, function() end)
RunUpdates()
loading = true
Stub({ IsInInstance = function() return true, "party" end })
Fire("PLAYER_ENTERING_WORLD")
Stub({ IsInInstance = function() return false, "none" end })
Fire("PLAYER_ENTERING_WORLD")
wipe(submittedRoutes)
loading = false
watcher()
ok(journey ~= nil and RP.UsingShortestPath(), "a journey that loads after leaving is kept")
eq(#submittedRoutes, 1, "and gets the route")
RP.Abort()
journey = nil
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

RP.RegisterSource("unknownmap", { collect = function()
    return {
        { name = "Lorekeeper Mykos", zone = "Zone", mapID = 234, x = 0.5, y = 0.5, quests = { "Libram" }, questIds = { 301 },
            entrance = { mapID = 1444, x = 0.6, y = 0.6, name = "Dire Maul entrance", instanceID = 429 } },
        { name = "Two", zone = "Zone", mapID = 1, x = 0.3, y = 0.3, quests = { "Two" }, questIds = { 302 } },
    }
end })
wipe(submittedRoutes)
playerMap = 1414
RP.PlanSources({ "unknownmap" }, { useShortestPath = true }, function() end)
RunUpdates()
playerMap = nil
local function Has(route, map)
    for _, stop in ipairs(route or {}) do if stop.map == map then return true end end
    return false
end
ok(Has(submittedRoutes[1], 1444), "Shortest Path first goes to the entrance")
ok(not Has(submittedRoutes[1], 234), "Shortest Path never gets the map the client lacks")
wipe(submittedRoutes)
Stub({ IsInInstance = function() return true, "party" end })
Fire("PLAYER_ENTERING_WORLD")
Stub({ IsInInstance = function() return false, "none" end })
Fire("PLAYER_ENTERING_WORLD")
ok(submittedRoutes[1] and not Has(submittedRoutes[1], 234) and Has(submittedRoutes[1], 1444), "leaving before the pickup targets the entrance again")
eq(#submittedRoutes[1], 2)
wipe(submittedRoutes)
Fire("QUEST_REMOVED", 302)
eq(#submittedRoutes, 1, "the unknown-map stop alone still has its entrance")
ok(Has(submittedRoutes[1], 1444) and not Has(submittedRoutes[1], 234)); eq(RP.UsingShortestPath(), true)
RP.Abort()
wipe(submittedRoutes)
playerMap = 1414
RP.PlanSources({ "unknownmap" }, { useShortestPath = true }, function() end)
RunUpdates()
playerMap = nil
eq(#submittedRoutes, 1, "Shortest Path route submitted")
local cancelsPaused = actualCancels
instanceID = 999
Stub({ IsInInstance = function() return true, "party" end })
Fire("PLAYER_ENTERING_WORLD")
eq(#submittedRoutes, 1, "pause submits nothing")
eq(actualCancels, cancelsPaused + 1, "pause stops the Shortest Path journey")
ok(RP.UsingShortestPath(), "the route stays in Shortest Path mode")
Stub({ IsInInstance = function() return false, "none" end })
Fire("PLAYER_ENTERING_WORLD")
eq(#submittedRoutes, 2, "resume submits the route once")
ok(Has(submittedRoutes[2], 1444), "and targets the entrance again")
instanceID = 429
RP.Abort()
Stub({ IsInInstance = function() return false, "none" end })
fakeMap.GetMapInfo = knownInfo
Stub({ C_Map = realMap })
ns.GetSettings = settingsBefore
RP.Abort()
actualCancels = cancelsBefore
hbd.GetWorldCoordinatesFromZone = savedWorld
eq(actualCancels, 1, "abort cancels real owned journey")
local submittedBase = #submittedRoutes
updates = {}
RP.PlanSources({ "integration" }, {}, function() error("cancelled integration completed") end)
RP.Abort()
RunUpdates()
eq(#submittedRoutes, submittedBase, "abort pending real ordering prevents submission")
updates = {}
local staleDone = false
RP.PlanSources({ "integration" }, {}, function() staleDone = true end)
Fire("QUEST_TURNED_IN", 101)
RunUpdates()
eq(#submittedRoutes, submittedBase, "quest event cancels stale pending SPF ordering")
eq(staleDone, false, "cancelled stale ordering does not install route")
local oldGet, oldChar, oldPrint = ns.GetSettings, ns.CharData, ns.Print
local actualProfile = { features = {} }
Stub({
    GetBuildInfo = function() return nil, nil, nil, 16001 end,
    CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end,
    LibStub = function(name) if name == "AceDB-3.0" then return { New = function() return { profile = actualProfile, char = charStore } end } end end,
})
addon("Core/Core.lua")
ns.Print = function() end
addon("Core/OptionsModel.lua")
addon("Features/TurnInRoute/TurnInRoute.lua")
local routeFeature = assert(ns.features.TurnInRoute)
local optionRoot = { type = "group", args = { route = { type = "group", name = "Route", args = routeFeature.options() } } }
local page = ns.OptionsModel.Page(optionRoot, "route")
local toggle = assert(find(page.controls, "key", "useShortestPath"))
eq(toggle.get(), true, "real profile defaults to SPF")
toggle.set(false)
eq(toggle.get(), false, "settings adapter records disabled SPF")
eq(ns.GetSettings("TurnInRoute").useShortestPath, false, "real profile retains false")
RP.Abort()
local countBefore = #submittedRoutes
local oldArrow = TomTom.SetCrazyArrow
TomTom.SetCrazyArrow = function(self, uid)
    oldArrow(self, uid)
    actualAPI.NavigateRoute("TomTom", { { map = uid[1], x = uid[2], y = uid[3] } })
end
ns.TurnInRoute.Plan({ "integration" })
TomTom.SetCrazyArrow = oldArrow
RunUpdates()
eq(#submittedRoutes, countBefore + 1, "SPF TomTom follower independently starts guidance")
eq(journey and journey.owner, "TomTom", "SPF follower owns the new journey")
eq(RP.UsingShortestPath(), false, "toggle then abort then route uses KLH")
RP.Abort()
ns.GetSettings, ns.CharData, ns.Print = oldGet, oldChar, oldPrint
ns.ShortestPath = nil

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
do
    local originalAddons = _G.C_AddOns
    local function Fresh()
        local isolated = { Print = ns.Print }
        assert(loadfile("Features/TurnInRoute/RouteWaypoints.lua"))("KLH", isolated)
        return isolated.RouteWaypoints
    end
    _G.C_AddOns = { IsAddOnLoaded = function() return false end, GetAddOnMetadata = function() return nil end }
    local noticeCount = #printed
    eq(Fresh().Has(), false, "Shortest Path shim is not TomTom integration")
    eq(#printed, noticeCount, "shim without installed TomTom does not prompt an update")
    _G.C_AddOns = nil
    eq(Fresh().Has(), false, "missing addon API disables integration")
    eq(#printed, noticeCount, "missing addon API does not prompt an update")
    _G.C_AddOns = { IsAddOnLoaded = function() return true end, GetAddOnMetadata = function() return nil end }
    eq(Fresh().Has(), false, "loaded TomTom with no version is unsupported")
    eq(#printed, noticeCount + 1, "loaded TomTom with no version prompts an update")
    ok(printed[#printed]:find("4.4.0", 1, true), "missing version notice gives the minimum version")
    _G.C_AddOns = originalAddons
end
local previousVersion = _G.C_AddOns.GetAddOnMetadata
_G.C_AddOns.GetAddOnMetadata = function() return "v4.3.0" end
local warnedBefore = #printed
eq(W.Has(), false, "old TomTom is not integrated")
ok(printed[#printed] and printed[#printed]:find("4.4.0", 1, true), "old TomTom prompts an update")
W.Has()
eq(#printed, warnedBefore + 1, "update notice is only printed once")
_G.C_AddOns.GetAddOnMetadata = function() return "v4.4.0-beta" end
eq(W.Has(), true, "documented first callback version is supported")
for _, version in ipairs({ "4.4.0-alpha", "4.4.0-bogus", "4.4.0-beta-garbage", "4.4.0bad" }) do
    _G.C_AddOns.GetAddOnMetadata = function() return version end
    eq(W.Has(), false, "unsupported version " .. version)
end
_G.C_AddOns.GetAddOnMetadata = function() return "4.4.1-release" end
local removeMethod = TomTom.RemoveWaypoint
TomTom.RemoveWaypoint = nil
eq(W.Has(), false, "missing required API disables integration")
TomTom.RemoveWaypoint = removeMethod
_G.C_AddOns.GetAddOnMetadata = previousVersion
local legacySets = 0
_G.TomTom = {
    AddWaypoint = function() end,
    IsValidWaypoint = function() return true end,
    SetCrazyArrow = function() legacySets = legacySets + 1 end,
}
eq(W.Has(), false, "missing callback disables route integration even on a new version")
W.PointAt(two)
eq(legacySets, 0, "unsupported TomTom does not receive route guidance")
eq(W.ArrowLeg(), nil, "unsupported guidance is not claimed")
_G.TomTom = oldTomTom
callbacks.ArrowTargetChanged, callbacks.WaypointRemoved, callbacks.WaypointsReloaded = {}, {}, {}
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
eq(entranceSteps, 1, "fallback re-plan keeps one entrance step")
eq(replanned.steps[#replanned.steps].passed, true, "fallback re-plan keeps the entrance passed")
eq(#replanned.transit, 0, "fallback re-plan does not add the passed entrance waypoint again")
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
RP.Restore()
eq(entries[1].leg.steps[1].passed, true, "restore inside the instance keeps it passed")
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
