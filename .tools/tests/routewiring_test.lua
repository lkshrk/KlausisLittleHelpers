local charStore = {}
addon("Core/Core.lua"); addon("Core/Options.lua")
ns.IS_FOREVER = true
ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
addon("Features/TurnInRoute/TurnInRoute.lua")
local RP = ns.RoutePlanner

local touched = {}
local function Stub(values)
    for k, v in pairs(values) do
        if touched[k] == nil then touched[k] = { rawget(_G, k) } end
        _G[k] = v
    end
end

local function Points(scale)
    return {
        GetWorldCoordinatesFromZone = function(_, x, y, mapID) if mapID then return x * scale, y * scale, 0 end end,
        GetPlayerWorldPosition = function() return 0, 0, 0 end,
        GetAllMapIDs = function() return {} end,
        GetZoneCoordinatesFromWorld = function() end,
    }
end

local log, valid, nextUid = {}, {}, 0
local registry = { [1] = {} }
local TomTom = {
    AddWaypoint = function(_, mapID)
        nextUid = nextUid + 1
        local uid = { mapID, id = nextUid }
        valid[uid] = true
        registry[1][uid.id] = uid
        log[#log + 1] = "add"
        return uid
    end,
    RemoveWaypoint = function(_, uid) valid[uid] = nil; registry[1][uid.id] = nil; log[#log + 1] = "remove" end,
    IsValidWaypoint = function(_, uid) return valid[uid] == true end,
    waypoints = registry,
    DefaultCallbacks = function() return { distance = {} } end,
    SetCrazyArrow = function() log[#log + 1] = "arrow" end,
    RegisterCallback = function() end,
    IsCrazyArrowEmpty = function() return true end,
    ClearCrazyArrowPoint = function() end,
}
local function Count(what)
    local n = 0
    for _, entry in ipairs(log) do if entry == what then n = n + 1 end end
    return n
end

local completed, entries, timers = {}, {}, {}
local canvas = { Child = {} }
local frame = setmetatable({}, { __index = function() return function() end end })
local bind = { name = "Inn Town", ready = true, count = 1, start = 0 }
local now = 100
Stub({
    TomTom = TomTom, KLH_CharDB = {}, C_AddOns = { GetAddOnMetadata = function() return "v4.4.1-release" end }, KLH = ns, IsInInstance = function() return false end,
    WorldMapFrame = { IsShown = function() return false end, ScrollContainer = canvas, HookScript = function() end },
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    CreateFrame = function() return frame end,
    hooksecurefunc = function() end,
    CopyTable = function(t) local copy = {} for k, v in pairs(t) do copy[k] = v end return copy end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    C_QuestLog = {
        IsQuestFlaggedCompleted = function(id) return completed[id] == true end,
        GetLogIndexForQuestID = function() return nil end,
    },
    GetUnitSpeed = function() return 0, 7 end,
    IsMounted = function() return false end,
    GetTime = function() return now end,
    GetBindLocation = function() return bind.name end,
    C_Item = { GetItemCount = function() return bind.count end },
    C_Container = { GetItemCooldown = function() return bind.start, bind.duration or 0 end },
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
local hbd = Points(1000)
local turnInRefresh = 0
local winOpts, view, shown
ns.RouteWindow.Create = function(o)
    winOpts = o
    return { Render = function(_, v) view = v; entries = v.blocks end, SetTitle = function() end, Show = function() shown = true end,
        Hide = function() shown = false end, IsShown = function() return shown end }
end
local printed = {}
ns.Print = function(msg) printed[#printed + 1] = msg end
ns.Transports = {}
RP.Init({ hbd = hbd, onRefresh = function() turnInRefresh = turnInRefresh + 1 end })
winOpts.onRefresh()
eq(turnInRefresh, 1, "turn-in refresh calls the turn-in handler")
eq(#timers, 1, "init schedules the restore")

local function Point(kind, name, x, y)
    return { kind = kind, name = name, zone = "Zone", mapID = 1, x = x, y = y, wx = x * 1000, wy = y * 1000, instance = 0 }
end

local function OldRoute()
    return {
        start = Point("start", "Start", 0.1, 0.1),
        legs = {
            {
                number = 1,
                stop = (function()
                    local stop = Point("stop", "Nia", 0.5, 0.5)
                    stop.quests, stop.questIds = { "Q1" }, { 1 }
                    return stop
                end)(),
                steps = {
                    { kind = "flight", from = Point("taxi", "A", 0.2, 0.2), to = Point("taxi", "B", 0.4, 0.4), hops = { 10, 20 } },
                    { kind = "ground", from = Point("taxi", "B", 0.4, 0.4), to = Point("stop", "Nia", 0.5, 0.5) },
                },
            },
            {
                number = 2,
                stop = (function()
                    local stop = Point("stop", "Bo", 0.7, 0.7)
                    stop.quests, stop.questIds = { "Q2" }, { 2 }
                    return stop
                end)(),
                steps = {
                    { kind = "flight", from = Point("taxi", "C", 0.6, 0.6), to = Point("taxi", "D", 0.65, 0.65), hops = { 30, 40 }, passed = true },
                },
            },
        },
    }
end

local function Restore(route)
    charStore = { turnInRoute = { route = route } }
    RP.Restore()
end

_G.TomTom = TomTom
charStore = { turnInRoute = { route = OldRoute() } }
RP.RegisterSource("restore-failed", { collect = function() error("unavailable") end })
RP.PlanSources({ "restore-failed" }, {})
timers[1]()
eq(RP.Active(), true, "failed planning does not prevent delayed restore")
RP.Abort()
charStore = { turnInRoute = { route = OldRoute() } }
RP.RegisterSource("restore-empty", { collect = function() return {} end })
RP.PlanSources({ "restore-empty" }, {})
eq(charStore.turnInRoute.route, nil, "successful empty request clears saved route")
RP.Restore()
eq(RP.Active(), false, "empty request cannot resurrect route on reload")
local pendingRestore
ns.ShortestPath = { Status = function() return "empty" end, Available = function() return true end, Order = function(_, _, done)
    pendingRestore = done
    return function() end
end }
_G.C_Map.GetBestMapForUnit = function() return 1 end
_G.C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.2, 0.3 end } end
RP.RegisterSource("restore-pending", { collect = function() return {
    { name = "New", mapID = 1, x = 0.5, y = 0.5, quests = { "New" }, questIds = { 9 } },
} end })
charStore = { turnInRoute = { route = OldRoute() } }
local cancelRestore = RP.PlanSources({ "restore-pending" }, {}, function() end)
timers[1]()
eq(RP.Active(), false, "restore waits for pending planning")
cancelRestore()
eq(RP.Active(), true, "cancelled planning restores saved route")
pendingRestore(nil)
eq(entries[1].leg.stop.questIds[1], 1, "cancelled callback cannot replace restored route")
RP.Abort()
charStore = { turnInRoute = { route = OldRoute() } }
RP.PlanSources({ "restore-pending" }, {}, function() end)
timers[1]()
pendingRestore(nil)
eq(entries[1].leg.stop.questIds[1], 9, "successful pending replacement wins over restore")
eq(charStore.turnInRoute.route.legs[1].stop.questIds[1], 9, "replacement is saved")
RP.Abort()
ns.ShortestPath = nil
_G.C_Map.GetBestMapForUnit = function() return nil end
charStore = { turnInRoute = { route = OldRoute() } }
RP.Restore()
local firstLeg, secondLeg = entries[1].leg, entries[2].leg
winOpts.onSkip(firstLeg)
winOpts.onSkip(secondLeg)
eq(view.state, "finished", "completed route shows finished state")
RP.PlanSources({ "restore-failed" }, {})
eq(view.state, "finished", "failed collection retains finished state")
RP.PlanSources({ "restore-empty" }, {})
eq(view.state, "finished", "empty collection retains finished state")
RP.Abort()

local legacyFaction = OldRoute()
legacyFaction.faction = 576
Restore(legacyFaction)
eq(ns.RouteState.Meta().faction, nil, "a saved Rep Finder faction is not read")
eq(ns.RouteState.Meta().kind, nil)
ns.RouteState.Save(false)
eq(charStore.turnInRoute.route.faction, nil, "nor saved again")
eq(entries[1].leg.stop.levels[1], false)
RP.Abort()
local tele = OldRoute()
tele.legs[1].steps[1].kind, tele.legs[1].steps[1].spellID = "teleport", 3561
tele.legs[1].stop.entrance = Point("entrance", "Raid entrance", 0.3, 0.3)
tele.legs[1].stop.entrance.raid = true
ns.RouteState.SetMeta({ "turnin" })
RP.Start({ start = tele.start, route = tele.legs }, { waypoints = false })
eq(charStore.turnInRoute.route.legs[1].steps[1].spellID, 3561)
eq(charStore.turnInRoute.route.kind, nil, "a saved route has no kind")
local savedTeleport = charStore.turnInRoute.route
eq(savedTeleport.legs[1].steps[3].from.raid, true, "saves synthetic raid entrance step")
RP.Abort()
Restore(savedTeleport)
eq(entries[1].leg.steps[1].spellID, 3561)
eq(entries[1].leg.steps[3].from.raid, true, "restores synthetic raid entrance step")
eq(entries[1].leg.stop.entrance.raid, true)
eq(ns.RouteState.Meta().keys[1], "turnin")
RP.Abort()
wipe(log)
local route = OldRoute()
eq(route.waypoints, nil, "old format has no waypoints field")
Restore(route)
eq(RP.Active(), true, "restored route is active")
eq(#entries, 2, "both legs kept")
eq(entries[1].leg.number, 1); eq(entries[2].leg.number, 2)
eq(entries[1].leg.steps[1].kind, "flight"); eq(entries[1].leg.steps[1].hops[2], 20)
eq(Count("add"), 3, "one flight and one stop for leg 1, only the stop for leg 2 (flight passed)")
ok(entries[1].leg.uid ~= nil and entries[2].leg.uid ~= nil, "legs hold their stop waypoint")
eq(#entries[1].leg.transit, 1); eq(#entries[2].leg.transit, 0)
eq(charStore.turnInRoute.route.waypoints, true, "route re-saved with the waypoint flag")
eq(#charStore.turnInRoute.route.legs, 2)
RP.Abort()
eq(RP.Active(), false)

wipe(log)
_G.TomTom = nil
Restore(OldRoute())
eq(RP.Active(), true, "restores without TomTom")
eq(#entries, 2)
eq(#log, 0, "no TomTom call when it is absent")
eq(charStore.turnInRoute.route.waypoints, false)
RP.Abort()

_G.TomTom = setmetatable({}, { __index = function(_, k) log[#log + 1] = "touch:" .. k end })
Restore(OldRoute())
eq(RP.Active(), true, "restores with a TomTom lacking AddWaypoint")
eq(#entries, 2)
ok(#log >= 1, "TomTom capability is probed")
for _, item in ipairs(log) do eq(item, "touch:AddWaypoint", "no other TomTom method is touched") end
eq(log[1], "touch:AddWaypoint")
RP.Abort()
_G.TomTom = TomTom

completed = { [11] = true, [21] = true, [22] = true }
route = OldRoute()
route.legs[1].stop.quests, route.legs[1].stop.questIds = { "QA", "QB", "QF" }, { 10, 11, 12 }
route.legs[1].stop.levels = { 10, false, 30 }
route.legs[2].stop.quests, route.legs[2].stop.questIds = { "QC", "QD" }, { 21, 22 }
route.legs[3] = {
    number = 3,
    stop = (function()
        local stop = Point("stop", "Cy", 0.8, 0.8)
        stop.quests, stop.questIds = { "QE" }, { 30 }
        return stop
    end)(),
    steps = {},
}
Restore(route)
eq(#entries, 2, "fully turned-in stop is gone")
local first, last = entries[1].leg.stop, entries[2].leg.stop
eq(#first.questIds, 2); eq(first.questIds[2], 12); eq(#first.quests, 2); eq(first.quests[2], "QF")
eq(first.questIds[1], 10); eq(first.quests[1], "QA")
eq(#first.levels, 2); eq(first.levels[1], 10); eq(first.levels[2], 30)
eq(last.name, "Cy"); eq(last.questIds[1], 30, "id not flagged completed is kept")
ok(not has(entries, nil, nil, function(e) return e.leg.stop.name == "Bo" end), "second stop dropped")
eq(#charStore.turnInRoute.route.legs, 2)
RP.Abort()
completed = {}

local foundBooks = { [1] = true }
RP.RegisterSource("books-all", { title = "Books", collect = function() return {} end, refresh = true,
    done = function(id) return foundBooks[id] == true end })
RP.RegisterSource("quests", { title = "Quests", collect = function() return {} end })
completed = { [2] = true }
route = OldRoute()
route.keys = { "books-all" }
Restore(route)
eq(#entries, 1, "a books route drops the stops its source calls done")
eq(entries[1].leg.stop.questIds[1], 2, "and keeps the rest, whatever the quest log says")
eq(table.concat(ns.RouteState.Meta().keys, ","), "books-all", "a restored books route stays a books route")
eq(table.concat(charStore.turnInRoute.route.keys, ","), "books-all")
RP.Abort()
route = OldRoute()
route.keys = { "quests" }
Restore(route)
eq(#entries, 1, "a turn-in route still asks the quest log")
eq(entries[1].leg.stop.questIds[1], 1)
eq(table.concat(ns.RouteState.Meta().keys, ","), "quests")
RP.Abort()
route = OldRoute()
route.keys = { "books-unregistered" }
Restore(route)
eq(#entries, 1, "an unregistered source falls back to the quest log")
eq(entries[1].leg.stop.questIds[1], 1)
RP.Abort()
route = OldRoute()
route.keys, route.kind = { "books-all" }, "pickup"
Restore(route)
eq(RP.Active(), false, "an old pickup save is still dropped")
eq(charStore.turnInRoute.route, nil)
completed = { [2] = true }
foundBooks = { [1] = true }
route = OldRoute()
route.keys = { "books-all", "quests" }
Restore(route)
eq(#entries, 1, "a mixed route drops the quest stop flagged completed")
eq(entries[1].leg.stop.questIds[1], 1, "and judges the book stop by the quest log, not the books done")
RP.Abort()
completed = {}

local mapInfo = _G.C_Map.GetMapInfo
_G.C_Map.GetMapInfo = function(id)
    local maps = {
        [1429] = { mapID = 1429, name = "Elwynn Forest", mapType = 3, parentMapID = 1415 },
        [1415] = { mapID = 1415, name = "Eastern Kingdoms", mapType = 2, parentMapID = 947 },
        [5] = { mapID = 5, name = "Lost", mapType = 3, parentMapID = 0 },
    }
    return maps[id]
end
local continent, continentName = ns.RouteTravel.ContinentOf(1429)
eq(continent, 1415); eq(continentName, "Eastern Kingdoms")
eq(ns.RouteTravel.ContinentOf(1415), 1415)
eq(ns.RouteTravel.ContinentOf(5), nil); eq(ns.RouteTravel.ContinentOf(nil), nil); eq(ns.RouteTravel.ContinentOf(77), nil)
do
    local best, inside, secret = 1429, false, {}
    local savedBest, savedInside, savedSecret = _G.C_Map.GetBestMapForUnit, _G.IsInInstance, _G.issecretvalue
    _G.C_Map.GetBestMapForUnit = function() return best end
    _G.IsInInstance = function() return inside end
    _G.issecretvalue = function(v) return v == secret end
    local id, there = ns.RouteTravel.PlayerContinent()
    eq(id, 1415, "the player's continent"); eq(there, false)
    eq(select("#", ns.RouteTravel.PlayerContinent()), 2, "the continent id and the instance flag, no name")
    inside = true
    id, there = ns.RouteTravel.PlayerContinent()
    eq(id, nil, "no continent inside an instance"); eq(there, true)
    inside = secret
    id, there = ns.RouteTravel.PlayerContinent()
    eq(id, nil, "a secret instance state gives no continent"); eq(there, true)
    inside, best = false, secret
    id, there = ns.RouteTravel.PlayerContinent()
    eq(id, nil, "a secret map gives no continent"); eq(there, false)
    best = 5
    eq(ns.RouteTravel.PlayerContinent(), nil, "a zone on no continent")
    _G.C_Map.GetBestMapForUnit, _G.IsInInstance, _G.issecretvalue = savedBest, savedInside, savedSecret
end
_G.C_Map.GetMapInfo = mapInfo

RP.RegisterSource("x", {
    title = "X", order = 1,
    collect = function()
        return { { name = "Nia", mapID = 1, x = 0.5, y = 0.5, quests = { "Q1" }, questIds = { 1 } } }
    end,
})
_G.TomTom = nil
wipe(log)
local message, started = RP.PlanSources({ "x" }, { waypoints = "replace" })
eq(message, "Route to 1 turn-in, about 3 min."); eq(started, true); eq(RP.Active(), true)
eq(#log, 0, "no TomTom call")
eq(charStore.turnInRoute.route.waypoints, false)
RP.Abort()

_G.TomTom = TomTom
wipe(log)
message, started = RP.PlanSources({ "x" }, { waypoints = "replace" })
eq(message, "Route to 1 turn-in, about 3 min.", "the same message with TomTom"); eq(started, true); eq(RP.Active(), true)
ok(Count("add") >= 1, "waypoint added")
RP.Abort()
wipe(log)
message = RP.PlanSources({ "x" }, {})
eq(message, "Route to 1 turn-in, about 3 min."); ok(Count("add") >= 1, "waypoints default to add")
RP.Abort()
eq(type(winOpts.onRefresh), "function")
eq(winOpts.onStop, RP.Abort)
eq(type(winOpts.onSettings), "function")
RP.RegisterSource("all-failed-test", { title = "Broken source", collect = function() error("unavailable") end })
local failedMessage = RP.PlanSources({ "all-failed-test" }, {})
eq(view.message.text, "Couldn't read quests from Broken source.", "failed collection displays the actual error")
eq(failedMessage, "Couldn't read quests from Broken source.", "failed collection returns the actual error")
RP.RegisterSource("empty-window-test", { collect = function() return {} end })
RP.PlanSources({ "empty-window-test" }, {})
eq(view.state, "empty", "empty route planning renders the empty state")
eq(view.message.text, "Nothing to turn in.")
eq(shown, true, "empty planning opens the window")
winOpts.onRefresh()
eq(turnInRefresh, 2, "fresh empty turn-in refresh uses the turn-in handler")
local function Far()
    return { { name = "Far", mapID = 1, x = 10, y = 0, quests = { "Q" }, questIds = { 1 } } }
end
local function Kinds(plan)
    local kinds = {}
    for _, step in ipairs(plan.route[1].steps) do kinds[#kinds + 1] = step.kind end
    return table.concat(kinds, ",")
end
charStore = { turnInRoute = { bind = { wx = 9900, wy = 0, instance = 0, name = "Inn Town" } } }
local walk = RP.Plan(Far(), { hearth = false })
eq(Kinds(walk), "ground", "useHearth = false gives no shortcut")
local hearth = RP.Plan(Far(), { hearth = true })
eq(Kinds(hearth), "hearth,ground", "useHearth = true hearths first")
eq(hearth.route[1].steps[1].to.name, "Inn Town"); eq(hearth.route[1].steps[1].to.kind, "inn")
ok(hearth.total < walk.total, "hearth is faster")
eq(Kinds(RP.Plan(Far(), {})), "ground", "no option, no shortcut")
do
    local queries, itemStub, spellStub, savedTeleports = 0, _G.C_Item, _G.C_SpellBook, ns.Teleports
    ns.Teleports = { { spellID = 1, reagent = 2 } }
    _G.C_Item = { GetItemCount = function() queries = queries + 1; return 1 end }
    _G.C_SpellBook = { IsSpellKnown = function() queries = queries + 1; return true end }
    RP.Plan(Far(), { hearth = false, teleports = false })
    eq(queries, 0, "no spellbook or bag queries with every shortcut off")
    RP.Plan(Far(), { teleports = true })
    ok(queries > 0, "teleports on queries the spellbook and bags")
    _G.C_Item, _G.C_SpellBook, ns.Teleports = itemStub, spellStub, savedTeleports
end

bind.count = 0
eq(Kinds(RP.Plan(Far(), { hearth = true })), "ground", "no hearthstone in the bags")
bind.count, bind.start, bind.duration = 1, 90, 60
eq(Kinds(RP.Plan(Far(), { hearth = true })), "ground", "hearthstone on cooldown")
bind.start = 0
eq(Kinds(RP.Plan(Far(), { hearth = true })), "hearth,ground", "cooldown over")
bind.name = "Elsewhere"
eq(Kinds(RP.Plan(Far(), { hearth = true })), "ground", "bind location changed since it was recorded")
do
    local map = _G.C_Map
    local savedInfo = map.GetMapInfo
    map.GetMapInfo = function(id) if id ~= 234 then return savedInfo(id) end end
    local lacking = RP.Plan({ { name = "Lydros", zone = "Dire Maul", mapID = 234, x = 0.5, y = 0.5, quests = { "Q" }, questIds = { 1 } } }, {})
    eq(lacking.route[1].stop.zone, "Dire Maul", "a map the client lacks keeps the stop's zone")
    eq(RP.Plan({ { name = "Nobody", mapID = 234, x = 0.5, y = 0.5, quests = { "Q" }, questIds = { 1 } } }, {}).route[1].stop.zone, "?")
    eq(RP.Plan({ { name = "Far", zone = "Old", mapID = 1, x = 10, y = 0, quests = { "Q" }, questIds = { 1 } } }, {}).route[1].stop.zone, "Zone",
        "a known map names the zone")
    map.GetMapInfo = savedInfo
end
bind.name = "Inn Town"
charStore.turnInRoute.bind = nil
eq(Kinds(RP.Plan(Far(), { hearth = true })), "ground", "no recorded bind")
charStore.turnInRoute.bind = { wx = 9900, wy = 0, instance = 0, name = "Inn Town" }

RP.RegisterSource("far", { title = "Far", order = 2, collect = Far })
_G.TomTom = nil
RP.PlanSources({ "far" }, { useHearth = true })
eq(entries[1].leg.steps[1].kind, "hearth", "settings.useHearth reaches the planner")
RP.Abort()
RP.PlanSources({ "far" }, { useHearth = false })
eq(entries[1].leg.steps[1].kind, "ground", "settings.useHearth = false")
RP.Abort()

local loaded = { Questie = false, TomTom = false }
Stub({ C_AddOns = { IsAddOnLoaded = function(name) return loaded[name] == true end } })
local function Build()
    local ctx = {
        isForever = true, isLoaded = ns.AddonLoaded, title = function() end,
        settings = function() return { waypoints = "add" } end,
    }
    local good, result = pcall(ns.BuildOptionsTable, ns.features, { "TurnInRoute" }, ctx)
    ok(good, tostring(result))
    return result.args.helpers.args.TurnInRoute
end
ok(ns.features.TurnInRoute ~= nil, "feature registered")
local routeSpec = ns.features.TurnInRoute
eq(routeSpec.launcher.text, "Turn-in Route")
local before = #printed
routeSpec.launcher.onClick()
eq(#printed, before, "launcher is silent before enable")
routeSpec.enable()
routeSpec.launcher.onClick()
ok(printed[#printed]:find("unavailable", 1, true), "missing loader explained")
before = #printed
local modules = {
    QuestieDB = { IsComplete = function() end, GetQuest = function() end },
    ZoneDB = { GetUiMapIdByAreaId = function() end },
    DistanceUtils = { GetNearestFinisherOrStarter = function() end },
    HBD = hbd,
}
Stub({ QuestieLoader = { ImportModule = function(_, name) return modules[name] end } })
local isComplete = modules.QuestieDB.IsComplete
modules.QuestieDB.IsComplete = nil
routeSpec.enable()
local failure = printed[#printed]
routeSpec.launcher.onClick()
eq(printed[#printed], failure, "launcher repeats Questie API failure")
eq(#printed, before + 2, "enable and launcher report failure")
modules.QuestieDB.IsComplete = isComplete
routeSpec.enable()
local originalPlan, originalSettings, originalPrint = RP.PlanSources, ns.GetSettings, ns.Print
local profile = { useShortestPath = true }
ns.GetSettings = function() return profile end
ns.Print = function() end
local plannedKeys, plannedSettings
RP.PlanSources = function(keys, settings) plannedKeys, plannedSettings = keys, settings; return "planned", false end
local routeOptions = routeSpec.options()
local shortestOption = routeOptions.useShortestPath
local originalLoaded = ns.AddonLoaded
ns.AddonLoaded = function(name) return name == "TomTom" end
profile.useHearth, profile.useTeleports, profile.waypoints = true, false, "replace"
local descriptions = {
    useHearth = "Let the route start with your hearthstone when it is bound, ready and faster.",
    useTeleports = "Let the route start with a known mage city teleport when you carry the Rune of Teleportation.",
    waypoints = "Add keeps your other waypoints. Replace clears them all first.",
}
local shortestHint = "\n|cffffd100Disabled with Shortest Path.|r"
ns.ShortestPath = { Available = function() return true end }
for _, key in ipairs({ "useHearth", "useTeleports", "waypoints" }) do
    eq(routeOptions[key].disabled(), true, key .. " disabled by Shortest Path")
    local desc = routeOptions[key].desc
    if type(desc) == "function" then desc = desc() end
    eq(desc, descriptions[key] .. shortestHint, key .. " keeps description and highlights disabled hint")
end
ns.ShortestPath.Available = function() return false end
for _, key in ipairs({ "useHearth", "useTeleports", "waypoints" }) do
    eq(routeOptions[key].disabled(), false, key .. " enabled when Shortest Path unavailable")
end
ns.ShortestPath.Available = function() return true end
local settingsChanges, originalChanged = 0, RP.SettingsChanged
RP.SettingsChanged = function() settingsChanges = settingsChanges + 1 end
local restores, originalRestore = 0, RP.RestorePosition
RP.RestorePosition = function() restores = restores + 1 end
shortestOption.set(nil, false)
eq(settingsChanges, 1, "option applies journey setting immediately")
routeSpec.onReset()
eq(settingsChanges, 2, "profile changes apply journey setting")
eq(restores, 1, "a profile switch or reset moves the route window to the profile's position")
RP.SettingsChanged, RP.RestorePosition = originalChanged, originalRestore
for _, key in ipairs({ "useHearth", "useTeleports", "waypoints" }) do
    eq(routeOptions[key].disabled(), false, key .. " enabled without Shortest Path")
end
eq(routeOptions.useHearth.get(), true, "hearth choice preserved")
eq(routeOptions.useTeleports.get(), false, "teleport choice preserved")
eq(routeOptions.waypoints.get(), "replace", "waypoint choice preserved")
ns.AddonLoaded = function() return false end
eq(routeOptions.waypoints.disabled(), true, "missing TomTom still disables waypoints")
ns.AddonLoaded = originalLoaded
profile = { useShortestPath = true }
eq(routeOptions.useHearth.disabled(), true, "disabled state follows profile switch")
profile = { useShortestPath = false }
eq(routeOptions.useHearth.disabled(), false, "enabled state follows profile switch")
profile = { useShortestPath = true }
eq(routeSpec.defaults.useShortestPath, true, "Shortest Path enabled by default")
do
    local fly = assert(routeOptions.autoFly, "auto-fly option")
    eq(fly.type, "toggle", "auto-fly is a toggle")
    eq(fly.name, "Fly to the next stop", "auto-fly name")
    ok(fly.desc:find("Hold Shift to choose yourself.", 1, true), "auto-fly desc names Shift")
    eq(routeSpec.defaults.autoFly, true, "auto-fly on by default")
    local saved = profile
    profile = { autoFly = true }
    eq(fly.get(), true, "auto-fly reads the profile")
    fly.set(nil, false)
    eq(profile.autoFly, false, "auto-fly writes the profile")
    eq(fly.get(), false, "auto-fly reads the off state back")
    profile = setmetatable({}, { __index = routeSpec.defaults })
    local restorePosition, settingsChanged = RP.RestorePosition, RP.SettingsChanged
    RP.RestorePosition, RP.SettingsChanged = function() end, function() end
    routeSpec.onReset()
    RP.RestorePosition, RP.SettingsChanged = restorePosition, settingsChanged
    eq(fly.get(), true, "a profile reset turns auto-fly back on")
    profile = saved
end
eq(shortestOption.get(), true, "Shortest Path option reads current profile")
shortestOption.set(nil, false)
eq(profile.useShortestPath, false, "Shortest Path option writes current profile")
routeSpec.launcher.onClick()
eq(assert(plannedSettings).useShortestPath, false, "disabled setting reaches planner")
profile = { useShortestPath = true }
eq(shortestOption.get(), true, "Shortest Path option follows profile switch")
routeSpec.launcher.onClick()
eq(assert(plannedSettings).useShortestPath, true, "new profile reaches planner")
routeSpec.launcher.onClick()
local expectedKeys = {}
for _, source in ipairs(RP.Sources()) do expectedKeys[#expectedKeys + 1] = source.key end
eq(table.concat(assert(plannedKeys), ","), table.concat(expectedKeys, ","), "launcher plans all sources")
RP.PlanSources, ns.Print = originalPlan, originalPrint
profile = { useShortestPath = false }

local group = Build()
ok(group.name:find("808080", 1, true), "group greyed")
ok(group.desc:find("^Requires:"), group.desc)
ok(group.desc:find("Questie", 1, true))
eq(group.args.requires.type, "description")
for key, arg in pairs(group.args) do
    if key ~= "requires" and key ~= "help" and key ~= "optional" then eq(arg.disabled, true, key .. " disabled") end
end
local desc = group.args.waypoints.desc
eq(type(desc), "function")
local text = desc()
eq(type(text), "string"); ok(text:find("^Requires: Questie"), text); ok(text:find("TomTom", 1, true))
eq(type(group.args.useHearth.desc), "string"); ok(group.args.useHearth.desc:find("^Requires:"))

loaded.Questie = true
group = Build()
eq(group.desc, ns.features.TurnInRoute.description, "Questie alone ungates the group")
eq(group.args.requires, nil)
eq(group.args.useHearth.disabled(), false)
local waypoints = group.args.waypoints
eq(type(waypoints.desc), "function")
text = waypoints.desc()
eq(type(text), "string"); ok(text:find("Requires: TomTom", 1, true))
eq(waypoints.disabled(), true, "waypoint select greyed without TomTom")

loaded.TomTom = true
group = Build()
text = group.args.waypoints.desc()
eq(type(text), "string"); ok(text:find("^Add keeps"), text)
eq(group.args.waypoints.disabled(), false)
ns.GetSettings = originalSettings

local pending, cancelled = {}, 0
ns.ShortestPath = {
    Available = function() return true end,
    Order = function(start, _, done)
        eq(start.mapID, 1); eq(start.x, 0.2); eq(start.y, 0.3)
        pending[#pending + 1] = done
        return function() cancelled = cancelled + 1 end
    end,
}
_G.C_Map.GetBestMapForUnit = function() return 1 end
_G.C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.2, 0.3 end } end
pending = {}
local results = {}
local available = ns.ShortestPath.Available
ns.ShortestPath.Available = function() error("disabled SPF must not be queried") end
RP.PlanSources({ "x" }, { useShortestPath = false }, function(msg, didStart) results[#results + 1] = { msg, didStart } end)
eq(#results, 1, "disabled SPF completes with KLH fallback")
eq(results[1][2], true, "disabled SPF starts KLH guidance")
RP.Abort()
results = {}
ns.ShortestPath.Available = available
RP.PlanSources({ "x" }, {}, function(msg, didStart) results[#results + 1] = { msg, didStart } end)
eq(#results, 0, "planning waits for estimates")
RP.PlanSources({ "x" }, {}, function(msg, didStart) results[#results + 1] = { msg, didStart } end)
eq(cancelled, 1, "new request cancels old job")
pending[1](nil, "error")
eq(#results, 0, "stale completion ignored")
pending[2](nil, "error")
eq(#results, 1, "failed estimate completes once")
eq(results[1][2], true, "failed estimate starts fallback")
pending[2](nil, "error")
eq(#results, 1, "completion is once only")
RP.Abort()
local handed, response = 0, nil
ns.ShortestPath.Start = function(_, _, done)
    handed = handed + 1
    response = done
    return function() cancelled = cancelled + 1 end
end
_G.C_QuestLog.GetLogIndexForQuestID = function() return nil end
pending = {}
ns.ShortestPath.Start = function(_, _, done)
    handed = handed + 1
    response = done
    return function() cancelled = cancelled + 1 end
end
results = {}
RP.PlanSources({ "x" }, {}, function(msg, didStart) results[#results + 1] = { msg, didStart } end)
local planned = RP.Plan(RP.Collect({ "x" }), {})
pending[#pending](planned)
eq(handed, 1, "ordered plan enters ownership gate")
eq(#results, 0, "wait for ownership decision")
assert(response)(false, "declined")
eq(#results, 1, "decline starts fallback")
eq(results[1][2], true)
RP.Abort()
local update, submitted
Stub({
    CreateFrame = function() return { SetScript = function(_, _, fn) update = fn end } end,
    InCombatLockdown = function() return false end,
    ShortestPathForever = { API = {
        version = 1,
        Estimate = function() return 60 end,
        NavigateRoute = function(_, stops) submitted = stops; return true end,
        CurrentStop = function() return nil, "none" end,
        Journey = function() return nil, "none" end,
        JourneyState = function() return { busy = false } end,
        Cancel = function() return true end,
        Active = function() end,
        Ended = function() end,
        Subscribe = function() return function() end end,
    } },
})
addon("Features/TurnInRoute/ShortestPath.lua")
results = {}
RP.PlanSources({ "x" }, {}, function(msg, didStart) results[#results + 1] = { msg, didStart } end)
while update do update() end
eq(results[1][2], true, "real SPF adapter starts route")
eq(submitted[1].title, "Nia")
ok(entries[1].stop.zone == "Zone", "zone rendered")
ok(entries[1].quests[1].title == "Q1", "quest rendered")
local saved = charStore.turnInRoute.route
local stop = saved.legs[1].stop
eq(stop.kind, "stop"); eq(stop.zone, "Zone")
eq(stop.wx, 500); eq(stop.wy, 500); eq(stop.instance, 0)
eq(stop.quests[1], "Q1"); eq(stop.questIds[1], 1)
eq(saved.start.kind, "start"); eq(saved.start.wx, 0); eq(saved.start.wy, 0); eq(saved.start.instance, 0)
RP.Abort()
RP.Abort()
ns.ShortestPath = nil
for k, savedGlobal in pairs(touched) do _G[k] = savedGlobal[1] end
