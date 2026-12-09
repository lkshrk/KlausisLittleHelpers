local charStore = {}
local savedGetSettings, savedPrint, savedRegister = ns.GetSettings, ns.Print, ns.RegisterFeature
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

local touched = {}
local function Stub(values)
    for k, v in pairs(values) do
        if touched[k] == nil then touched[k] = { rawget(_G, k) } end
        _G[k] = v
    end
end

local frames, errors = {}, {}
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

local valid, registry, callbacks = {}, {}, {}
local arrow, clearError, adds = nil, false, 0
local function TomTomFire(event, ...) for _, fn in ipairs(callbacks[event] or {}) do fn(event, ...) end end
local TomTomStub = {
    waypoints = registry,
    AddWaypoint = function(_, mapID, x, y, o)
        adds = adds + 1
        local uid = { mapID, x, y, title = o.title, from = o.from }
        valid[uid] = true
        registry[mapID] = registry[mapID] or {}
        registry[mapID][tostring(o.title) .. x] = uid
        TomTomFire("WaypointAdded", uid)
        if o.crazy then arrow = uid; TomTomFire("ArrowTargetChanged", uid) end
        return uid
    end,
    RemoveWaypoint = function(_, uid)
        if not valid[uid] then return end
        valid[uid] = nil
        registry[uid[1]][tostring(uid.title) .. uid[2]] = nil
        if arrow == uid then arrow = nil; TomTomFire("ArrowTargetChanged", nil) end
        TomTomFire("WaypointRemoved", uid)
    end,
    IsValidWaypoint = function(_, uid) return valid[uid] == true end,
    DefaultCallbacks = function() return { distance = {} } end,
    SetCrazyArrow = function(_, uid) arrow = uid; TomTomFire("ArrowTargetChanged", uid) end,
    ClearCrazyArrowPoint = function()
        if clearError then error("clear failed") end
        if arrow then arrow = nil; TomTomFire("ArrowTargetChanged", nil) end
    end,
    IsCrazyArrowEmpty = function() return arrow == nil end,
    RegisterCallback = function(_, event, fn) callbacks[event] = callbacks[event] or {}; table.insert(callbacks[event], fn) end,
}
local function Marks()
    local n = 0
    for uid in pairs(valid) do if uid.from == "KlausisLittleHelpers" then n = n + 1 end end
    return n
end

local loaded = { TomTom = true, EllesmereUIQoL = false }
local user, sets, clears = nil, 0, 0
local inInstance = false
Stub({
    TomTom = TomTomStub, KLH_CharDB = {}, ShortestPathForever = nil,
    C_AddOns = { IsAddOnLoaded = function(name) return loaded[name] == true end,
        GetAddOnMetadata = function() return "v4.5.0-release" end },
    geterrorhandler = function() return function(e) errors[#errors + 1] = e end end,
    LibStub = function() return nil end,
    WorldMapFrame = { IsShown = function() return false end },
    C_Timer = { After = function() end },
    CreateFrame = NewFrame,
    hooksecurefunc = function() end,
    CopyTable = function(t) local copy = {} for k, v in pairs(t) do copy[k] = v end return copy end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    C_QuestLog = { IsQuestFlaggedCompleted = function() return false end, GetLogIndexForQuestID = function() return nil end },
    GetUnitSpeed = function() return 0, 7 end,
    IsMounted = function() return false end,
    IsInInstance = function() return inInstance, inInstance and "party" or "none" end,
    GetInstanceInfo = function() end,
    UnitOnTaxi = function() return false end,
    GetTime = function() return 100 end,
    UnitFactionGroup = function() return "Alliance" end,
    InCombatLockdown = function() return combat end,
    Enum = { UIMapType = { Continent = 2 } },
    OpenWorldMap = function() end,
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

for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
local feature
ns.RegisterFeature = function(spec) feature = spec end
addon("Features/Guidance/Guidance.lua")
local RP, W, Wp = ns.RoutePlanner, ns.RouteWaypoints, ns.Waypoints

local guidance, route = { provider = "tomtom" }, { autoFly = true }
ns.GetSettings = function(key) if key == "Guidance" then return guidance end return route end
ns.Print = function() end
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
feature.enable()
local routeFrame = FrameFor("QUEST_TURNED_IN")
local function Fire(event, ...) routeFrame.OnEvent(routeFrame, event, ...) end

local reguides = 0
local realReguide = W.Reguide
ok(realReguide ~= nil, "W.Reguide exists")
W.Reguide = function(...) reguides = reguides + 1; return realReguide(...) end

local function Switch(key)
    guidance.provider = key
    Wp.ProviderChanged()
end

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
        { stop = Stop("Bo", 0.6, { 2 }), steps = {} },
    } }
end
local function At(point, mapID, x)
    return point ~= nil and point.uiMapID == mapID and point.position.x == x
end
local function ArrowAt(mapID, x)
    return arrow ~= nil and arrow[1] == mapID and arrow[2] == x
end

eq(Wp.Provider().key, "tomtom", "TomTom is chosen")
RP.Start(BoatPlan(), { waypoints = "add" })
local leg1 = entries[1].leg
eq(Marks(), 3, "TomTom marks the dock and both stops")
ok(ArrowAt(1, 0.2), "the TomTom arrow points at the dock")
local foreignMark = TomTomStub:AddWaypoint(9, 0.9, 0.9, { title = "Other", from = "Other" })

Switch("game")
eq(reguides, 1, "a provider change moves the route once")
eq(Marks(), 0, "every KLH mark is removed from TomTom")
ok(valid[foreignMark], "a TomTom mark KLH did not add stays")
eq(arrow, nil, "the TomTom arrow is cleared")
eq(sets, 1, "exactly one user waypoint is set")
ok(At(user, 1, 0.2), "at leg 1's next point")
eq(W.ArrowLeg(), leg1, "leg 1 is the arrow leg")
eq(leg1.provider, ns.GameProvider, "leg 1 remembers the game provider")
eq(#leg1.transit, 0, "no transit handles left"); eq(leg1.uid, nil, "no stop handle left")
eq(charStore.turnInRoute.route.waypoints, true, "the saved route still wants marks")

local gameFrame = FrameFor("NAVIGATION_DESTINATION_REACHED")
gameFrame.OnEvent(gameFrame, "NAVIGATION_DESTINATION_REACHED", true)
eq(leg1.steps[2].passed, true, "the dock arrival passes the boat")
ok(At(user, 2, 0.5), "and shows the stop")
local foreign = UiMapPoint.CreateFromCoordinates(5, 0.9, 0.9)
C_Map.SetUserWaypoint(foreign)
gameFrame.OnEvent(gameFrame, "USER_WAYPOINT_UPDATED")
eq(W.ArrowLeg(), nil, "a foreign waypoint replaced the route's target")
local clearsBefore = clears
Switch("tomtom")
eq(Marks(), 2, "switching back marks each unpassed transit and stop: leg 1's stop and leg 2's stop")
eq(clears, clearsBefore, "the foreign user waypoint is not cleared")
eq(user, foreign, "and stays")
ok(arrow ~= nil and arrow == leg1.uid, "the TomTom arrow follows leg 1's stop")
eq(W.ArrowLeg(), leg1)
eq(leg1.provider.key, "tomtom")

reguides = 0
local setsBefore = sets
guidance = { provider = "game" }
feature.onReset()
eq(reguides, 1, "a profile reset moves the route once")
eq(Marks(), 0, "and removes the TomTom marks")
eq(sets, setsBefore + 1, "one user waypoint is set")
ok(At(user, 2, 0.5), "at leg 1's stop")
feature.onReset()
eq(reguides, 1, "a reset that keeps the provider moves nothing")
RP.Abort()
eq(user, nil, "stopping the route clears its waypoint")

RP.Start(BoatPlan(), { waypoints = "add" })
leg1 = entries[1].leg
ok(At(user, 1, 0.2), "the game waypoint shows the dock")
loaded.EllesmereUIQoL = true
setsBefore, clearsBefore = sets, clears
local shown = user
Switch("ellesmereui")
eq(Wp.Provider().key, "ellesmereui")
eq(sets, setsBefore, "game to EllesmereUI sets no new waypoint")
eq(clears, clearsBefore, "and clears none")
eq(user, shown, "the one user waypoint stays")
eq(W.ArrowLeg(), leg1, "leg 1 stays the arrow leg")
eq(leg1.provider.key, "ellesmereui", "and moves to EllesmereUI")
gameFrame.OnEvent(gameFrame, "NAVIGATION_DESTINATION_REACHED", true)
eq(leg1.steps[2].passed, true, "the arrival still passes the boat")
eq(sets, setsBefore + 1, "and shows the stop once")
ok(At(user, 2, 0.5))
setsBefore, clearsBefore = sets, clears
Switch("game")
eq(sets, setsBefore, "EllesmereUI to game sets no new waypoint")
eq(clears, clearsBefore, "and clears none")
eq(leg1.provider, ns.GameProvider)
eq(W.ArrowLeg(), leg1)
C_Map.SetUserWaypoint(foreign)
gameFrame.OnEvent(gameFrame, "USER_WAYPOINT_UPDATED")
eq(W.ArrowLeg(), nil, "a foreign waypoint replaced the route's target")
setsBefore = sets
Switch("ellesmereui")
eq(sets, setsBefore + 1, "after a switch the route shows its target again")
ok(At(user, 2, 0.5))
eq(W.ArrowLeg(), leg1)
RP.Abort()
loaded.EllesmereUIQoL = false

Switch("tomtom")
RP.Start(BoatPlan(), { waypoints = "add" })
eq(Marks(), 3)
inInstance = true
Fire("PLAYER_ENTERING_WORLD")
eq(arrow, nil, "a paused route has no arrow")
setsBefore = sets
Switch("game")
eq(Marks(), 0, "a switch while paused removes the TomTom marks")
eq(sets, setsBefore, "but shows nothing")
eq(user, nil)
inInstance = false
Fire("PLAYER_ENTERING_WORLD")
eq(sets, setsBefore + 1, "leaving the instance shows the target on the new provider")
ok(At(user, 1, 0.2))
inInstance = true
Fire("PLAYER_ENTERING_WORLD")
eq(user, nil, "pausing clears the game waypoint")
setsBefore = sets
Switch("tomtom")
eq(Marks(), 3, "a switch to TomTom while paused marks the route")
eq(arrow, nil, "but sets no arrow")
eq(sets, setsBefore)
inInstance = false
Fire("PLAYER_ENTERING_WORLD")
ok(ArrowAt(1, 0.2), "leaving points the TomTom arrow at the dock")
RP.Abort()

RP.Start(BoatPlan(), { waypoints = "add" })
combat = true
setsBefore = sets
Switch("game")
eq(Marks(), 0, "in combat the TomTom marks are removed at once")
eq(sets, setsBefore, "and nothing is set in combat")
loaded.EllesmereUIQoL = true
Switch("ellesmereui")
eq(sets, setsBefore, "still nothing in combat")
EndCombat()
eq(sets, setsBefore + 1, "after combat exactly one waypoint is set")
ok(At(user, 1, 0.2))
eq(entries[1].leg.provider.key, "ellesmereui", "on the provider chosen last")
eq(W.ArrowLeg(), entries[1].leg)
combat = true
clearsBefore, setsBefore = clears, sets
Switch("tomtom")
eq(clears, clearsBefore + 1, "a switch to TomTom in combat clears the route's game waypoint")
eq(user, nil)
eq(Marks(), 3, "and marks the route on TomTom")
EndCombat()
eq(sets, setsBefore, "nothing is left to set after combat")
eq(user, nil)
loaded.EllesmereUIQoL = false
RP.Abort()

RP.Start(BoatPlan(), { waypoints = "add" })
clearError = true
local errorsBefore = #errors
Switch("game")
clearError = false
eq(#errors, errorsBefore + 1, "a failing old provider is reported, not raised")
eq(Marks(), 0, "its marks are still removed")
ok(At(user, 1, 0.2), "and the new provider shows the target")
RP.Abort()

Switch("game")
RP.Start(BoatPlan(), { waypoints = "add" })
ok(At(user, 1, 0.2), "the game waypoint shows the dock")
combat = true
setsBefore = sets
winOpts.onArrow(entries[2].leg)
winOpts.onArrow(entries[2].leg)
gameFrame.OnEvent(gameFrame, "NAVIGATION_DESTINATION_REACHED", true)
eq(sets, setsBefore, "clicks and an arrival in combat set nothing")
Switch("tomtom")
eq(user, nil, "a switch to TomTom clears the shown game waypoint despite the pending show")
EndCombat()
eq(sets, setsBefore, "and nothing is set after combat")
eq(user, nil, "the old user waypoint stays gone")
ok(arrow ~= nil, "the TomTom arrow guides the route")
RP.Abort()

Switch("game")
RP.Start(BoatPlan(), { waypoints = "add" })
TomTomStub:SetCrazyArrow(foreignMark)
Switch("tomtom")
eq(arrow, foreignMark, "a foreign TomTom arrow survives a switch to TomTom")
eq(W.ArrowLeg(), nil, "and the route does not claim it")
eq(Marks(), 3, "the route is still marked")
winOpts.onArrow(entries[1].leg)
ok(ArrowAt(1, 0.2), "clicking a stop takes the arrow")
RP.Abort()

local addsBefore = adds
setsBefore = sets
reguides = 0
Switch("tomtom")
Switch("game")
Switch("tomtom")
eq(reguides, 0, "with no route nothing is moved")
eq(adds, addsBefore, "nothing is added to TomTom")
eq(sets, setsBefore, "and no user waypoint is set")

loaded.TomTom = false
Switch("auto")
eq(Wp.Provider().key, "game", "Automatic resolves to the game waypoint without TomTom")
RP.Start(BoatPlan(), { waypoints = "add" })
local saved = charStore.turnInRoute.route
eq(saved.waypoints, true, "a route on the game waypoint still wants marks")
RP.Abort()
charStore.turnInRoute.route = saved
RP.Restore()
ok(At(user, 1, 0.2), "the restored route shows on the game waypoint")
eq(Marks(), 0)
loaded.TomTom = true
local loader = FrameFor("ADDON_LOADED")
ok(loader ~= nil, "the Waypoints feature notices addons loading")
loader.OnEvent(loader, "ADDON_LOADED", "TomTom")
eq(Wp.Provider().key, "tomtom", "Automatic resolves to TomTom once it loads")
eq(Marks(), 3, "the restored route moves to TomTom")
ok(ArrowAt(1, 0.2), "with the arrow at the dock")
eq(user, nil, "and nothing left on the game waypoint")
RP.Abort()

ns.GetSettings, ns.Print, ns.RegisterFeature = savedGetSettings, savedPrint, savedRegister
for k, s in pairs(touched) do _G[k] = s[1] end
