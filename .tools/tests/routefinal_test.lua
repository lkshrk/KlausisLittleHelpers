local charStore = {}
addon("Core/Core.lua"); addon("Core/Options.lua")
ns.IS_FOREVER = true
ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
local coreSettings = ns.GetSettings
ns.GetSettings = function(key) if key == "Guidance" then return { provider = "auto" } end return coreSettings(key) end
ns.UI = { Defer = function(_, fn) fn() end }
for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
local feature
ns.RegisterFeature = function(spec) feature = spec end
addon("Features/TurnInRoute/TurnInRoute.lua")
local RP = ns.RoutePlanner

local timers, handlers, watched = {}, {}, {}
local frame = setmetatable({
    SetScript = function(self, name, fn) handlers[#handlers + 1] = fn end,
    RegisterEvent = function(self, event) watched[event] = true end,
}, { __index = function() return function() end end })
local function Fire(event, ...)
    for _, fn in ipairs(handlers) do pcall(fn, frame, event, ...) end
end

local bags, errors, flagged, logEntries = {}, 0, {}, 0
local inLog = {}
local function Stub(values)
    for k, v in pairs(values) do _G[k] = v end
end
Stub({
    geterrorhandler = function() return function() errors = errors + 1 end end,
    TomTom = false, KLH_CharDB = {}, KLH = ns, IsInInstance = function() return false end,
    WorldMapFrame = { IsShown = function() return false end, ScrollContainer = {}, HookScript = function() end },
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    CreateFrame = function() return frame end,
    hooksecurefunc = function() end,
    CopyTable = function(t) local copy = {} for k, v in pairs(t) do copy[k] = v end return copy end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    C_QuestLog = {
        IsQuestFlaggedCompleted = function(id) return flagged[id] == true end,
        GetLogIndexForQuestID = function(id) return inLog[id] end,
        IsComplete = function() return false end,
        GetNumQuestLogEntries = function() return logEntries end,
        GetInfo = function() end,
    },
    C_Item = { GetItemCount = function(item) return bags[item] or 0 end, GetItemNameByID = function() return nil end },
    UnitLevel = function() return 60 end,
    GetUnitSpeed = function() return 0, 7 end,
    IsMounted = function() return false end,
    GetTime = function() return 100 end,
    GetBindLocation = function() return "Inn" end,
    C_Container = { GetItemCooldown = function() return 0, 0 end },
    C_SpellBook = { IsSpellKnown = function() return false end },
    UnitFactionGroup = function() return "Alliance" end,
    UnitOnTaxi = function() return false end,
    Enum = { UIMapType = { Continent = 2 }, FlightPathFaction = { Horde = 0, Alliance = 1, Neutral = 2 } },
    C_Map = {
        GetBestMapForUnit = function() return nil end,
        GetMapInfo = function(id) return { mapID = id, name = "Zone", mapType = 3, parentMapID = 0 } end,
    },
    C_TaxiMap = { GetTaxiNodesForMap = function() return {} end },
})
ns.Data.Writs = { { questID = 700, writID = 7001, itemID = 7002, name = "Writ", mapID = 1, x = 50, y = 50 } }
local bagReads = 0
ns.WritState = { BagCounts = function() bagReads = bagReads + 1; return bags end }
local hbd = {
    GetWorldCoordinatesFromZone = function(_, x, y, mapID) if mapID then return x * 1000, y * 1000, 0 end end,
    GetPlayerWorldPosition = function() return 0, 0, 0 end, GetAllMapIDs = function() return {} end,
    GetZoneCoordinatesFromWorld = function() end,
}
local renders = 0
local windowShown
ns.RouteWindow.Create = function()
    return { Render = function() renders = renders + 1 end, SetTitle = function() end, Show = function() windowShown = true end, Hide = function() end,
        IsShown = function() return false end }
end
ns.Print = function() end
ns.Transports = {}
local function Module(names)
    local m = {}
    for _, name in ipairs(names) do m[name] = function() end end
    return m
end
_G.QuestieLoader = { ImportModule = function(_, name)
    if name == "QuestieDB" then return Module({ "IsComplete", "GetQuest" }) end
    if name == "DistanceUtils" then return Module({ "GetNearestFinisherOrStarter" }) end
    if name == "ZoneDB" then return Module({ "GetUiMapIdByAreaId" }) end
    local m = Module({ "GetPlayerWorldPosition", "GetZoneCoordinatesFromWorld", "GetWorldCoordinatesFromZone", "GetAllMapIDs" })
    m.GetWorldCoordinatesFromZone, m.GetPlayerWorldPosition, m.GetAllMapIDs = hbd.GetWorldCoordinatesFromZone, hbd.GetPlayerWorldPosition, hbd.GetAllMapIDs
    return m
end }
_G.WorldMapFrame = { IsShown = function() return false end, ScrollContainer = {}, HookScript = function() end }
feature.enable()
eq(watched.QUEST_ACCEPTED and watched.BAG_UPDATE_DELAYED and watched.QUEST_TURNED_IN and watched.QUEST_REMOVED, true, "the sweep events are watched")
timers = {}

local function Point(kind, name, x, y)
    return { kind = kind, name = name, zone = "Zone", mapID = 1, x = x, y = y, wx = x * 1000, wy = y * 1000, instance = 0 }
end
ns.RouteTravel.Plan = function(stops)
    local plan = { count = 0, unknown = 0, routed = 0, unreachable = 0, route = {}, total = 0, start = Point("start", "Start", 0, 0) }
    for _, stop in ipairs(stops) do
        plan.count = plan.count + #stop.questIds
        for field, value in pairs(Point("stop", stop.name, stop.x, stop.y)) do stop[field] = value end
        plan.route[#plan.route + 1] = { stop = stop, steps = {}, time = 10 }
        plan.routed, plan.total = plan.routed + #stop.questIds, plan.total + 10
    end
    return plan
end

local function Stop(id, x)
    return { name = "S" .. id, mapID = 1, x = x or id / 1000, y = 0.2, quests = { "Q" .. id }, questIds = { id } }
end
local legs = ns.RouteState.legs
local function Ids()
    local ids = {}
    for _, leg in ipairs(legs) do
        if not leg.done then for k, id in ipairs(leg.stop.questIds) do ids[#ids + 1] = id .. (leg.stop.sourceKeys and leg.stop.sourceKeys[k] or "") end end
    end
    table.sort(ids)
    return table.concat(ids, ",")
end
local function Keys() return table.concat(ns.RouteState.Meta().keys or {}, ",") end

local sourceStops, missing = {}, {}
local function Source(key, extra)
    local spec = { title = key:upper() .. " title", collect = function() return sourceStops[key] or {}, missing[key] or 0 end, hidden = true,
        done = function() return false end }
    for field, value in pairs(extra or {}) do spec[field] = value end
    RP.RegisterSource(key, spec)
end

local printed = {}
ns.Print = function(msg) printed[#printed + 1] = msg end
local settings = { waypoints = "off" }
local guidanceSettings = ns.GetSettings
ns.GetSettings = function(key) if key == "TurnInRoute" then return settings end return guidanceSettings(key) end
local T = ns.TurnInRoute
local function Saved()
    return {
        start = Point("start", "Start", 0, 0), keys = { "quests" }, waypoints = false,
        legs = { { number = 1, steps = {}, stop = { kind = "stop", name = "S", zone = "Zone", mapID = 1, x = 0.5, y = 0.5, wx = 500, wy = 500,
            instance = 0, quests = { "Q55" }, questIds = { 55 }, sourceKeys = { "quests" } } } },
    }
end

-- Plan all plans quests, writs and the route's own keys
local giverStops = {}
local reason = "Rep givers are not loaded yet. Open the Reputation page, then add them again."
RP.RegisterSource("repgivers", { title = "Rep givers", order = 30, refresh = true, questLog = false, done = function() return false end,
    collect = function() if giverStops == false then return nil, reason end return giverStops, 0 end })
RP.RegisterSource("repitems", { title = "Rep hand-ins", order = 40, refresh = true, questLog = false, done = function() return false end,
    collect = function() return nil, "Rep hand-ins are not loaded yet. Open the Reputation page, then add them again." end })
giverStops = false
printed = {}
T.Plan(nil)
eq(#printed, 1, "one message"); eq(printed[1], "Nothing to turn in.", "Plan all names neither rep source: " .. tostring(printed[1]))
eq(Keys(), "", "and no route keys")
giverStops = { Stop(900) }
RP.AddSources({ "repgivers" })
eq(Ids(), "900repgivers", "the Route page adds the givers")
T.Plan(nil)
ok(Keys():find("repgivers", 1, true) and not Keys():find("repitems", 1, true), "Plan all keeps the route's key and adds no other rep source: " .. Keys())
giverStops = { Stop(901) }
T.Replan()
eq(Ids(), "901repgivers", "Replan replans the keys already in the route"); ok(not Keys():find("repitems", 1, true), Keys())
do
    local clock = 0
    _G.debugprofilestop = function() clock = clock + 3; return clock end
    ns.RouteSources.Queue(function() for _ = 1, 10 do ns.Async.Yield(true) end end)
    giverStops = { Stop(902) }
    T.Replan()
    local waited = Ids() == "901repgivers"
    for _ = 1, 100 do
        if #timers == 0 then break end
        local due = timers
        timers = {}
        for _, fn in ipairs(due) do fn() end
    end
    _G.debugprofilestop = nil
    ok(waited, "Replan waits for a plan that is running")
    eq(Ids(), "902repgivers", "and replans after it")
end
RP.Abort()

-- a source's ended callback runs when the route ends, not on a replacement
local ended, doneIds = 0, {}
RP.RegisterSource("endsrc", { title = "Ends", hidden = true, collect = function() return sourceStops.endsrc or {} end,
    done = function(id) return doneIds[id] == true end, ended = function() ended = ended + 1 end })
sourceStops.endsrc = { Stop(20) }
RP.PlanSources({ "endsrc" }, settings)
RP.PlanSources({ "endsrc" }, settings)
eq(ended, 0, "a replacement is not an end")
RP.Abort(); eq(ended, 1, "Stop ends it")
RP.PlanSources({ "endsrc" }, settings)
RP.SkipLeg(legs[1]); eq(ended, 2, "skipping the last stop ends it")
RP.PlanSources({ "endsrc" }, settings)
doneIds[20] = true
Fire("QUEST_TURNED_IN", 20); eq(#legs, 0, "the sweep emptied the route"); eq(ended, 3, "finishing ends it")
doneIds[20] = nil

-- slow login: an empty quest log does not drop a quest the log has not loaded yet
local store = ns.CharData("turnInRoute")
store.route = Saved(); logEntries = 0
RP.Restore()
eq(#legs, 1, "empty log, quest not flagged: the stop stays"); RP.Abort()
store.route = Saved(); flagged[55] = true
RP.Restore()
eq(#legs, 0, "empty log, quest flagged: the stop goes"); flagged[55] = nil
store.route = Saved(); logEntries = 3
RP.Restore()
eq(#legs, 0, "a loaded log without the quest drops it"); logEntries = 0

-- a not-loaded reason leaves the saved route alone
store.route = Saved()
RP.PlanSources({ "repitems" }, settings)
ok(store.route ~= nil, "a not-loaded add before the restore keeps the saved route")
store.route = nil

-- Carry keeps only the stops of sources that failed, not of ones just collected
RP.RegisterSource("freshsrc", { title = "Fresh", hidden = true, refresh = true, count = function() return nil end, done = function() return false end,
    collect = function() return sourceStops.freshsrc end })
sourceStops.freshsrc = { Stop(300) }
RP.PlanSources({ "freshsrc" }, settings)
sourceStops.freshsrc = { Stop(301) }
RP.PlanSources({ "freshsrc" }, settings, nil, nil, { carry = true })
eq(Ids(), "301freshsrc", "a source that collected fine is not carried"); RP.Abort()

-- wording
Source("t2", { noun = { "t2", "t2s" } }); Source("t3", { noun = { "t3", "t3s" } })
sourceStops.t2, sourceStops.t3 = { Stop(401) }, { Stop(402) }
eq(RP.PlanSources({ "t2" }, settings):match("^Route to 1 %w+"), "Route to 1 t2", "one source keeps its noun"); RP.Abort()
ok(RP.PlanSources({ "t2", "t3" }, settings):find("^Route to 2 stops, "), "more than one source counts stops"); RP.Abort()
Source("off1", { hidden = true }); sourceStops.off1 = { Stop(410) }
ns.RouteMix.SetEnabled("off1", false)
ok(RP.PlanSources({ "t2", "off1" }, settings):find(" Switched off: OFF1 title%.$"), "a switched-off source reads Switched off"); RP.Abort()
ns.RouteMix.SetEnabled("off1", true)
local kept = "Rep givers are not loaded yet; their stops stay."
RP.RegisterSource("later", { title = "Later", hidden = true, refresh = true, done = function() return false end,
    collect = function() if sourceStops.laterDown then return nil, "Not loaded. Add them again.", kept end return { Stop(420) } end })
RP.PlanSources({ "later" }, settings)
sourceStops.laterDown = true
ok(RP.PlanSources({ "later" }, settings, nil, nil, { carry = true }):find(kept, 1, true), "a refresh says the stops stay")
ok(RP.PlanSources({ "later" }, settings):find("Add them again.", 1, true), "an add says to add them again")
RP.Abort()

-- counts are the stops a plan would add now
bags[7001], bags[7002] = 1, 1
local writs = ns.RouteMix.Count("writs")
eq(writs, 1, "a ready writ counts")
RP.PlanSources({ "writs" }, settings)
eq(ns.RouteMix.Count("writs"), 0, "a routed writ no longer counts"); RP.Abort()
eq(ns.RouteMix.Count("writs"), 1, "and counts again after the route ends")

-- an empty plan leaves the strip hidden and prints once
Source("emptysrc"); sourceStops.emptysrc = {}
local rendersBefore = renders
windowShown, printed = false, {}
RP.PlanSources({ "emptysrc" }, settings, ns.Print)
eq(renders, rendersBefore, "an empty plan draws nothing"); eq(windowShown, false, "the strip stays hidden")
eq(#printed, 1, "and prints once"); eq(printed[1], "Nothing to turn in.")

-- a ready quest on the route no longer counts either
local realInfo, realComplete = C_QuestLog.GetInfo, C_QuestLog.IsComplete
logEntries = 1
rawset(C_QuestLog, "GetInfo", function() return { questID = 55, title = "Q55", isHeader = false } end)
rawset(C_QuestLog, "IsComplete", function() return true end)
eq(ns.RouteMix.Count("quests"), 1, "a ready quest counts")
legs[1] = { stop = { questIds = { 55 }, sourceKeys = { "quests" } } }
eq(ns.RouteMix.Count("quests"), 0, "a ready quest already on the route does not")
legs[1] = nil
rawset(C_QuestLog, "GetInfo", realInfo); rawset(C_QuestLog, "IsComplete", realComplete); logEntries = 0

-- a restore that keeps no stop ends the route
ended = 0
store.route = Saved(); flagged[55] = true
RP.Restore()
eq(#legs, 0, "every saved quest done: no legs"); eq(ended, 1, "and the sources are told the route ended"); flagged[55] = nil
store.route = nil

-- an add naming a key already on the route says the stops stay when it is not loaded
sourceStops.laterDown = nil
RP.PlanSources({ "later" }, settings)
sourceStops.laterDown = true
local addMessage
RP.AddSources({ "later" }, function(message) addMessage = message end)
ok(addMessage and addMessage:find(kept, 1, true), "an add of a routed, unloaded source says its stops stay: " .. tostring(addMessage))
RP.Abort(); sourceStops.laterDown = nil

-- a switched-off source keeps its routed stops while an add recollects after a cut
Source("offkeep"); Source("newer")
sourceStops.offkeep, sourceStops.newer = { Stop(430) }, { Stop(431) }
RP.PlanSources({ "offkeep" }, settings)
ns.RouteMix.SetEnabled("offkeep", false)
ns.RouteMix.SetLeftOut(1)
RP.AddSources({ "newer" })
ok(Ids():find("430offkeep", 1, true), "the off source keeps its stop: " .. Ids()); ok(Ids():find("431newer", 1, true), "and the new one is added")
ns.RouteMix.SetEnabled("offkeep", true); RP.Abort()
