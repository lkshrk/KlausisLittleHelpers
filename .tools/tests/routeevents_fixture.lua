charStore = {}
savedGetSettings = ns.GetSettings
ns.IS_FOREVER = true
ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
ns.UI = { Defer = function(_, fn) fn() end }
for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
RP = ns.RoutePlanner

touched = {}
function Stub(values)
    for k, v in pairs(values) do
        if touched[k] == nil then touched[k] = { rawget(_G, k) } end
        _G[k] = v
    end
end

scripts, hooks, timers = {}, {}, {}
watchedEvents = {}
frame = setmetatable({ SetScript = function(_, name, fn) scripts[name] = fn end, RegisterEvent = function(_, e) watchedEvents[e] = true end },
    { __index = function() return function() end end })
function RunTimers()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end

valid, nextUid, arrows, callbacks = {}, 0, {}, {}
throwNext = false
registry = { [1] = {} }
arrowClears, arrowLog = 0, {}
clearError, closestAfterClear = false, nil
currentArrow, refuseArrow, reentrantTarget = nil, false, nil
function TargetChanged(uid)
    currentArrow = uid
    if reentrantTarget and uid ~= reentrantTarget then
        local replacement = reentrantTarget
        reentrantTarget = nil
        TargetChanged(replacement)
    end
    for _, fn in ipairs(callbacks.ArrowTargetChanged or {}) do fn("ArrowTargetChanged", uid) end
end
TomTom = {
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

player = { wx = 0, wy = 0 }
now, onTaxi, mounted, runSpeed = 100, false, false, 7
faction = { [10] = 2, [20] = 2 }
printed = {}
ns.UI = ns.UI or {}
deferred, inCombat, combatQueue = {}, false, {}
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
hbd = {
    GetWorldCoordinatesFromZone = function(_, x, y, mapID) if mapID then return x * 1000, y * 1000, 0 end end,
    GetPlayerWorldPosition = function() return player.wx, player.wy, 0 end,
    GetAllMapIDs = function() return {} end,
    GetZoneCoordinatesFromWorld = function() end,
}
entries, view, shown, winOpts = {}, nil, false, nil
ns.RouteWindow.Create = function(o) winOpts = o; return { Render = function(_, v) view = v; entries = v.blocks end, SetTitle = function() end, Show = function() shown = true end, Hide = function() shown = false end, IsShown = function() return shown end } end
ns.Print = function(msg) printed[#printed + 1] = msg end
ns.Transports = {}
ns.TaxiPaths = { [10] = { [20] = { 9980, 0, {} } } }
currentArrow = { title = "existing external" }
RP.Init({ hbd = hbd, onRefresh = function() end })
timers = {}
function Fire(event, ...) scripts.OnEvent(frame, event, ...) end
function Point(kind, name, x, y)
    return { kind = kind, name = name, zone = "Zone", mapID = 1, x = x, y = y, wx = x * 1000, wy = y * 1000, instance = 0 }
end
function Leg(name, x, ids)
    local stop = Point("stop", name, x, 0)
    stop.questIds, stop.quests = ids, {}
    for i, id in ipairs(ids) do stop.quests[i] = "Q" .. id end
    return {
        stop = stop,
        steps = { { kind = "flight", from = Point("taxi", "A", 0.01, 0), to = Point("taxi", "B", 9.99, 0), hops = { 10, 20 } } },
    }
end
function TwoLegs()
    return { start = Point("start", "Start", 0, 0), route = { Leg("Nia", 9.5, { 1 }), Leg("Bo", 9.7, { 2, 3 }) } }
end

activeSettings = { waypoints = "replace" }
ns.GetSettings = function() return activeSettings end
function Said(text)
    for _, line in ipairs(printed) do if line:find(text, 1, true) then return true end end
    return false
end
function PauseShown()
    return view.banner == "Paused until you leave the instance"
end

function DireMaul(id)
    RP.Abort()
    local dm = Leg("Lorekeeper Lydros", 5, { 77 })
    dm.steps = {}
    dm.stop.mapID = 234
    dm.stop.entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance", instanceID = id }
    local count = RP.Start({ start = Point("start", "Start", 0, 0), route = { dm } }, { waypoints = "add" })
    return entries[1].leg, count
end

function Cleanup()
    ns.GetSettings = savedGetSettings
    for k, saved in pairs(touched) do _G[k] = saved[1] end
end
