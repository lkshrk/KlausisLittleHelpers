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

local settings = { waypoints = "off" }
local guidanceSettings = ns.GetSettings
ns.GetSettings = function(key) if key == "TurnInRoute" then return settings end return guidanceSettings(key) end
local completed = {}
local REASON = "Rep givers are not loaded yet. Open the Reputation page, then add them again."
local function Fails(fn) local stops, reason = fn(); return stops == nil and reason == REASON end
rawset(C_QuestLog, "IsQuestFlaggedCompleted", function(id) return completed[id] == true end)
addon("Features/RepFinder/Givers.lua"); addon("Features/RepFinder/State.lua"); addon("Features/RepFinder/Map.lua"); addon("Features/RepFinder/MapMarks.lua"); addon("Features/RepFinder/RouteGivers.lua")
local R = ns.RepFinder
local Src, Mix = ns.RouteSources, ns.RouteMix
R.RegisterRoutes()
local source = Src.Get("repgivers")
ok(source, "the source is registered")

local legs = ns.RouteState.legs
local function Ids()
    local ids = {}
    for _, leg in ipairs(legs) do
        if not leg.done then for k, id in ipairs(leg.stop.questIds) do ids[#ids + 1] = id .. (leg.stop.sourceKeys and leg.stop.sourceKeys[k] or "") end end
    end
    table.sort(ids)
    return table.concat(ids, ",")
end
local function Npc(name, x, y) return { name = name, mapID = 1, x = x, y = y } end
local fm = { faction = { id = 529 }, groups = { zones = { { quests = {
    { id = 10, name = "Ten", level = 20, canStart = true, giver = Npc("Ann", 0.1, 0.1) },
    { id = 11, name = "Eleven", level = 21, canStart = true, giver = Npc("Bob", 0.2, 0.2) },
    { id = 12, name = "Twelve", canStart = true, giver = { name = "Nowhere", zone = "Other" } },
} } }, repeatable = {}, later = {} } }
local mapTargets = R.MarkTargets(fm)
eq(#mapTargets, 2, "MarkTargets keeps its result"); eq(mapTargets[1].title, "Ann")
local stops, unlocated = R.GiverStops(fm)
eq(#stops, 2); eq(unlocated, 1); eq(stops[1].questIds[1], 10); eq(stops[1].quests[1], "Ten"); eq(stops[1].levels[1], 20)

R.window = { model = { loading = false, byId = { [529] = fm } } }
local store = ns.CharData("repFinder")
store.routeFactions, store.routedGivers = { [529] = true }, {}
local collected, unknown = source.collect()
eq(#collected, 2, "two located givers"); eq(unknown, 1, "one unlocated")
table.sort(collected, function(a, b) return a.questIds[1] < b.questIds[1] end)
eq(collected[1].questIds[1], 10); eq(collected[2].questIds[1], 11)

inLog[10] = nil; completed[10] = nil
eq(source.done(10), false)
inLog[10] = 1; eq(source.done(10), true, "in the log"); inLog[10] = nil
completed[10] = true; eq(source.done(10), true, "completed"); completed[10] = nil

eq(source.count(), nil, "no count without the index")
R.index = {}
eq(source.count(), 2, "the stops it would add now")
local zoneQuests = fm.groups.zones[1].quests
zoneQuests[#zoneQuests + 1] = { id = 13, name = "Thirteen", level = 22, canStart = true, giver = Npc("Ann", 0.1, 0.1) }
eq(source.count(), 2, "count is the stops it would add, not their quests")
zoneQuests[#zoneQuests] = nil
store.routeFactions, store.routedGivers = {}, {}
eq(source.count(), 0, "no routed faction")

local added = {}
local realAdd = RP.AddSources
RP.AddSources = function(keys, done) added[#added + 1] = table.concat(keys, ","); return realAdd(keys, done) end
R.AddFactionToRoute(529)
RP.AddSources = realAdd
eq(store.routeFactions[529], true); eq(added[1], "repgivers")
eq(R.RouteFactions()[1], 529)
eq(Ids(), "10repgivers,11repgivers", "the route holds both givers")
eq(store.routedGivers[10], 529); eq(store.routedGivers[11], 529); eq(store.routedGivers[12], nil)
eq(source.count(), 0, "stops already on the route no longer count")
R.RemoveFactionFromRoute(529)
eq(Ids(), "", "removing the faction removes its quests"); eq(store.routeFactions[529], nil); eq(next(store.routedGivers), nil)
RP.Abort()

store.routeFactions, store.routedGivers = { [529] = true, [530] = true }, { [10] = 529, [11] = 529 }
R.window = { model = { loading = false, byId = { [529] = fm, [530] = { faction = { id = 530 }, groups = fm.groups } } } }
R.outdated = true
R.RemoveFactionFromRoute(529)
eq(store.routedGivers[10], 530, "an outdated model still keeps a quest another chosen faction offers")
R.outdated = false
R.window = { model = { loading = false, byId = { [529] = fm } } }

store.routeFactions[529] = true
R.window.model.byId[529] = { faction = { id = 529 }, groups = { zones = {}, repeatable = {}, later = {} } }
source.collect()
eq(store.routeFactions[529], nil, "a faction with no giver left is unchosen")
store.routeFactions[529] = true
R.window = nil; R.index = nil
ok(Fails(source.collect), "no model and no index: cannot read")
eq(store.routeFactions[529], true)

local function SeedRoute(keys, stop)
    stop.kind, stop.zone, stop.wx, stop.wy, stop.instance = "stop", "Zone", stop.x * 1000, stop.y * 1000, 0
    ns.RouteState.SetMeta(keys)
    RP.Start({ start = { kind = "start", name = "Start", wx = 0, wy = 0, instance = 0 }, route = { { stop = stop, steps = {}, time = 10 } } }, { waypoints = false })
end
SeedRoute({ "repgivers" }, { name = "Ann", mapID = 1, x = 0.1, y = 0.1, quests = { "Ten" }, questIds = { 10 }, sourceKeys = { "repgivers" } })
RP.RefreshRoute()
eq(Ids(), "10repgivers", "refresh carries unloaded givers")

local calls = { ensure = 0, index = 0, build = 0 }
ns.RepQuests = { Ensure = function() calls.ensure = calls.ensure + 1 end }
R.StartIndex = function() calls.index = calls.index + 1 end
R.BuildModel = function() calls.build = calls.build + 1; return { loading = false, byId = {} } end
local function Total() return calls.ensure + calls.index + calls.build end
R.BuildModel(); eq(Total(), 1, "the spy sees a build"); calls.build = 0
RP.Restore(); RP.SweepDone(); source.count(); Mix.Count("repgivers"); source.done(10)
eq(Total(), 0, "no index work at login")
RP.Abort()

local function Real(...)
    local byId = {}
    for _, f in ipairs({ ... }) do byId[f.faction.id] = f end
    return { loading = false, byId = byId }
end
local function Fm(id, quests) return { faction = { id = id }, groups = { zones = { { quests = quests } }, repeatable = {}, later = {} } } end
local function Q(id, x) return { id = id, name = "Q" .. id, canStart = true, giver = Npc("N" .. id, x, x) } end
local function Reset(factions)
    store.routeFactions, store.routedGivers = {}, {}
    for _, id in ipairs(factions or {}) do store.routeFactions[id] = true end
    R.notice, R.outdated = nil, false
end

Reset({ 529 }); R.index = {}
R.window = { model = { byId = { [529] = Fm(529, {}) }, questsUnavailable = "Loading" } }
R.BuildModel = function() return { byId = {}, questsUnavailable = "Loading" } end
eq(source.count(), nil, "a fallback model reads as not loaded")
ok(Fails(source.collect), "collect cannot read through a fallback model")
eq(store.routeFactions[529], true, "and keeps the faction chosen")
R.window = nil; R.notice = "Questie is not ready"
R.BuildModel = function() return { byId = {}, questsUnavailable = R.notice } end
ok(Fails(source.collect), "a notice is no model"); eq(store.routeFactions[529], true)
R.notice = nil
SeedRoute({ "repgivers" }, { name = "Ann", mapID = 1, x = 0.1, y = 0.1, quests = { "Ten" }, questIds = { 10 }, sourceKeys = { "repgivers" } })
R.window = { model = { byId = {}, questsUnavailable = "Loading" } }
RP.RefreshRoute()
eq(Ids(), "10repgivers", "a route keeps its giver stops while the model is a fallback")
RP.Abort()

local dup = Fm(529, { { id = 20, name = "Q20", canStart = true, giver = Npc("A", 0.3, 0.3), entry = { members = { [20] = true } } },
    { id = 21, name = "Q21", canStart = true, giver = { name = "Nowhere" }, entry = { members = { [21] = true } } } })
dup.recs = { [20] = dup.groups.zones[1].quests[1], [21] = dup.groups.zones[1].quests[2] }
local dupStops, dupLost = R.GiverStops(dup)
eq(#dupStops[1].questIds, 1, "a representative is listed once"); eq(dupLost, 1, "and counted once")
eq(select(2, R.MarkTargets(dup)), 1, "the unlocated count is not doubled")

Reset({ 529 }); R.index = {}
R.window = { model = Real(Fm(529, { Q(10, 0.1) })) }
eq(source.count(), 1); R.outdated = true
eq(source.count(), nil, "an outdated model reads as not loaded")
local builds, refreshes, prebuilds = 0, 0, 0
local realQueue, realPrebuild = R.QueueRefresh, R.Prebuild
R.QueueRefresh = function() refreshes = refreshes + 1 end
R.Prebuild = function() prebuilds = prebuilds + 1 end
R.BuildModel = function() builds = builds + 1; return Real(Fm(529, { Q(10, 0.1), Q(11, 0.2) })) end
eq(#source.collect(), 1, "collect reads the last model while it is outdated"); eq(builds, 0, "and never builds one in the click")
eq(refreshes, 1, "it queues the background rebuild instead")
R.window, R.outdated = nil, false
eq(source.count(), nil, "no page, no count"); ok(Fails(source.collect), "without any model collect cannot read")
eq(builds, 0, "and still builds nothing in the click")
while timers[1] do table.remove(timers, 1)() end
eq(prebuilds, 1, "it starts the background build for the next add")
R.index = nil
ok(Fails(source.collect), "without the index collect cannot read")
R.QueueRefresh, R.Prebuild = realQueue, realPrebuild

Reset({ 529, 530 }); R.index = {}
R.window = { model = Real(Fm(529, { Q(10, 0.1), Q(11, 0.2) }), Fm(530, { Q(10, 0.1), Q(12, 0.3) })) }
source.collect()
R.AddFactionToRoute(529)
eq(Ids(), "10repgivers,11repgivers,12repgivers")
local rendersBefore = renders
R.RemoveFactionFromRoute(529)
eq(Ids(), "10repgivers,12repgivers", "a quest another chosen faction offers stays")
eq(store.routedGivers[10], 530, "and moves to that faction"); eq(store.routedGivers[11], nil)
ok(renders - rendersBefore <= 1, "one refresh, not one per quest: " .. (renders - rendersBefore))
R.RemoveFactionFromRoute(530)
eq(Ids(), ""); eq(next(store.routedGivers), nil)

Reset({ 529 }); store.routedGivers[10] = 529
inLog[10] = 1; eq(source.done(10), true); eq(store.routedGivers[10], nil, "a quest that left the route is forgotten"); inLog[10] = nil
store.routedGivers[11] = 529
R.window = { model = Real(Fm(529, {})) }
source.collect()
eq(store.routeFactions[529], nil); eq(store.routedGivers[11], nil, "unchoosing a faction forgets its quests")

Reset({ 529 }); R.index = {}
R.window = { model = Real(Fm(529, { Q(10, 0.1) })) }
SeedRoute({ "repgivers" }, { name = "Ann", mapID = 1, x = 0.1, y = 0.1, quests = { "Ten" }, questIds = { 10 }, sourceKeys = { "repgivers" } })
R.BuildModel = function() calls.build = calls.build + 1; return Real(Fm(529, {})) end
local function Probe(fn) calls.ensure, calls.index, calls.build = 0, 0, 0; fn(); return Total() end
local function Login() RP.Restore(); RP.SweepDone(); source.count(); Mix.Count("repgivers"); source.done(10) end
eq(Probe(Login), 0, "no index work with the index and a model present")
local realStops, realNumber = R.GiverStops, ns.Plain.Number
R.GiverStops = function(...) R.StartIndex(); return realStops(...) end
eq(Probe(function() source.count() end), 1, "a violation inside count is caught")
R.GiverStops = realStops
ns.Plain.Number = function(...) R.BuildModel(); return realNumber(...) end
eq(Probe(function() source.done(10) end), 1, "a violation inside done is caught")
ns.Plain.Number = realNumber
RP.Abort()

errors = 0
local told
ns.Print = function(text) told = text end
Reset({ 529 }); R.index = nil; R.window = nil
SeedRoute({ "repgivers" }, { name = "Ann", mapID = 1, x = 0.1, y = 0.1, quests = { "Ten" }, questIds = { 10 }, sourceKeys = { "repgivers" } })
RP.RefreshRoute()
eq(errors, 0, "not loaded is no error"); eq(Ids(), "10repgivers", "the stops are carried")
ok(told and told:find("Rep givers are not loaded yet; their stops stay.", 1, true), "a refresh says the stops stay: " .. tostring(told))
ok(not told:find("add them again", 1, true), told)
ok(not told:find("Couldn't read", 1, true), told)
RP.Abort()
RP.RegisterSource("boom", { title = "Boom", collect = function() error("broken") end, done = function() return false end })
told = nil
RP.PlanSources({ "boom" }, settings, ns.Print)
eq(errors, 1, "a throw reaches the error handler once"); ok(told and told:find("Couldn't read quests from Boom.", 1, true), tostring(told))

R.index = {}; R.window = { model = Real(Fm(529, { Q(10, 0.1) })) }
SeedRoute({ "repgivers" }, { name = "Ann", mapID = 1, x = 0.1, y = 0.1, quests = { "Ten" }, questIds = { 10 }, sourceKeys = { "repgivers" } })
local realCount = source.count
local function Seed(name, fn) source.count = function() fn(); return realCount() end; local n = Probe(function() Mix.Count("repgivers") end); source.count = realCount; return n end
eq(Seed("ensure", function() ns.RepQuests.Ensure() end), 1, "an Ensure from a login path is caught")
eq(Seed("index", function() R.StartIndex() end), 1, "a StartIndex from a login path is caught")
eq(Seed("build", function() R.BuildModel() end), 1, "a BuildModel from a login path is caught")
RP.Abort()

-- no faction chosen: an empty plan, nothing built, a hint
Reset({}); R.index, R.window, calls.build = nil, nil, 0
local none, noneUnknown = source.collect()
eq(#none, 0, "no faction chosen: no stops"); eq(noneUnknown, 0, "and not 'not loaded'"); eq(calls.build, 0, "no model build")
eq(source.count(), 0, "no faction chosen: a count of 0"); eq(source.hint(), "Choose a faction with the Rep givers add button.")
Reset({ 529 })
eq(source.hint(), nil, "a chosen faction needs no hint")
local _, addReason, keptReason = source.collect()
eq(addReason, REASON, "an add reads the add-again reason"); eq(keptReason, "Rep givers are not loaded yet; their stops stay.", "a refresh reads the stay reason")

-- the chosen factions end with the route
R.index = {}; R.window = { model = Real(Fm(529, { Q(10, 0.1) })) }
Reset({})
R.AddFactionToRoute(529)
eq(Ids(), "10repgivers"); eq(store.routeFactions[529], true)
RP.Abort()
eq(next(store.routeFactions), nil, "Stop forgets the chosen factions"); eq(next(store.routedGivers), nil, "and their quests")
R.AddFactionToRoute(529)
RP.SkipLeg(legs[1])
eq(next(store.routeFactions), nil, "finishing the route forgets them too")

-- a switched-off source chooses nothing
Mix.SetEnabled("repgivers", false)
Reset({})
eq(R.AddFactionToRoute(529), false, "off: the click is refused"); eq(store.routeFactions[529], nil, "and no faction is chosen")
Mix.SetEnabled("repgivers", true)

-- a giver stop shared by two chosen factions counts once
Reset({ 529, 530 }); R.index = {}
R.window = { model = Real(Fm(529, { Q(10, 0.1) }), Fm(530, { Q(10, 0.1) })) }
eq(source.count(), 1, "a shared giver stop counts once")
