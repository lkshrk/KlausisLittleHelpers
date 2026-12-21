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

local timers = {}
local frame = setmetatable({}, { __index = function() return function() end end })

local bags, errors = {}, 0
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
ns.Data.Writs = {}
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
timers = {}

addon("Core/Plain.lua"); addon("Core/Reputation.lua")
addon("Features/RepTracker/RepTrackerTurnIns.lua")
addon("Features/Books/Logic.lua"); addon("Features/Books/Route.lua")

local Mix, Src = ns.RouteMix, ns.RouteSources
local function RunTimers() local list = timers; timers = {}; for _, fn in ipairs(list) do fn() end end
local function Names(rows)
    local set = {}
    for _, row in ipairs(rows or {}) do set[row.name] = true end
    return set
end

local COMPLETE = { [11] = true, [12] = true, [13] = true }
local LOG = {
    { questID = 11, title = "Salt of the Earth" },
    { isHeader = true, title = "Elwynn Forest" },
    { questID = 12, title = "Quest B" },
    { questID = 13, title = "Quest C" },
    { questID = 14, title = "Quest D" },
}
_G.C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
_G.C_QuestLog.GetInfo = function(i) return LOG[i] end
_G.C_QuestLog.IsComplete = function(id) return COMPLETE[id] == true end
ns.Data.Writs = { { questID = 700, writID = 7001, itemID = 7002, name = "Thick Leather", npc = "Writ Master", mapID = 1, x = 50, y = 50 } }
bags[7001], bags[7002] = 1, 1

ns.Data.Books = {
    continents = { [1414] = "Kalimdor" }, zones = { [20] = { name = "Winterspring", continent = 1414 } },
    list = { { quest = 31, item = 301, name = "Book A", spots = { { mapID = 20, x = 0.2, y = 0.2 } } },
        { quest = 32, item = 302, name = "Book B", spots = { { mapID = 99, x = 0.9, y = 0.9 } } } },
}
local B = ns.Books
B.Continent = function() return 1414 end
B.States = function() return { [31] = "missing", [32] = "missing" } end
B.MapKnown = function() return true end
B.RegisterRoutes()

local R = { MapPoint = function(npc) return npc, npc.name end, HintFor = function() end, QuestName = function(id) return "Quest " .. id end }
ns.RepFinder = R
addon("Features/RepFinder/Givers.lua"); addon("Features/RepFinder/State.lua"); addon("Features/RepFinder/RouteGivers.lua")
R.RegisterRoutes()
R.index = {}
R.window = { model = { loading = false, byId = { [576] = {} } } }
R.GiverStops = function()
    return { { name = "Elder", mapID = 1, x = 0.3, y = 0.3, quests = { "A", "B" }, questIds = { 9001, 9002 } } }, 0
end
ns.CharData("repFinder").routeFactions = { [576] = true }

local hasIndex, built = true, false
local turnIns = {}
for i, quest in ipairs({ 7001, 7002, 7003 }) do turnIns[i] = { quests = { quest }, items = { { 100 + i, 10 } }, rep = 10 } end
ns.RepTrackerItems = {
    Built = function() return built end, Failed = function() return false end, TurnIns = function(id) return built and id == 576 and turnIns or nil end,
    BuildNow = function() built = hasIndex; return built end,
}
ns.RepTrackerEvents = {
    FactionData = function(id) if id == 576 then return { currentStanding = 3000 } end end,
    Store = function() return { observed = {} } end,
}
ns.Data.RepFactions = { { id = 576, name = "Timbermaw Hold" } }
ns.RepQuests = { HandIn = function() return { name = "Grumnus", mapID = 1, x = 0.4, y = 0.5 } end, HasIndex = function() return hasIndex end }
ns.Hub = { Refresh = function() end }
for item = 101, 103 do bags[item] = 25 end
addon("Features/RepTracker/RepTrackerRoute.lua")
ns.RepTrackerRoute.Register()
Mix.Count("repitems"); RunTimers()

eq(Src.Preview("quests", 3)[1].name, "Salt of the Earth", "the quest title")
eq(#Src.Preview("quests", 3), 3, "capped at the limit")
eq(#Src.Preview("quests", 9), 3, "only complete quests")
eq(Src.Preview("quests", 9)[1].detail, "Quest log", "a quest above every header")
eq(Src.Preview("quests", 9)[2].detail, "Elwynn Forest", "the log's zone header")
eq(Src.Preview("writs", 5)[1].detail, "Writ: Thick Leather")
eq(Src.Preview("writs", 5)[1].name, "Writ Master")
eq(Src.Preview("repgivers", 5)[1].detail, "2 quests")
eq(Src.Preview("repgivers", 5)[1].name, "Elder")
eq(Src.Preview("repitems", 5)[1].detail, "3 hand-ins")
eq(Src.Preview("repitems", 5)[1].name, "Grumnus")
eq(Src.Preview("books-here", 5)[1].detail, "Winterspring")
eq(Src.Preview("books-here", 5)[1].name, "Book A")
eq(Src.Preview("books-all", 5)[1].detail, "Winterspring")

R.index = nil
eq(Src.Preview("repgivers", 5), nil, "givers without the index are unknown")
R.index = {}
built = false; ns.RepTrackerRoute.Reset()
eq(Src.Preview("repitems", 5), nil, "hand-ins not prepared are unknown")
eq(#timers, 0, "and a preview schedules no build")
built = true; Mix.Count("repitems"); RunTimers()

Mix.SetEnabled("writs", false); eq(Src.Preview("writs", 5), nil, "an off source previews nothing")
Mix.SetEnabled("writs", true)
eq(Src.Preview("nope", 5), nil)
RP.RegisterSource("plain", { title = "Plain", collect = function() return {} end })
eq(Src.Preview("plain", 5), nil, "a source without preview")

local seen = errors
RP.RegisterSource("boom", { title = "Boom", collect = function() return {} end, preview = function() error("x") end })
eq(Src.Preview("boom", 5), nil); eq(errors - seen, 1, "a failing preview is reported once"); Src.Preview("boom", 5); eq(errors - seen, 1)

local function PlanOf(titles)
    local plan = { start = { kind = "start", name = "Start", zone = "Zone", mapID = 1, x = 0, y = 0, wx = 0, wy = 0, instance = 0 }, route = {} }
    for i, title in ipairs(titles) do
        local id
        for _, entry in ipairs(LOG) do if entry.title == title then id = entry.questID end end
        plan.route[i] = { stop = {
            kind = "stop", name = "NPC " .. i, zone = "Zone", mapID = 1, x = i / 10, y = 0.2, wx = i * 100, wy = 200, instance = 0,
            quests = { title }, questIds = { id }, sourceKeys = { "quests" },
        }, steps = {}, time = 10 }
    end
    plan.count, plan.routed, plan.total, plan.unknown, plan.unreachable = #titles, #titles, 10 * #titles, 0, 0
    return plan
end
RP.Start(PlanOf({ "Salt of the Earth" }), { waypoints = false })
ok(not Names(Src.Preview("quests", 9))["Salt of the Earth"], "routed stops are left out")
ok(Names(Src.Preview("quests", 9))["Quest B"], "and the rest stay")
RP.Abort()

local KEYS = { "quests", "writs", "repgivers", "repitems", "books-here", "books-all" }
local function Route(key, ids)
    local plan = PlanOf({})
    plan.route[1] = { stop = {
        kind = "stop", name = "Routed", zone = "Zone", mapID = 1, x = 0.5, y = 0.5, wx = 500, wy = 500, instance = 0,
        quests = {}, questIds = ids, sourceKeys = {},
    }, steps = {}, time = 10 }
    for i, id in ipairs(ids) do plan.route[1].stop.quests[i], plan.route[1].stop.sourceKeys[i] = "Q" .. id, key end
    plan.count, plan.routed, plan.total, plan.unknown, plan.unreachable = #ids, #ids, 10, 0, 0
    RP.Start(plan, { waypoints = false })
end
local function Agree(label)
    for _, key in ipairs(KEYS) do
        local rows = Src.Preview(key, nil)
        eq(rows and #rows, Mix.Count(key), label .. ": " .. key .. " count is the stops its preview lists")
        eq(#Src.Get(key).preview(nil), Mix.Count(key), label .. ": " .. key .. " preview(nil) is safe")
    end
end
Agree("fresh")
eq(Mix.Count("repitems"), 1, "three hand-ins at one place are one stop")
eq(Mix.Count("books-all"), 2)
eq(Src.Preview("books-all", 5)[2].detail, "Unknown zone", "a book whose zone is unknown")

Route("repitems", { 7001 })
eq(Src.Preview("repitems", 5)[1].detail, "2 hand-ins", "a routed hand-in is not counted in the detail")
Agree("partly routed")
RP.Abort()
Route("repitems", { 7001, 7002, 7003 })
eq(Mix.Count("repitems"), 0, "every hand-in routed, no stop left")
eq(#Src.Preview("repitems", 5), 0)
RP.Abort()

ns.CharData("repFinder").routeFactions = { [576] = true }
Route("repgivers", { 9001 })
eq(Src.Preview("repgivers", 5)[1].detail, "1 quest", "a routed giver quest is not counted in the detail")
Agree("givers partly routed")
RP.Abort()
