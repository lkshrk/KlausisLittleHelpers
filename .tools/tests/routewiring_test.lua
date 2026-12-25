_G.LibStub = _G.LibStub or function() return { New = function() return { char = {}, global = {}, profile = { features = {} } } end } end
assert(setfenv(assert(loadfile(".tools/tests/routewiring_fixture.lua")), getfenv(1)))()
local RP = ns.RoutePlanner
_G.TomTom = TomTom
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
eq(charStore.turnInRoute.route.waypoints, true, "a route planned without a marks provider still wants marks")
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
eq(winOpts.onStop, RP.ConfirmStop)
eq(type(winOpts.onSettings), "function")
RP.RegisterSource("all-failed-test", { title = "Broken source", collect = function() error("unavailable") end })
local failedMessage = RP.PlanSources({ "all-failed-test" }, {})
eq(failedMessage, "Couldn't read quests from Broken source.", "failed collection returns the actual error")
RP.RegisterSource("empty-window-test", { collect = function() return {} end })
eq(RP.PlanSources({ "empty-window-test" }, {}), "Nothing to turn in.", "an empty plan says so")
eq(shown, false, "empty planning leaves the strip hidden")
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

Cleanup()
