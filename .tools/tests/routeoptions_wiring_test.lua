_G.LibStub = _G.LibStub or function() return { New = function() return { char = {}, global = {}, profile = { features = {} } } end } end
assert(setfenv(assert(loadfile(".tools/tests/routewiring_fixture.lua")), getfenv(1)))()
local RP = ns.RoutePlanner
_G.TomTom = nil
RP.RegisterSource("x", {
    title = "X", order = 1,
    collect = function()
        return { { name = "Nia", mapID = 1, x = 0.5, y = 0.5, quests = { "Q1" }, questIds = { 1 } } }
    end,
})
local loaded = { Questie = false, TomTom = false }
Stub({ C_AddOns = { IsAddOnLoaded = function(name) return loaded[name] == true end } })
local function Build()
    local ctx = {
        isForever = true, isLoaded = ns.AddonLoaded, title = function() end,
        settings = function() return { waypoints = "add" } end,
    }
    local good, result = pcall(ns.BuildOptionsTable, ns.features, { "TurnInRoute" }, ctx)
    ok(good, tostring(result))
    return result.args.TurnInRoute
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
local profile = { useHearth = true }
ns.GetSettings = function() return profile end
ns.Print = function() end
local plannedKeys, plannedSettings
RP.PlanSources = function(keys, settings) plannedKeys, plannedSettings = keys, settings; return "planned", false end
local routeOptions = routeSpec.options()
eq(routeOptions.useShortestPath, nil, "no Use Shortest Path option")
eq(routeOptions["way" .. "points"], nil, "the marks choice has one control, under General")
if not ns.features.Guidance then addon("Features/Guidance/Guidance.lua") end
local marks = ns.features.Guidance.options().routeMarks
eq(marks.arg.feature, "TurnInRoute"); eq(marks.arg.key, "waypoints", "it still stores in the Turn-in Route settings")
eq(ns.OptionsPageId("Guidance"), "general"); eq(ns.OptionsPageId("TurnInRoute"), "TurnInRoute")
eq(routeSpec.pageTitle, "Route"); eq(routeSpec.optional, nil, "no addon line stands in for the waypoint choice")
eq(routeSpec.defaults.useShortestPath, nil, "nor its default")
local marksOn = true
local realCan = ns.Waypoints.Can
ns.Waypoints.Can = function(cap) if cap == "marks" then return marksOn end return realCan(cap) end
profile.useHearth, profile.useTeleports, profile.waypoints = true, false, "replace"
local descriptions = {
    useHearth = "Let the route start with your hearthstone when it is bound, ready and faster.",
    useTeleports = "Let the route start with a known mage city teleport when you carry the Rune of Teleportation.",
    waypoints = "Add keeps the waypoints KLH already set. Replace clears KLH's own waypoints first; waypoints from other addons stay.",
}
ns.ShortestPath = { Available = function() return true end }
for _, key in ipairs({ "useHearth", "useTeleports" }) do
    eq(routeOptions[key].disabled, nil, key .. " is never disabled")
    eq(routeOptions[key].desc, descriptions[key], key .. " description has no Shortest Path hint")
end
eq(marks.disabled(), false, "waypoints enabled with a marks provider")
eq(marks.desc(), descriptions.waypoints)
eq(marks.name, "Route Waypoints", "the option names no addon")
eq(marks.values.add, "Add to KLH's waypoints")
eq(marks.values.replace, "Replace KLH's waypoints")
ok(not routeSpec.description:find("TomTom", 1, true), "the description names no addon")
ok(not routeSpec.help:find("TomTom", 1, true), "the help names no addon")
ns.ShortestPath = nil
local restores, originalRestore = 0, RP.RestorePosition
RP.RestorePosition = function() restores = restores + 1 end
routeSpec.onReset()
eq(restores, 1, "a profile switch or reset moves the route window to the profile's position")
RP.RestorePosition = originalRestore
eq(routeOptions.useHearth.get(), true, "hearth choice preserved")
eq(routeOptions.useTeleports.get(), false, "teleport choice preserved")
eq(marks.get(), "replace", "waypoint choice preserved")
routeOptions.useHearth.set(nil, false)
eq(profile.useHearth, false, "hearth option writes the profile")
marksOn = false
eq(marks.disabled(), true, "a provider without marks disables waypoints")
eq(marks.desc(), ns.Waypoints.ManyMarksReason(), "and gives the provider's reason")
ok(marks.desc():find("TomTom", 1, true), marks.desc())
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
    local restorePosition = RP.RestorePosition
    RP.RestorePosition = function() end
    routeSpec.onReset()
    RP.RestorePosition = restorePosition
    eq(fly.get(), true, "a profile reset turns auto-fly back on")
    profile = saved
end
do
    local terrain = assert(routeOptions.terrainPaths, "terrain option")
    eq(terrain.type, "toggle"); eq(terrain.name, "Follow walkable terrain")
    ok(terrain.desc:find("older estimate", 1, true), "the description says what off does")
    eq(routeSpec.defaults.terrainPaths, true, "terrain paths on by default")
    local strip = assert(routeOptions.stripStops, "strip stops option")
    eq(strip.type, "range"); eq(strip.min, 1); eq(strip.max, 8); eq(strip.step, 1)
    eq(routeSpec.defaults.stripStops, 4, "four stops by default")
    local saved = profile
    profile = setmetatable({}, { __index = routeSpec.defaults })
    eq(terrain.get(), true, "terrain paths read the default")
    terrain.set(nil, false)
    eq(profile.terrainPaths, false, "terrain paths write the profile")
    eq(terrain.get(), false)
    profile = setmetatable({}, { __index = routeSpec.defaults })
    eq(terrain.get(), true, "a profile reset turns terrain paths back on")
    profile = saved
end
routeSpec.launcher.onClick()
eq(plannedSettings, profile, "the launcher plans with the current profile")
profile = { useHearth = false }
routeSpec.launcher.onClick()
eq(assert(plannedSettings).useHearth, false, "a new profile reaches the planner")
eq(table.concat(assert(plannedKeys), ","), "quests,writs", "the launcher plans quests and writs, not every source")
RP.PlanSources, ns.Print = originalPlan, originalPrint
profile = {}

local group = Build()
ok(group.name:find("808080", 1, true), "group greyed")
ok(group.desc:find("^Requires:"), group.desc)
ok(group.desc:find("Questie", 1, true))
eq(group.args.requires.type, "description")
for key, arg in pairs(group.args) do
    if key ~= "requires" and key ~= "help" and key ~= "optional" and key ~= "uses_Guidance" then eq(arg.disabled, true, key .. " disabled") end
end
eq(group.args.waypoints, nil, "the Route page has no second waypoint control")
local uses = group.args.uses_Guidance
eq(uses.type, "description"); eq(uses.disabled, nil)
local text = uses.name()
ok(text:find("^Waypoints: ") and text:find(" (change under General).", 1, true), text)
eq(uses.merge, true, "the line joins the grey paragraph")
eq(type(group.args.useHearth.desc), "string"); ok(group.args.useHearth.reason:find("^Requires:"), "the gate is its tooltip reason")

loaded.Questie = true
group = Build()
eq(group.desc, ns.features.TurnInRoute.description, "Questie alone ungates the group")
eq(group.args.requires, nil)
do
    local d = group.args.useHearth.disabled
    if type(d) == "function" then d = d() end
    ok(not d, "useHearth is never disabled once Questie loads")
end
eq(group.name, "Route", "the page is named by what the user calls it")
text = marks.desc()
eq(text, ns.Waypoints.ManyMarksReason(), "without a marks provider the reason shows")
eq(marks.disabled(), true, "waypoint select greyed without a marks provider")

marksOn = true
text = marks.desc()
eq(type(text), "string"); ok(text:find("^Add keeps"), text)
eq(marks.disabled(), false)
profile = {}
marks.set(nil, "replace"); eq(profile.waypoints, "replace", "the General control writes the Turn-in Route setting")
eq(marks.get(), "replace"); profile = {}; eq(marks.get(), "add", "a profile reset reads add again")
ns.GetSettings = originalSettings
ns.Waypoints.Can = realCan

do
    local spCalls = {}
    local function Refuse(name) return function() spCalls[#spCalls + 1] = name; error(name .. " must not be called") end end
    ns.ShortestPath = { Available = function() return true end, Order = Refuse("Order"), Start = Refuse("Start") }
    _G.C_Map.GetBestMapForUnit = function() return 1 end
    _G.C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.2, 0.3 end } end
    Stub({ ShortestPathForever = { API = { version = 2, Estimate = Refuse("Estimate"), NavigateRoute = Refuse("NavigateRoute"),
        Navigate = Refuse("Navigate"), CurrentStop = function() return nil, "none" end } } })
    local results = {}
    local syncMessage, syncStarted = RP.PlanSources({ "x" }, { useShortestPath = true }, function(msg, didStart) results[#results + 1] = { msg, didStart } end)
    eq(#results, 1, "planning completes at once with Shortest Path present")
    eq(results[1][2], true, "and starts the planner's own route")
    eq(syncMessage, results[1][1], "the message is returned too"); eq(syncStarted, true)
    eq(#spCalls, 0, "Shortest Path is never asked to estimate, order or navigate")
    ok(not results[1][1]:find("Shortest Path", 1, true), results[1][1])
    ok(entries[1].stop.zone == "Zone", "zone rendered")
    ok(entries[1].quests[1].title == "Q1", "quest rendered")
    local saved = charStore.turnInRoute.route
    local stop = saved.legs[1].stop
    eq(stop.kind, "stop"); eq(stop.zone, "Zone")
    eq(stop.wx, 500); eq(stop.wy, 500); eq(stop.instance, 0)
    eq(stop.quests[1], "Q1"); eq(stop.questIds[1], 1)
    eq(saved.start.kind, "start"); eq(saved.start.wx, 0); eq(saved.start.wy, 0); eq(saved.start.instance, 0)
    eq(saved.shortestPath, nil, "a saved route has no shortestPath field")
    RP.Abort()
    ns.ShortestPath = nil
end
Cleanup()
