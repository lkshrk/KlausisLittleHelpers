local charStore = {}
addon("Core/Core.lua"); addon("Core/Options.lua")
ns.IS_FOREVER = true
ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
local coreSettings = ns.GetSettings
ns.GetSettings = function(key) if key == "Guidance" then return { provider = "auto" } end if key == "TurnInRoute" then return {} end return coreSettings(key) end
ns.UI = { Defer = function(_, fn) fn() end }
for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
local feature
ns.RegisterFeature = function(spec) feature = spec end
addon("Features/TurnInRoute/TurnInRoute.lua")
local RP = ns.RoutePlanner

local timers, handlers, watched = {}, {}, {}
local function RunTimers()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
local frame = setmetatable({
    SetScript = function(self, name, fn) handlers[#handlers + 1] = fn end,
    RegisterEvent = function(self, event) watched[event] = true end,
}, { __index = function() return function() end end })
local function Fire(event, ...)
    for _, fn in ipairs(handlers) do pcall(fn, frame, event, ...) end
end

local bags, errors = {}, 0
local inLog = {}
local saved = {}
local function Stub(values)
    for k, v in pairs(values) do saved[k] = rawget(_G, k); _G[k] = v end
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
        IsQuestFlaggedCompleted = function() return true end,
        GetLogIndexForQuestID = function(id) return inLog[id] end,
        IsComplete = function() return false end,
        GetNumQuestLogEntries = function() return 0 end,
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
ns.RouteWindow.Create = function()
    return { Render = function() renders = renders + 1 end, SetTitle = function() end, Show = function() end, Hide = function() end,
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
local writData = ns.Data.Writs
ns.Data.Writs = nil
eq(ns.RouteSources.Get("writs").done(700), true, "no writ data: a writ stop is done")
ns.Data.Writs = writData

local function Point(kind, name, x, y)
    return { kind = kind, name = name, zone = "Zone", mapID = 1, x = x, y = y, wx = x * 1000, wy = y * 1000, instance = 0 }
end
local function Start(quests, keys)
    local route = {}
    for i, id in ipairs(quests) do
        local stop = Point("stop", "S" .. i, 0.1 * i, 0.1 * i)
        stop.quests, stop.questIds, stop.sourceKeys = { "Q" .. id }, { id }, { keys[i] }
        route[i] = { stop = stop, steps = {} }
    end
    local all = {}
    for _, key in ipairs(keys) do all[#all + 1] = key end
    ns.RouteState.SetMeta(all)
    RP.Start({ start = Point("start", "Start", 0, 0), route = route }, { waypoints = false })
end
local function Ids()
    local ids = {}
    for _, leg in ipairs(ns.RouteState.legs) do
        if not leg.done then for _, id in ipairs(leg.stop.questIds) do ids[#ids + 1] = id end end
    end
    return table.concat(ids, ",")
end

local alive = {}
RP.RegisterSource("repitems", { title = "Hand-ins", collect = function() return {} end, questLog = false,
    done = function(id) return not alive[id] end })
local bookStates = {}
RP.RegisterSource("books-all", { title = "Books", collect = function() return {} end, hidden = true,
    done = function(id) return bookStates[id] == "inBags" end })

alive[50] = true
Start({ 1, 50 }, { "quests", "repitems" })
inLog[1], inLog[50] = 1, nil
Fire("QUEST_TURNED_IN", 50)
eq(Ids(), "1,50", "a turn-in of a quest whose source is not log-driven does not remove at once")
RunTimers()
eq(Ids(), "1,50", "and the sweep keeps it while its source says not done")
alive[50] = nil
Fire("BAG_UPDATE_DELAYED")
RunTimers()
eq(Ids(), "1", "the sweep drops it once its source says done")
RP.Abort()

inLog[1], inLog[2], inLog[3] = 1, 2, 3
Start({ 1, 2, 3 }, { "quests", "quests", "quests" })
RunTimers()
inLog[2] = nil
Fire("QUEST_ACCEPTED"); Fire("BAG_UPDATE_DELAYED"); Fire("QUEST_REMOVED", 99)
eq(#timers, 1, "three events in one frame queue one sweep")
RunTimers()
eq(Ids(), "1,3", "and it drops the quest that left the log")
RP.Abort()
RunTimers()
Fire("BAG_UPDATE_DELAYED")
eq(#timers, 0, "no route, no sweep")

bags[7001], bags[7002], inLog[700] = 1, 1, nil
Start({ 700, 1 }, { "writs", "quests" })
ns.Data.Writs[1].questID = 700
eq(ns.RouteSources.Get("writs").done(700), false, "a writ in the bags is not done")
Fire("BAG_UPDATE_DELAYED")
RunTimers()
eq(Ids(), "700,1", "the sweep keeps a writ in the bags")
bags[7001] = 0
Fire("BAG_UPDATE_DELAYED")
RunTimers()
eq(Ids(), "1", "and drops it once the writ is gone and not on the quest")
inLog[700] = 1
eq(ns.RouteSources.Get("writs").done(700), false, "a writ quest in the log is not done")
RP.Abort()

inLog[700] = nil
local good = ns.RouteSources.Get("writs").count()
eq(good, 0, "writs count the stops they would add now")
bags[7001], bags[7002] = 1, 1
eq(ns.RouteSources.Get("writs").count(), 1)
local realWrits = ns.Data.Writs
ns.Data.Writs = nil
eq(ns.RouteSources.Get("writs").count(), nil, "no writ data, no count")
ns.Data.Writs = realWrits
eq(type(ns.RouteSources.Get("quests").count()), "number", "quests count without Questie")

RunTimers()
local function RestoreSaved(stops, keys)
    local legs = {}
    for i, stop in ipairs(stops) do
        local point = Point("stop", "R" .. i, 0.1 * i, 0.1 * i)
        for field, value in pairs(stop) do point[field] = value end
        legs[i] = { number = i, stop = point, steps = {} }
    end
    charStore.turnInRoute = { route = { start = Point("start", "Start", 0, 0), legs = legs, keys = keys } }
    RP.Restore()
end
inLog[1], inLog[2], inLog[3] = 1, nil, 3
bookStates = { [2] = "inBags" }
RestoreSaved({ { quests = { "A", "B", "C" }, questIds = { 1, 2, 3 }, sourceKeys = { "quests", "books-all", "quests" } } },
    { "quests", "books-all" })
eq(Ids(), "1,3", "restore judges each quest by its own source")
RP.Abort()

RestoreSaved({ { quests = { "A", "B" }, questIds = { 1, 2 }, sourceKeys = { "quests" } } }, { "quests", "books-all" })
eq(Ids(), "1", "a wrong-length sourceKeys counts as absent: with several keys every source must call a quest done")
RP.Abort()

bookStates = { [1] = "inBags" }
RestoreSaved({ { quests = { "A", "B" }, questIds = { 1, 2 } } }, { "books-all" })
eq(Ids(), "2", "an old save with one key takes that source")
RP.Abort()

alive[60] = true
RestoreSaved({ { quests = { "A" }, questIds = { 60 }, sourceKeys = { "repitems" } } }, { "repitems" })
eq(Ids(), "60", "a repitems stop whose source is not done survives restore")
RP.Abort()

ns.Data.Books = { zones = {}, list = {
    { quest = 1, item = 101, name = "Book A", spots = {} }, { quest = 2, item = 102, name = "Book B", spots = {} } } }
ns.RegisterSlashCommand = function() end
ns.Plain = ns.Plain or {}
addon("Features/Books/Logic.lua"); addon("Features/Books/Route.lua"); addon("Features/Books/Books.lua")
feature.enable()
inLog[1], inLog[2], bags[101], bags[102] = 1, nil, 0, 0
_G.C_QuestLog.IsQuestFlaggedCompleted = function() return false end
_G.C_QuestLog.GetLogIndexForQuestID = function(id) return inLog[id] end
Start({ 1, 2 }, { "quests", "books-all" })
eq(Ids(), "1,2", "a missing book stays on a mixed route")
eq(ns.Books.States()[2], "missing")
bags[102] = 1
Fire("BAG_UPDATE_DELAYED")
RunTimers()
eq(Ids(), "1", "a found book leaves a mixed route and the quest stays")
RP.Abort()


alive = {}
inLog[700], inLog[701], bags[7001], bags[7002] = nil, nil, 1, 1
Start({ 700, 1 }, { "writs", "quests" })
inLog[1] = 1
Fire("QUEST_TURNED_IN", 700)
eq(Ids(), "700,1", "a turn-in with a second writ of the quest in the bags keeps the stop")
bags[7001] = 0
Fire("QUEST_TURNED_IN", 700)
RunTimers()
eq(Ids(), "1", "and it leaves once no writ is left")
RP.Abort()

inLog[5], alive[5] = 1, nil
Start({ 5, 5 }, { "quests", "repitems" })
Fire("BAG_UPDATE_DELAYED")
RunTimers()
eq(Ids(), "5", "the same quest id under two sources leaves only the source that is done")
local kept
for _, leg in ipairs(ns.RouteState.legs) do if not leg.done then kept = leg.stop.sourceKeys[1] end end
eq(kept, "quests", "the live stop is the quests one")
RP.Abort()
Start({ 5, 5 }, { "quests", "repitems" })
alive[5], inLog[5] = true, nil
RP.StopDone(5, "repitems")
local liveKey
for _, leg in ipairs(ns.RouteState.legs) do if not leg.done then liveKey = leg.stop.sourceKeys[1] end end
eq(liveKey, "quests", "StopDone with a key removes that source's quest")
RP.Abort()
alive[5] = nil

_G.C_QuestLog.IsQuestFlaggedCompleted = function() return true end
bags[7001], inLog[700] = 1, nil
RestoreSaved({ { quests = { "W" }, questIds = { 700 } } }, { "quests", "writs" })
eq(Ids(), "700", "an unkeyed writ in the bags survives restore while one source says live")
Fire("BAG_UPDATE_DELAYED")
RunTimers()
eq(Ids(), "700", "and the sweep")
bags[7001] = 0
Fire("BAG_UPDATE_DELAYED")
RunTimers()
eq(Ids(), "", "an unkeyed quest every source calls done is swept")
RP.Abort()
RestoreSaved({ { quests = { "W" }, questIds = { 700 } } }, { "quests", "writs" })
eq(Ids(), "", "and dropped on restore")
RP.Abort()

bags[7001], bags[7002] = 1, 1
ns.Data.Writs = { { questID = 700, writID = 7001, itemID = 7002, name = "W", mapID = 1, x = 50, y = 50 },
    { questID = 701, writID = 7003, itemID = 7004, name = "W2", mapID = 1, x = 60, y = 60 } }
bags[7003], bags[7004] = 1, 1
Start({ 700, 701, 1 }, { "writs", "writs", "quests" })
bagReads = 0
Fire("BAG_UPDATE_DELAYED")
RunTimers()
eq(bagReads, 1, "a sweep reads the bags once")
bagReads = 0
ns.RouteSources.Get("writs").count()
eq(bagReads, 1, "and so does a count")
ns.RouteSources.Get("writs").done(700); ns.RouteSources.Get("writs").done(701)
eq(bagReads, 3, "outside a pass nothing is kept")
RP.Abort()
ns.Data.Writs = realWrits

inLog[11], inLog[12], inLog[13], inLog[1] = 1, 2, 3, 1
Start({ 11, 12, 13, 1 }, { "quests", "quests", "quests", "quests" })
inLog[11], inLog[12], inLog[13] = nil, nil, nil
local before = renders
Fire("BAG_UPDATE_DELAYED")
RunTimers()
eq(Ids(), "1", "three hits leave the live quest")
eq(renders - before, 1, "and redraw once")
RP.Abort()

RP.RegisterSource("boom", { title = "Boom", collect = function() return {} end, done = function() error("x") end })
Start({ 21 }, { "boom" })
errors = 0
Fire("BAG_UPDATE_DELAYED"); RunTimers()
Fire("BAG_UPDATE_DELAYED"); RunTimers()
Fire("BAG_UPDATE_DELAYED"); RunTimers()
eq(errors, 1, "a failing done is reported once per source")
eq(Ids(), "21", "and counts as not done")
RP.Abort()

_G.QuestieLoader = nil
for k, v in pairs(saved) do _G[k] = v end
