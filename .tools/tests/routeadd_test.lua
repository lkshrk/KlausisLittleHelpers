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
Source("t1"); Source("bk", { dedup = "books" }); Source("bk2", { dedup = "books" })
sourceStops.t1 = { Stop(1) }
sourceStops.bk = { Stop(100) }
sourceStops.bk2 = { Stop(100), Stop(101) }

local settings = { waypoints = "off" }
local guidanceSettings = ns.GetSettings
ns.GetSettings = function(key) if key == "TurnInRoute" then return settings end return guidanceSettings(key) end
local message = RP.PlanSources({ "t1" }, settings)
eq(message:find("^Route to 1"), 1); eq(Ids(), "1t1")
RP.AddSources({ "bk" })
eq(Ids(), "100bk,1t1", "add keeps the route and adds the new quest"); eq(Keys(), "t1,bk", "the keys are the union")
local before = legs[1]
RP.AddSources({ "t1" })
eq(Ids(), "100bk,1t1", "adding the same source again keeps one copy"); eq(legs[1], before, "and leaves the running route untouched")
RP.PlanSources({ "t1" }, settings, nil, nil, { add = true })
eq(select(1, RP.PlanSources({ "t1" }, settings, nil, nil, { add = true })), "Nothing new to add to the route.")
eq(ns.RouteMix.LastMessage(), "Nothing new to add to the route.", "every plan result is the planner's last message")
RP.AddSources({ "bk2" })
eq(Ids(), "100bk,101bk2,1t1", "a book already routed by the same dedup group is dropped"); eq(Keys(), "t1,bk,bk2")
RP.Abort()
eq(ns.RouteMix.LastMessage(), nil, "stopping the route clears the stale message")
eq(Ids(), "")

local many = {}
for i = 1, 26 do many[i] = Stop(500 + i) end
sourceStops.t1 = many
message = RP.PlanSources({ "t1" }, settings)
eq(#legs, 25, "the route holds 25 stops"); ok(message:find(" 1 stop left out%.$"), message)
eq(ns.RouteMix.LeftOut(), 1)
local savedRoute = ns.RouteState.Saved()
for i = #legs, 1, -1 do legs[i] = nil end
charStore.turnInRoute.route = savedRoute
RP.Restore()
eq(#legs, 25, "restored"); eq(ns.RouteMix.LeftOut(), 1, "the left out count survives a restore")
sourceStops.t1 = { Stop(1), Stop(2) }
message = RP.PlanSources({ "t1" }, settings)
eq(ns.RouteMix.LeftOut(), 0, "a new plan replaces the old count"); ok(not message:find("left out"), message)
RP.Abort()
eq(ns.RouteMix.LeftOut(), 0, "abort clears it")

sourceStops.t1 = many
missing.t1 = 2
Source("offsrc"); ns.RouteMix.SetEnabled("offsrc", false)
message = RP.PlanSources({ "t1", "offsrc" }, settings)
ok(message:find("^Route to 25 "), message); ok(message:find("2 .- have no known location"), message)
ok(message:find("1 stop left out%."), message); ok(message:find("Switched off: OFFSRC title%."), message)
RP.Abort()
missing.t1 = nil
message = RP.PlanSources({ "offsrc" }, settings)
ok(message:find("Switched off: OFFSRC title%."), "every requested source off names it: " .. message)
ok(not message:find("Nothing to turn in"), message)
ns.RouteMix.SetEnabled("offsrc", true)

Source("extra", { hidden = false })
local spied = {}
local realPlanSources = RP.PlanSources
RP.PlanSources = function(keys, _, _, _, opts) spied[#spied + 1] = { keys = table.concat(keys, ","), carry = opts and opts.carry } end
ns.RouteState.SetMeta({ "quests", "writs" })
RP.RefreshRoute()
eq(#spied, 1); eq(spied[1].keys, "quests,writs", "refresh replans the route's own keys, not every source"); eq(spied[1].carry, true)
ok(not spied[1].keys:find("extra"), "the turn-in handler (every source) was not called")
RP.PlanSources = realPlanSources

local function Unkeyed(id, keys)
    for i = #legs, 1, -1 do legs[i] = nil end
    local stop = Point("stop", "U", 0.3, 0.3)
    stop.quests, stop.questIds = { "Q" .. id }, { id }
    ns.RouteState.SetMeta(keys)
    RP.Start({ start = Point("start", "Start", 0, 0), route = { { stop = stop, steps = {} } } }, { waypoints = false })
end
bags[7001], bags[7002], inLog[700] = 1, 1, nil
Unkeyed(700, { "quests", "writs" })
Fire("QUEST_TURNED_IN", 700)
eq(Ids(), "700", "an old unkeyed stop of a quests+writs route keeps its writ in the bags")
Unkeyed(700, { "quests" })
Fire("QUEST_TURNED_IN", 700)
eq(Ids(), "", "with only log-driven keys the turn-in removes it at once")
local pageUpdates, realUpdate = 0, ns.RoutePage.Update
ns.RoutePage.Update = function() pageUpdates = pageUpdates + 1 end
Unkeyed(701, { "quests" })
ok(pageUpdates > 0, "a route change redraws a shown Route page")
local view, words = RP.View()
eq(view.state, "active", "RP.View is the one view the window and the page share"); eq(words.windowTitle, "Quest Route")
ok(type(RP.PointAt) == "function" and RP.SkipLeg ~= nil, "the page reuses the window's arrow and skip handlers")
ns.RoutePage.Update = realUpdate

RP.Abort()
settings.waypoints = "off"
local function Fresh() ns.RouteMix.SetEnabled("offsrc", true) end
Fresh()
local starts, realStart = 0, RP.Start
RP.Start = function(...) starts = starts + 1; return realStart(...) end

sourceStops.t1 = {}
for i = 1, 28 do sourceStops.t1[i] = Stop(600 + i) end
missing.t1 = nil
RP.PlanSources({ "t1" }, settings)
eq(ns.RouteMix.LeftOut(), 3)
RP.AddSources({ "bk" })
eq(#legs, 25); eq(ns.RouteMix.LeftOut(), 4, "an add after a cap offers the cut stops again: 29 candidates, 25 routed")
RP.Abort()

sourceStops.t1 = { Stop(1) }
missing.t1 = 2
RP.PlanSources({ "t1" }, settings)
local first, startsBefore = legs[1], starts
message = RP.PlanSources({ "t1" }, settings, nil, nil, { add = true })
eq(starts, startsBefore, "an add with no new routable quest does not restart the route"); eq(legs[1], first)
ok(message:find("^Nothing new to add to the route%."), message); ok(message:find("2 .- no known location"), message)
RP.Abort()
missing.t1 = nil

Source("rf", { refresh = true }); sourceStops.rf = { Stop(900) }
Source("cnt", { refresh = true, count = function() return nil end, collect = function() return nil, "cnt is not loaded yet." end })
local function SeedRoute(keys, stop)
    for i = #legs, 1, -1 do legs[i] = nil end
    stop.kind, stop.zone, stop.wx, stop.wy, stop.instance = "stop", "Zone", stop.x * 1000, stop.y * 1000, 0
    ns.RouteState.SetMeta(keys)
    RP.Start({ start = { kind = "start", name = "Start", wx = 0, wy = 0, instance = 0 }, route = { { stop = stop, steps = {}, time = 10 } } }, { waypoints = false })
end
local kept = Stop(7)
kept.sourceKeys, kept.levels, kept.hint, kept.entrance = { "cnt" }, { 33 }, "Use the door", { mapID = 1, x = 0.5, y = 0.5, name = "Door" }
SeedRoute({ "rf", "cnt" }, kept)
RP.RefreshRoute()
local carriedLeg
for _, leg in ipairs(legs) do if leg.stop.questIds[1] == 7 then carriedLeg = leg end end
ok(carriedLeg, "refresh keeps the stop of a source that is not loaded")
if carriedLeg then
    eq(carriedLeg.stop.sourceKeys[1], "cnt"); eq(carriedLeg.stop.levels[1], 33); eq(carriedLeg.stop.hint, "Use the door"); eq(carriedLeg.stop.entrance.name, "Door")
end
ok(Ids():find("900rf"), "and replans the loaded source from scratch")
RP.Abort()

Source("offsrc", { refresh = true }); ns.RouteMix.SetEnabled("offsrc", false)
local told
ns.Print = function(text) told = text end
SeedRoute({ "rf", "offsrc" }, Stop(8))
sourceStops.rf = { Stop(901) }
RP.RefreshRoute()
ok(told and told:find(" Switched off: OFFSRC title%.$"), tostring(told)); eq(Ids(), "901rf", "the off source's stop is not carried")
Fresh()
RP.Abort()

sourceStops.t1 = { Stop(1) }
SeedRoute({ "t1" }, Stop(77))
ns.RouteState.SetMeta(nil)
local replans = {}
local realPS = RP.PlanSources
RP.PlanSources = function(keys, _, _, _, opts) replans[#replans + 1] = { keys = table.concat(keys, ","), add = opts and opts.add } end
RP.RefreshRoute()
RP.PlanSources = realPS
eq(#replans, 1, "a keyless route still refreshes"); ok(not replans[1].add, "by replacing, not adding"); ok(replans[1].keys:find("quests"), replans[1].keys)
RP.Abort()

sourceStops.t1 = {}
for i = 1, 26 do sourceStops.t1[i] = Stop(700 + i) end
RP.PlanSources({ "t1" }, settings)
eq(ns.RouteMix.LeftOut(), 1)
for i = 1, 26 do RP.StopDone(700 + i) end
eq(#legs, 0, "the route finished"); eq(ns.RouteMix.LeftOut(), 0, "finishing clears the left out count")

local function Many(n, base) local list = {} for i = 1, n do list[i] = Stop(base + i) end return list end
RP.Abort()
sourceStops.t1 = Many(28, 3000)
RP.PlanSources({ "t1" }, settings)
local firstLeg = legs[1]
firstLeg.marker = true
startsBefore = starts
message = RP.PlanSources({ "t1" }, settings, nil, nil, { add = true })
eq(starts, startsBefore, "a no-news add on a capped route does not restart it"); eq(legs[1], firstLeg); eq(legs[1].marker, true)
ok(message:find("^The route is unchanged%."), message); ok(message:find("3 stops left out%."), message)
eq(ns.RouteMix.LeftOut(), 3)
sourceStops.t1 = Many(24, 3000)
sourceStops.bk = { Stop(100, 0.9) }
RP.AddSources({ "bk" })
eq(starts, startsBefore + 1, "an add that changes the kept set still starts"); eq(ns.RouteMix.LeftOut(), 0)
RP.Abort()

sourceStops.t1 = Many(25, 3000)
sourceStops.bk = { Stop(100, 0.9) }
sourceStops.bk2 = { Stop(100, 0.8), Stop(102, 0.7) }
RP.PlanSources({ "t1", "bk" }, settings)
eq(ns.RouteMix.LeftOut(), 1)
RP.AddSources({ "bk2" })
eq(ns.RouteMix.LeftOut(), 2, "one quest id offered by two keys of a dedup group counts once on the recollect path")
RP.Abort()

local failing = false
Source("fl", { collect = function() if failing then error("read boom") end return sourceStops.fl, 0 end })
sourceStops.fl = { Stop(800) }
sourceStops.t1 = Many(25, 3000)
RP.PlanSources({ "fl", "t1" }, settings)
eq(ns.RouteMix.LeftOut(), 1)
failing = true
message = RP.PlanSources({ "bk" }, settings, nil, nil, { add = true })
ok(Ids():find("800fl"), "a source that fails to read keeps its stops on the recollect path: " .. Ids())
ok(message:find("Couldn't read quests from FL title"), message)
failing = false
RP.Abort()

sourceStops.t1 = { Stop(1) }
RP.PlanSources({ "t1" }, settings)
local liveLeg, fails = legs[1], errors
RP.Start = function() error("start boom") end
message = RP.PlanSources({ "bk" }, settings, nil, nil, { add = true })
RP.Start = function(...) starts = starts + 1; return realStart(...) end
eq(legs[1], liveLeg, "a failing start leaves the running route"); eq(Keys(), "t1", "and its keys"); eq(errors, fails + 1, "and reports the error")
ok(message:find("Couldn't start"), message)
RP.Abort()

Source("t1", { refresh = true }); Source("bk", { refresh = true, dedup = "books" })
sourceStops.t1 = Many(28, 3000)
sourceStops.bk = { Stop(100, 0.9) }
RP.PlanSources({ "t1" }, settings)
startsBefore = starts
message = RP.PlanSources({ "bk" }, settings, nil, nil, { add = true })
eq(starts, startsBefore, "stops that are all cut do not restart the route"); eq(Keys(), "t1,bk", "but their key is recorded")
ok(message:find("^The route is unchanged%."), message); ok(message:find("4 stops left out%."), message)
eq(ns.RouteState.Saved().keys[2], "bk", "and saved")
local spiedKeys
local realPS2 = RP.PlanSources
RP.PlanSources = function(keys) spiedKeys = table.concat(keys, ",") end
RP.RefreshRoute()
RP.PlanSources = realPS2
eq(spiedKeys, "t1,bk", "a later refresh offers the cut key again")
RP.Abort()

sourceStops.t1 = { Stop(1) }
RP.PlanSources({ "t1" }, settings)
ns.RouteMix.SetEnabled("offsrc", false)
RP.Start = function() error("start boom") end
message = RP.PlanSources({ "bk", "offsrc" }, settings, nil, nil, { add = true })
RP.Start = function(...) starts = starts + 1; return realStart(...) end
ok(message:find("^Couldn't start the route%."), message); ok(message:find("Switched off: OFFSRC title%.$"), message)
Fresh()
RP.Abort()

sourceStops.t1 = { Stop(1), Stop(2) }
RP.PlanSources({ "t1" }, settings)
RP.Start = function() for i = #legs, 1, -1 do legs[i] = nil end error("half boom") end
message = RP.PlanSources({ "bk" }, settings, nil, nil, { add = true })
RP.Start = function(...) starts = starts + 1; return realStart(...) end
eq(#legs, 0, "a start that failed after clearing leaves no half route"); eq(RP.Active(), false)
ok(message:find("old route was stopped"), message)
RP.Start = realStart
