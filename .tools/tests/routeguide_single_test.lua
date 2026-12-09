local charStore = {}
local savedGetSettings, savedPrint = ns.GetSettings, ns.Print
ns.IS_FOREVER = true
ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
local combat, deferQueue, deferOrder = false, {}, {}
ns.UI = { Defer = function(key, fn)
    if not combat then deferQueue[key] = nil; fn(); return end
    if deferQueue[key] == nil then deferOrder[#deferOrder + 1] = key end
    deferQueue[key] = fn
end }
local function EndCombat()
    combat = false
    local order = deferOrder
    deferOrder = {}
    for _, key in ipairs(order) do
        local fn = deferQueue[key]
        deferQueue[key] = nil
        if fn then fn() end
    end
end
for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
local RP, W = ns.RoutePlanner, ns.RouteWaypoints

local touched = {}
local function Stub(values)
    for k, v in pairs(values) do
        if touched[k] == nil then touched[k] = { rawget(_G, k) } end
        _G[k] = v
    end
end

local frames, hooks, timers = {}, {}, {}
local function RunTimers()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
local function NewFrame()
    local f = { events = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetScript(name, fn) self[name] = fn end
    frames[#frames + 1] = f
    return setmetatable(f, { __index = function() return function() end end })
end
local function FrameFor(event)
    for _, f in ipairs(frames) do if f.events[event] then return f end end
end

local user, sets, clears = nil, 0, 0
local inInstance, onTaxi = false, false
local flown, printed = {}, {}
local taxiNodes = {}
Stub({
    TomTom = nil, KLH_CharDB = {}, ShortestPathForever = nil,
    C_AddOns = { IsAddOnLoaded = function() return false end, GetAddOnMetadata = function() return nil end },
    LibStub = function() return nil end,
    WorldMapFrame = { IsShown = function() return false end },
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    CreateFrame = NewFrame,
    hooksecurefunc = function(name, fn) hooks[name] = fn end,
    CopyTable = function(t) local copy = {} for k, v in pairs(t) do copy[k] = v end return copy end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    C_QuestLog = { IsQuestFlaggedCompleted = function() return false end, GetLogIndexForQuestID = function() return nil end },
    GetUnitSpeed = function() return 0, 7 end,
    IsMounted = function() return false end,
    IsInInstance = function() return inInstance, inInstance and "party" or "none" end,
    GetInstanceInfo = function() end,
    UnitOnTaxi = function() return onTaxi end,
    GetTime = function() return 100 end,
    UnitFactionGroup = function() return "Alliance" end,
    InCombatLockdown = function() return combat end,
    IsShiftKeyDown = function() return false end,
    Enum = { UIMapType = { Continent = 2 }, FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 } },
    GetTaxiMapID = function() return 1414 end,
    TakeTaxiNode = function(slot) flown[#flown + 1] = slot; if hooks.TakeTaxiNode then hooks.TakeTaxiNode(slot) end end,
    GetNumRoutes = function() return 0 end,
    OpenWorldMap = function() end,
    C_TaxiMap = { GetAllTaxiNodes = function() return taxiNodes end, GetTaxiNodesForMap = function() return {} end },
    C_Map = {
        GetBestMapForUnit = function() return 1414 end,
        GetMapInfo = function(id) return { mapID = id, name = "Zone", mapType = 3, parentMapID = 1414 } end,
        CanSetUserWaypointOnMap = function() return true end,
        SetUserWaypoint = function(p) user = p; sets = sets + 1 end,
        GetUserWaypoint = function() return user end,
        HasUserWaypoint = function() return user ~= nil end,
        ClearUserWaypoint = function() user = nil; clears = clears + 1 end,
    },
    UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = { x = x, y = y } } end },
    C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end, IsSuperTrackingUserWaypoint = function() return true end },
})
local guidance, route = { provider = "auto" }, { autoFly = true }
ns.GetSettings = function(key) if key == "Guidance" then return guidance end return route end
ns.Print = function(msg) printed[#printed + 1] = msg end
local hbd = {
    GetWorldCoordinatesFromZone = function(_, x, y) return x * 1000, y * 1000, 0 end,
    GetPlayerWorldPosition = function() return 0, 0, 0 end,
    GetAllMapIDs = function() return {} end,
    GetZoneCoordinatesFromWorld = function() end,
}
local entries, winOpts = {}, nil
ns.RouteWindow.Create = function(o)
    winOpts = o
    return { Render = function(_, v) entries = v.blocks end, SetTitle = function() end, Show = function() end,
        Hide = function() end, IsShown = function() return true end }
end
RP.Init({ hbd = hbd, onRefresh = function() end })
local routeFrame = FrameFor("QUEST_TURNED_IN")
local function Fire(event, ...) routeFrame.OnEvent(routeFrame, event, ...) end

local function Point(kind, name, mapID, x, y)
    return { kind = kind, name = name, zone = "Zone", mapID = mapID, x = x, y = y, wx = x * 1000, wy = y * 1000, instance = 0 }
end
local function Stop(name, x, ids)
    local stop = Point("stop", name, 2, x, x)
    stop.questIds, stop.quests = ids, {}
    for i, id in ipairs(ids) do stop.quests[i] = "Q" .. id end
    return stop
end
local function BoatPlan()
    local dock = Point("dock", "Menethil", 1, 0.2, 0.2)
    return { start = Point("start", "Start", 1, 0.1, 0.1), route = {
        { stop = Stop("Nia", 0.5, { 1 }), steps = {
            { kind = "ground", from = Point("start", "Start", 1, 0.1, 0.1), to = dock },
            { kind = "boat", from = dock, to = Point("dock", "Theramore", 2, 0.3, 0.3) },
        } },
        { stop = Stop("Bo", 0.6, { 2, 3 }), steps = {} },
    } }
end
local function At(point, mapID, x)
    return point ~= nil and point.uiMapID == mapID and point.position.x == x
end

local shows = {}
local function Record(spec)
    local show = spec.show
    spec.show = function(point, title, opts)
        shows[#shows + 1] = { point = point, title = title, opts = opts or {} }
        return show(point, title, opts)
    end
end
Record(ns.GameProvider)

eq(W.Guided(), true, "the game waypoint guides the route")
eq(W.Marks(), false, "but marks nothing")
RP.Start(BoatPlan(), { waypoints = "add" })
local leg1, leg2 = entries[1].leg, entries[2].leg
ok(At(user, 1, 0.2), "the route shows the dock first")
eq(sets, 1, "and sets no other waypoint")
eq(#leg1.transit, 0, "no transit marks"); eq(leg1.uid, nil, "no stop mark")
eq(leg1.provider, ns.GameProvider, "the leg remembers its provider")
eq(W.ArrowLeg(), leg1, "the shown leg is the arrow leg")
eq(shows[1].opts.keepOnArrival, nil, "a transit point clears on arrival")

local gameFrame = FrameFor("NAVIGATION_DESTINATION_REACHED")
ok(gameFrame, "the game provider is watched")
gameFrame.OnEvent(gameFrame, "NAVIGATION_DESTINATION_REACHED", true)
eq(leg1.steps[2].passed, true, "arriving at the dock passes the boat step")
eq(leg1.steps[2].taken, nil, "and takes nothing")
ok(At(user, 2, 0.5), "then the stop is shown")
eq(shows[#shows].opts.keepOnArrival, true, "the stop is kept on arrival")
eq(charStore.turnInRoute.route.legs[1].steps[2].passed, true, "the saved route keeps the boat passed")
gameFrame.OnEvent(gameFrame, "USER_WAYPOINT_UPDATED")

local before = #shows
gameFrame.OnEvent(gameFrame, "NAVIGATION_DESTINATION_REACHED", true)
eq(#entries, 2, "arriving at the stop keeps the leg")
eq(#shows, before, "and shows nothing new")
eq(W.ArrowLeg(), leg1, "the leg stays the arrow leg")
Fire("QUEST_TURNED_IN", 2)
eq(#shows, before, "a refresh after arrival does not show the stop again")
ns.Waypoints.Show({ mapID = 7, x = 0.4, y = 0.4 }, "Rep NPC", { deferKey = "KLH_Test" })
ok(At(user, 7, 0.4), "a Mark on the map click replaces the reached stop")
eq(W.ArrowLeg(), nil, "the reached stop is no arrow target once its waypoint is gone")
winOpts.onArrow(leg1)
ok(At(user, 2, 0.5), "clicking the reached stop shows it again")
eq(W.ArrowLeg(), leg1)

Fire("QUEST_TURNED_IN", 1)
eq(#entries, 1, "turning in the stop drops the leg")
ok(At(user, 2, 0.6), "and shows leg 2")
eq(W.ArrowLeg(), leg2)

local foreign = UiMapPoint.CreateFromCoordinates(5, 0.9, 0.9)
C_Map.SetUserWaypoint(foreign)
gameFrame.OnEvent(gameFrame, "USER_WAYPOINT_UPDATED")
eq(W.ArrowLeg(), nil, "a foreign waypoint replaces the route's target")
local setsBefore = sets
leg2.stop.questIds[#leg2.stop.questIds + 1] = 4
leg2.stop.quests[#leg2.stop.quests + 1] = "Q4"
Fire("QUEST_TURNED_IN", 4)
eq(sets, setsBefore, "the next refresh does not fight over the waypoint")
eq(user, foreign, "the foreign waypoint stays")
W.FollowArrow(nil)
W.FollowArrow(leg2)
eq(sets, setsBefore, "a refresh with no arrow target keeps the target external")
winOpts.onArrow(leg2)
ok(At(user, 2, 0.6), "clicking the stop takes the waypoint back")
eq(W.ArrowLeg(), leg2)

ns.Waypoints.Show({ mapID = 7, x = 0.4, y = 0.4 }, "Rep NPC", { deferKey = "KLH_Test" })
ok(At(user, 7, 0.4), "a Mark on the map click wins the one waypoint")
eq(W.ArrowLeg(), nil, "and the route treats its target as replaced")
setsBefore = sets
leg2.stop.questIds[#leg2.stop.questIds + 1] = 5
leg2.stop.quests[#leg2.stop.quests + 1] = "Q5"
Fire("QUEST_TURNED_IN", 5)
eq(sets, setsBefore, "no fight over the waypoint on refresh")
ok(At(user, 7, 0.4))
winOpts.onArrow(leg2)
ok(At(user, 2, 0.6), "clicking the stop takes it back again")
eq(W.ArrowLeg(), leg2)

local clearsBefore = clears
inInstance = true
Fire("PLAYER_ENTERING_WORLD")
eq(clears, clearsBefore + 1, "entering an instance clears the waypoint")
eq(user, nil)
eq(W.ArrowLeg(), nil, "a paused route has no arrow leg")
inInstance = false
Fire("PLAYER_ENTERING_WORLD")
ok(At(user, 2, 0.6), "leaving shows the current point again")
RP.Abort()
eq(user, nil, "stopping the route clears its waypoint")

RP.Start(BoatPlan(), {})
leg1 = entries[1].leg
combat = true
setsBefore = sets
gameFrame.OnEvent(gameFrame, "NAVIGATION_DESTINATION_REACHED", true)
eq(leg1.steps[2].passed, true, "an arrival in combat passes the step")
eq(sets, setsBefore, "but sets no waypoint in combat")
eq(W.ArrowLeg(), leg1, "the pending point keeps its leg")
EndCombat()
eq(sets, setsBefore + 1, "after combat the next point is set once")
ok(At(user, 2, 0.5))
RP.Abort()
RP.Start(BoatPlan(), {})
leg2 = entries[2].leg
combat = true
setsBefore = sets
gameFrame.OnEvent(gameFrame, "NAVIGATION_DESTINATION_REACHED", true)
winOpts.onArrow(leg2)
eq(sets, setsBefore, "nothing is set in combat")
EndCombat()
eq(sets, setsBefore + 1, "after combat only the last target is set")
ok(At(user, 2, 0.6), "the clicked stop")
eq(W.ArrowLeg(), leg2)
RP.Abort()

local function GameEvent(event, ...) gameFrame.OnEvent(gameFrame, event, ...) end
RP.Start(BoatPlan(), {})
leg1 = entries[1].leg
ok(At(user, 1, 0.2), "the dock is shown")
C_Map.ClearUserWaypoint()
GameEvent("USER_WAYPOINT_UPDATED")
eq(W.ArrowLeg(), leg1, "a clear with no foreign waypoint waits for an arrival in the same frame")
GameEvent("NAVIGATION_DESTINATION_REACHED", true)
eq(leg1.steps[2].passed, true, "an arrival after the clear passes the boat step")
ok(At(user, 2, 0.5), "and shows the stop")
RunTimers()
ok(At(user, 2, 0.5), "the cleared dock waypoint's release changes nothing")
eq(W.ArrowLeg(), leg1)
before = #shows
C_Map.ClearUserWaypoint()
GameEvent("USER_WAYPOINT_UPDATED")
GameEvent("NAVIGATION_DESTINATION_REACHED", true)
RunTimers()
eq(#entries, 2, "a stop reached after its clear keeps the leg")
Fire("QUEST_TURNED_IN", 2)
eq(#shows, before, "and is not shown again on refresh")
eq(user, nil, "nothing takes the cleared waypoint's place")
RP.Abort()

RP.Start(BoatPlan(), {})
leg1 = entries[1].leg
GameEvent("NAVIGATION_DESTINATION_REACHED", true)
GameEvent("USER_WAYPOINT_UPDATED")
RunTimers()
eq(leg1.steps[2].passed, true, "an arrival before the clear passes the boat step")
ok(At(user, 2, 0.5), "and the stop stays shown")
eq(W.ArrowLeg(), leg1)
before = #shows
GameEvent("NAVIGATION_DESTINATION_REACHED", true)
C_Map.ClearUserWaypoint()
GameEvent("USER_WAYPOINT_UPDATED")
RunTimers()
eq(#entries, 2, "a stop reached before its clear keeps the leg")
Fire("QUEST_TURNED_IN", 2)
eq(#shows, before, "and is not shown again on refresh")
RP.Abort()

local function Flight(from, to, fx, tx, hops)
    return { kind = "flight", from = Point("taxi", from, 1, fx, fx), to = Point("taxi", to, 2, tx, tx), hops = hops }
end
local function FlightPlan()
    return { start = Point("start", "Start", 1, 0.1, 0.1), route = {
        { stop = Stop("Far", 0.7, { 11 }), steps = { Flight("N10", "N20", 0.11, 0.21, { 10, 20 }) } },
        { stop = Stop("Farther", 0.8, { 12 }), steps = { Flight("N10", "N30", 0.12, 0.31, { 10, 30 }) } },
    } }
end
taxiNodes = {
    { slotIndex = 1, nodeID = 10, name = "N10", state = 0 },
    { slotIndex = 2, nodeID = 20, name = "N20", state = 1 },
    { slotIndex = 3, nodeID = 30, name = "N30", state = 1 },
}
RP.Start(FlightPlan(), {})
ok(At(user, 1, 0.11), "the first flight master is shown")
winOpts.onArrow(entries[2].leg)
ok(At(user, 1, 0.12), "a click shows leg 2's flight master")
eq(W.ArrowLeg(), entries[2].leg, "the clicked leg is the arrow leg")
Fire("TAXIMAP_OPENED")
eq(flown[#flown], 3, "auto-fly takes the arrowed leg's flight")
onTaxi = true
Fire("PLAYER_CONTROL_LOST"); RunTimers()
onTaxi = false
local picked = entries[2].leg
eq(picked.steps[1].taken, true, "the takeoff takes the shown flight")
eq(picked.steps[1].passed, true)
eq(entries[1].leg.steps[1].taken, nil, "not the first leg's")
ok(At(user, 2, 0.8), "then the stop is shown")
RP.Abort()

local OWNER = "KlausisLittleHelpers"
local stop = nil
local navs, cancels, observers, subs, attempts = {}, 0, {}, {}, 0
local refuse, ended, loading = false, {}, false
local api = {
    version = 2,
    Navigate = function(_, map, x, y, title)
        attempts = attempts + 1
        if refuse then return false end
        navs[#navs + 1] = { map = map, x = x, title = title }; stop = 1; return true
    end,
    Cancel = function(owner) if owner ~= OWNER or not stop then return false end; cancels = cancels + 1; stop = nil; return true end,
    CurrentStop = function(owner)
        if owner ~= OWNER then return nil, "none" end
        return stop, stop and nil or (loading and "loading" or "none")
    end,
    Ended = function() return ended[1], ended[2] end,
    Subscribe = function(fn) subs[#subs + 1] = fn; return function() end end,
    ObserveStops = function(_, fn) observers[#observers + 1] = fn; return function() end end,
}
Stub({ ShortestPathForever = { API = api } })
Record(ns.ShortestPathProvider)
local function Arrive() for _, fn in ipairs(observers) do fn("arrived", 1, {}, {}) end end
eq(ns.Waypoints.Provider(), ns.ShortestPathProvider, "Shortest Path resolves first")
user, shows = nil, {}
RP.Start(BoatPlan(), {})
leg1 = entries[1].leg
eq(#navs, 1, "one journey"); eq(navs[1].map, 1, "to the dock"); eq(navs[1].x, 0.2)
eq(user, nil, "no game waypoint")
eq(leg1.provider, ns.ShortestPathProvider)
Arrive()
eq(leg1.steps[2].passed, true, "arriving at the dock passes the boat step")
eq(#navs, 2, "then the stop"); eq(navs[2].x, 0.5)
eq(shows[#shows].opts.keepOnArrival, true, "kept on arrival")
inInstance = true
Fire("PLAYER_ENTERING_WORLD")
eq(cancels, 1, "entering an instance cancels the journey")
inInstance = false
Fire("PLAYER_ENTERING_WORLD")
eq(#navs, 3, "leaving navigates again"); eq(navs[3].x, 0.5)
Arrive()
eq(#entries, 2, "arriving at the stop keeps the leg")
eq(#navs, 3, "and navigates nowhere new")
eq(W.ArrowLeg(), nil, "an ended journey is no arrow target")
Fire("QUEST_TURNED_IN", 2)
eq(#navs, 3, "a refresh after arrival does not navigate again")
winOpts.onArrow(leg1)
eq(#navs, 4, "clicking the reached stop navigates again"); eq(navs[4].x, 0.5)
eq(W.ArrowLeg(), leg1)
Fire("QUEST_TURNED_IN", 1)
eq(cancels, 2, "turning in cancels the stop's journey")
eq(#navs, 5, "and navigates to leg 2"); eq(navs[5].x, 0.6)
RP.Abort()
eq(cancels, 3, "stopping the route cancels its journey")

local function AddQuest(leg, id)
    leg.stop.questIds[#leg.stop.questIds + 1] = id
    leg.stop.quests[#leg.stop.quests + 1] = "Q" .. id
end
refuse, attempts = true, 0
RP.Start(BoatPlan(), {})
leg1, leg2 = entries[1].leg, entries[2].leg
eq(attempts, 1, "a refused journey is tried once")
refuse = false
AddQuest(leg2, 6); Fire("QUEST_TURNED_IN", 6)
AddQuest(leg2, 7); Fire("QUEST_TURNED_IN", 7)
eq(attempts, 1, "a refresh does not retry the refused target")
winOpts.onArrow(leg1)
eq(attempts, 2, "clicking the leg retries it")
eq(navs[#navs].x, 0.2, "and reaches the dock")
refuse = true
Arrive()
eq(leg1.steps[2].passed, true)
eq(attempts, 3, "the next step is tried once")
AddQuest(leg2, 8); Fire("QUEST_TURNED_IN", 8)
eq(attempts, 3, "and not again on refresh")
refuse = false
Fire("QUEST_TURNED_IN", 1)
eq(attempts, 4, "the next leg is tried")
eq(navs[#navs].x, 0.6, "and reaches its stop")
RP.Abort()
refuse = true
RP.Start(BoatPlan(), {})
RP.Abort()
refuse = false
local tries = attempts
RP.Start(BoatPlan(), {})
eq(attempts, tries + 1, "a new route tries its first target again")
eq(navs[#navs].x, 0.2)
RP.Abort()

local function TwoTransits()
    local dock, master = Point("dock", "Menethil", 1, 0.2, 0.2), Point("taxi", "N10", 2, 0.35, 0.35)
    return { start = Point("start", "Start", 1, 0.1, 0.1), route = {
        { stop = Stop("Nia", 0.5, { 21 }), steps = {
            { kind = "boat", from = dock, to = Point("dock", "Theramore", 2, 0.3, 0.3) },
            { kind = "flight", from = master, to = Point("taxi", "N20", 2, 0.45, 0.45), hops = { 10, 20 } },
        } },
    } }
end
RP.Start(TwoTransits(), {})
leg1 = entries[1].leg
local navsBefore = #navs
Arrive()
eq(leg1.steps[1].passed, true, "the dock arrival passes the boat")
eq(#navs, navsBefore + 1, "and navigates to the flight master"); eq(navs[#navs].x, 0.35)
ended[1], ended[2] = "arrived", 100
for _, fn in ipairs(subs) do fn() end
eq(leg1.steps[2].passed, nil, "the previous journey's end in the same frame does not pass the flight")
eq(W.ArrowLeg(), leg1, "the flight master stays the target")
ended[1], ended[2] = nil, nil
RP.Abort()

local function FreshSession(stale)
    addon("Core/Guidance/ShortestPath.lua")
    charStore.turnInRoute = {}
    stop, cancels = stale, 0
end
FreshSession(1)
local navsBefore2 = #navs
ns.Waypoints.Show({ mapID = 7, x = 0.4, y = 0.4 }, "Rep NPC", { deferKey = "KLH_Test" })
eq(#navs, navsBefore2 + 1, "a Mark on the map click before restore navigates")
RP.Restore()
eq(cancels, 0, "restore does not cancel the click's journey")
eq(stop, 1, "one owned journey remains"); eq(navs[#navs].x, 0.4, "the click's")
eq(RP.Active(), false)
FreshSession(nil)
loading = true
navsBefore2 = #navs
ns.Waypoints.Show({ mapID = 7, x = 0.45, y = 0.4 }, "Rep NPC", { deferKey = "KLH_Test" })
RP.Restore()
loading = false
for _, fn in ipairs(subs) do fn() end
eq(cancels, 0, "nor when the stale journey was still loading")
eq(#navs, navsBefore2 + 1, "one journey was sent"); eq(navs[#navs].x, 0.45)
FreshSession(1)
RP.Restore()
eq(cancels, 1, "without a click the stale journey is cancelled once")
FreshSession(nil)
loading = true
RP.Restore()
loading, stop = false, 1
for _, fn in ipairs(subs) do fn() end
eq(cancels, 1, "a stale journey still loading is cancelled once it is known")

ns.GetSettings, ns.Print = savedGetSettings, savedPrint
for k, saved in pairs(touched) do _G[k] = saved[1] end
