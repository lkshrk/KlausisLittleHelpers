local planned, printed, ready = nil, {}, true
ns.UI = { Defer = function(_, fn) fn() end }
ns.Print = function(m) printed[#printed + 1] = m end
ns.GetSettings = function(k) return { key = k } end
local charData = { repFinder = {} }
ns.CharData = function(key) return charData[key] end
local sources = {}
ns.RouteSources = { CancelPlanning = function() end }
ns.RoutePlanner = { Ready = function() return ready end, RegisterSource = function(k, s) sources[k] = s end,
    PlanSources = function(keys, _, done) planned = { keys = keys, stops = sources[keys[1]].collect() }; done("Route: 1 quest giver, about 3 min.", true) end }
addon("Features/RepFinder/Givers.lua"); addon("Features/RepFinder/Route.lua")
local R = ns.RepFinder
R.RegisterRouteSource(); eq(sources.repfinder.kind, "pickup"); eq(sources.repfinder.hidden, true); eq(sources.repfinder.noun[2], "quest givers")
eq(type(sources.repfinder.refresh), "function", "pickup source can refresh")
eq(sources["repfinder-turnin"].refresh, nil, "turn-ins cannot refresh as pickups")
local giver = { name = "Lorekeeper Lydros", zone = "Dire Maul", mapID = 236, x = 0.5, y = 0.5, npcId = 14368 }
local hint = { text = "t", entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance" } }
local open = { id = 7, name = "Libram", level = "52", giver = giver, canStart = true, hint = hint }
R.view = { faction = 576 }
local said
R.RouteQuest({ id = 8, giver = giver, canStart = false }); eq(planned, nil, "blocked quests do not route")
local attached
R.window = { IsShown = function() return true end }
ns.RoutePlanner.AttachRepFinder = function(parent) attached = parent end
R.RouteQuest(open, function(m) said = m end)
eq(attached, R.window, 'successful route attaches to visible Rep Finder')
local pending, visible = nil, true
local hooks = {}
R.window = { IsShown = function() return visible end, HookScript = function(_, event, fn) hooks[event] = fn end }
ns.RoutePlanner.PlanSources = function(_, _, done) pending = done end
attached = nil; R.RouteQuest(open)
visible = false; hooks.OnHide(R.window); visible = true; pending('started', true)
eq(attached, nil, 'closing and reopening before planning completes does not attach')
local dragVersion = 0
ns.RoutePlanner.PlacementIntent = function() return dragVersion end
attached = nil; R.RouteQuest(open); dragVersion = dragVersion + 1; pending('started', true)
eq(attached, nil, 'dragging route during planning prevents attachment')
ns.RoutePlanner.PlanSources = function(keys, _, done) planned = { keys = keys, stops = sources[keys[1]].collect() }; done('Route: 1 quest giver, about 3 min.', true) end
R.window = nil
eq(planned.keys[1], "repfinder", "a pickup route keeps the quest giver source"); eq(planned.stops[1].entrance.mapID, 1444); eq(planned.stops[1].pickup, true)
eq(planned.stops[1].levels[1], 52); eq(charData.repFinder.routeFactions[1], 576)
local planSuccess = ns.RoutePlanner.PlanSources
ns.RoutePlanner.PlanSources = function(keys, _, done) sources[keys[1]].collect(); done("unreachable", false) end
R.view.faction = 529; R.RouteQuest(open)
eq(charData.repFinder.routeFactions[1], 576, "failed replacement keeps the active route faction")
R.view.faction = 576; ns.RoutePlanner.PlanSources = planSuccess
eq(said, "Route: 1 quest giver, about 3 min."); eq(#sources.repfinder.collect(), 0, "stops are cleared after collecting")
local fm = { groups = { zones = { { quests = { open, { id = 9, name = "Other", giver = giver, canStart = false } } } },
    repeatable = { { id = 10, giver = giver, canStart = true, repeatable = true } }, later = {} } }
R.RouteAll(fm); eq(#planned.stops, 1, "only available zone quests")
local started, starts, intent = nil, 0, 1
ns.RoutePlanner.Intent = function() return intent end
R.index = nil
R.StartIndex = function(cb) if not R.building then starts = starts + 1; R.building = true end; started = cb end
local previous = planned
sources.repfinder.refresh(); sources.repfinder.refresh()
eq(starts, 1, "index starts only once while building"); eq(planned, previous, "no route before indexing")
R.index = {}; R.building = false
local second = { id = 12, name = "Second", giver = giver, canStart = true, questLevel = 43 }
R.BuildModel = function() return { byId = { [576] = { groups = { zones = { { quests = { open, second } } } } } } } end
intent = 2; started(); eq(planned, previous, "changed route intent cancels deferred refresh")
R.index = nil; R.building = false; sources.repfinder.refresh(); R.index = {}; R.building = false
started(); eq(#planned.stops, 2, "index callback refills pickup route")
eq(planned.keys[1], "repfinder"); eq(planned.stops[2].levels[1], 43)
charData.repFinder.routeFactions = { 529 }
ns.RouteState = { Saved = function() return { legs = { { stop = { questIds = { 7 } } } } } end }
R.index = { [576] = { 7 }, [529] = { 99 } }
R.BuildModel = function() return { byId = { [576] = fm } } end
sources.repfinder.refresh(); eq(#planned.stops, 1, "legacy quest identifies faction despite stale context")
charData.repFinder.routeFactions = nil
R.index = { [576] = { 7 }, [529] = { 7 } }
previous = planned; sources.repfinder.refresh(); eq(planned, previous, "ambiguous legacy route is not replaced")
ok(printed[#printed]:find("Rep Finder", 1, true), "ambiguous legacy route explains how to restart")
charData.repFinder.routeFactions = { 576 }
ns.RouteState.Saved = function() return { faction = 576, legs = {} } end
R.BuildModel = function() return { loading = true, byId = {} } end
previous = planned
sources.repfinder.refresh(); eq(planned, previous, "loading model preserves the route")
R.BuildModel = function() return { notice = "unavailable" } end
sources.repfinder.refresh(); eq(planned, previous, "notice preserves the route")
ok(printed[#printed]:find("unavailable", 1, true), "notice is reported")
R.BuildModel = function() error("model failed") end
sources.repfinder.refresh(); eq(planned, previous, "model error preserves the route")
ok(printed[#printed]:find("model failed", 1, true), "model error is reported")
local otherCharacter = { repFinder = { routeFactions = { 999 } } }
local firstCharacter = charData
charData = otherCharacter
R.BuildModel = function() return { byId = { [576] = fm } } end
eq(#R.RefillStops(), 0, "refresh reads the current character's factions")
charData = firstCharacter
eq(#R.RefillStops(), 1, "returning to the character restores its factions")
local finisher = { name = "Isillien", zone = "Eastern Plaguelands", mapID = 1423, x = 0.4, y = 0.6, npcId = 14368 }
planned = nil; R.RouteQuest({ id = 20, name = "Logged", inProgress = true, giver = giver }); eq(planned, nil, "no finisher, no route")
R.RouteQuest({ id = 21, name = "Dawn's Gambit", inProgress = true, giver = giver, finisher = finisher, hint = hint })
eq(planned.stops[1].name, "Isillien", "an in-progress quest routes to its finisher"); eq(planned.stops[1].mapID, 1423)
eq(planned.keys[1], "repfinder-turnin", "a finisher route plans through the turn-in source")
eq(sources["repfinder-turnin"].hidden, true); eq(sources["repfinder-turnin"].noun[1], "turn-in", "its message counts turn-ins")
eq(sources["repfinder-turnin"].noun[2], "turn-ins"); eq(sources["repfinder-turnin"].title, "Rep Finder")
eq(planned.stops[1].questIds[1], 21); eq(planned.stops[1].quests[1], "Dawn's Gambit"); eq(planned.stops[1].zone, "Eastern Plaguelands")
eq(planned.stops[1].pickup, nil, "a turn-in stop is no pickup"); eq(planned.stops[1].entrance, nil, "the giver's hint does not ride on the finisher stop")
eq(R.RouteNpc({ inProgress = true, giver = giver, finisher = finisher }), finisher); eq(R.RouteNpc({ inProgress = true, giver = giver }), nil)
eq(R.RouteNpc({ canStart = true, giver = giver, finisher = finisher }), giver); eq(R.RouteNpc({ canStart = false, giver = giver }), nil); eq(R.RouteNpc(nil), nil)
ready = false; planned = nil; R.RouteQuest(open); eq(planned, nil); eq(printed[#printed], "Rep Finder: routes aren't available right now.")
local opened, waypoint, user
local defer = ns.UI.Defer
local saved = { rawget(_G, "OpenWorldMap"), rawget(_G, "TomTom"), rawget(_G, "C_Map"), rawget(_G, "UiMapPoint"), rawget(_G, "C_SuperTrack") }
local good, problem = pcall(function()
    local known, uids, removed, tracked = { [236] = true, [1444] = true }, 0, {}, nil
    _G.OpenWorldMap = function(id) opened = id end
    _G.TomTom = { AddWaypoint = function(_, m, x, y, o) waypoint = { m, x, y, o.title }; uids = uids + 1; return "uid" .. uids end,
        RemoveWaypoint = function(_, uid) removed[#removed + 1] = uid end }
    _G.C_Map = { GetMapInfo = function(m) return known[m] and {} or nil end }
    eq(R.ShowOnMap(open), "Showing Lorekeeper Lydros on the map."); eq(opened, 236); eq(waypoint[4], "Lorekeeper Lydros")
    eq(#removed, 0, "nothing to remove before the first waypoint")
    R.ShowOnMap(open); eq(removed[1], "uid1", "the previous map waypoint is removed"); eq(#removed, 1)
    known[236] = nil
    eq(R.ShowOnMap(open), "Showing Dire Maul entrance on the map.", "a giver on a missing map shows its entrance")
    eq(opened, 1444); eq(waypoint[1], 1444); eq(waypoint[2], 0.59); eq(waypoint[3], 0.45); eq(removed[2], "uid2")
    eq(waypoint[4], "Dire Maul entrance (for Lorekeeper Lydros)", "the entrance waypoint names its giver")
    known[1444] = nil; opened, waypoint = nil, nil
    eq(R.ShowOnMap(open), "Can\'t show Lorekeeper Lydros on the map.", "an entrance on a missing map is no entrance")
    eq(opened, nil); eq(waypoint, nil); eq(#removed, 2)
    known[1444] = true
    opened, waypoint = nil, nil
    eq(R.ShowOnMap({ id = 2, giver = giver }), "Can\'t show Lorekeeper Lydros on the map.")
    eq(opened, nil, "no map and no entrance opens nothing"); eq(waypoint, nil); eq(#removed, 2)
    known[236] = true
    _G.TomTom = nil
    local canSet = true
    _G.C_Map = { GetMapInfo = function(m) return known[m] and {} or nil end, CanSetUserWaypointOnMap = function() return canSet end,
        SetUserWaypoint = function(p) user = p end }
    _G.UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m, x, y } end }
    _G.C_SuperTrack = { SetSuperTrackedUserWaypoint = function(on) tracked = on end }
    R.ShowOnMap(open); eq(user[1], 236); eq(tracked, true, "the user waypoint is supertracked")
    user, tracked, opened, canSet = nil, nil, nil, false
    R.ShowOnMap(open); eq(user, nil, "no user waypoint where the map forbids one"); eq(tracked, nil); eq(opened, 236)
    eq(R.ShowOnMap({ id = 1 }), nil, "no giver, no map")
    known[1423] = true; opened = nil
    local going = { id = 22, giver = giver, finisher = finisher, inProgress = true, hint = hint }
    eq(R.ShowOnMap(going), "Showing Isillien on the map.", "an in-progress quest shows its finisher"); eq(opened, 1423)
    known[1423] = nil; opened = nil
    eq(R.ShowOnMap(going), "Can\'t show Isillien on the map.", "the giver's entrance is not the finisher's"); eq(opened, nil)
    local hints = ns.Data and ns.Data.RepHints
    ns.Data = ns.Data or {}; ns.Data.RepHints = { [finisher.npcId] = { entrance = { mapID = 1444, x = 0.1, y = 0.2, name = "Scholomance entrance" } } }
    eq(R.ShowOnMap(going), "Showing Scholomance entrance on the map.", "a finisher on a missing map shows its own entrance"); eq(opened, 1444)
    ns.Data.RepHints = hints
    known[1423] = true; opened = nil
    eq(R.ShowOnMap({ id = 23, giver = giver, inProgress = true }), "Showing Lorekeeper Lydros on the map.", "no known finisher keeps the giver"); eq(opened, 236)
    eq(R.ShowOnMap({ id = 24, giver = giver, finisher = finisher, canStart = true }), "Showing Lorekeeper Lydros on the map.", "a quest not in progress keeps the giver")
    local queued
    ns.UI.Defer = function(_, fn) queued = fn end
    opened = nil
    eq(R.ShowOnMap(open), "The map opens after combat.", "in combat the map waits")
    eq(opened, nil); queued(); eq(opened, 236, "the queued map opens after combat")
end)
ns.UI.Defer = defer
_G.OpenWorldMap, _G.TomTom, _G.C_Map, _G.UiMapPoint, _G.C_SuperTrack = saved[1], saved[2], saved[3], saved[4], saved[5]
if not good then error(problem, 0) end

local stop = R.StopFor(open)
eq(stop.name, "Lorekeeper Lydros"); eq(stop.mapID, 236); eq(stop.x, 0.5); eq(stop.y, 0.5)
eq(stop.quests[1], "Libram"); eq(stop.questIds[1], 7)
eq(stop.zone, "Dire Maul", "the giver's zone rides on the stop for the route list")
eq(stop.entrance, hint.entrance, "the hint's entrance rides on the stop")
eq(stop.hint, "t", "the hint text rides on the stop")
local plain = R.StopFor({ id = 11, name = "Plain", giver = giver })
eq(plain.entrance, nil); eq(plain.hint, nil, "no hint, no entrance or note")
eq(R.StopFor({ id = 12 }), nil, "no giver, no stop")

ready = true; planned = nil
R.RouteStops({}, function() error("no route for an empty list") end); eq(planned, nil, "an empty list does not route")
R.RouteAll({ groups = { zones = {}, repeatable = {}, later = {} } }); eq(planned, nil, "nothing to route")
eq(charData.repFinder.routeFactions[1], 576, "empty RouteAll preserves existing route context")
R.HintFor = function(g) return g == giver and hint or nil end
local said2
R.RoutePrereq({ questId = 151, need = "Of Friend and Fur", giver = giver, routable = true }, function(m) said2 = m end)
eq(#planned.stops, 1, "a prerequisite routes one stop"); eq(planned.stops[1].questIds[1], 151); eq(planned.stops[1].quests[1], "Of Friend and Fur")
eq(planned.stops[1].entrance, hint.entrance, "with its giver's hint"); eq(said2, "Route: 1 quest giver, about 3 min.")
planned = nil
R.RoutePrereq({ questId = 151, need = "x", giver = giver, routable = false }); eq(planned, nil, "an unroutable prerequisite does not route")
R.RoutePrereq({ questId = 151, need = "x", routable = true }); eq(planned, nil, "no giver, no route")
R.RoutePrereq(nil); eq(planned, nil)

ns.RouteWaypoints = { Has = function() return false end }
ns.RoutePause = {}
ns.RouteTravel = { Plan = function(stops) return { count = #stops, unknown = 0, route = {}, routed = 0, total = 0 } end }
addon("Features/TurnInRoute/RouteSources.lua")
local Src = ns.RouteSources
local shown
ns.RoutePlanner = {
    RegisterSource = Src.Register, PlanSources = Src.PlanSources, Intent = Src.Intent, Ready = function() return true end,
    Active = function() return false end, ShowEmpty = function(kind, keys) shown = { kind = kind, key = keys[1] } end,
}
ns.RouteState.Meta = function() return {} end
R.RegisterRouteSource()
R.index = {}
ns.RouteState.Saved = function() return nil end
R.BuildModel = function() return { byId = {} } end
R.RefreshPickups()
eq(printed[#printed], "No quests to pick up.", "real planner prints pickup empty message")
eq(shown.kind, "pickup"); eq(shown.key, "repfinder")
local beforeIntent = Src.Intent()
Src.CancelPlanning()
ok(Src.Intent() ~= beforeIntent, "stopping invalidates deferred refresh intent")
beforeIntent = Src.Intent()
R.RefreshPickups()
ok(Src.Intent() ~= beforeIntent, "a new plan invalidates deferred refresh intent")
local orderReply, activeRoute, routeStarts = nil, {}, 0
local settings = { useShortestPath = true }
ns.GetSettings = function() return settings end
ns.RoutePlanner.Active = function() return true end
ns.RoutePlanner.Start = function() routeStarts = routeStarts + 1; activeRoute = {} end
ns.RouteState.SetMeta = function() end
ns.RouteTravel.Plan = function(stops) return { count = #stops, unknown = 0, route = { {} }, routed = 1, total = 1, unreachable = 0 } end
ns.ShortestPath = { Available = function() return true end,
    Order = function(_, _, reply) orderReply = reply; return function() end end }
local oldMap, oldQuestLog = _G.C_Map, _G.C_QuestLog
_G.C_Map = { GetBestMapForUnit = function() return 1 end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end }
_G.C_QuestLog = { GetLogIndexForQuestID = function() return nil end }
R.RouteStops({ R.StopFor(open) })
ok(orderReply, "ordering is pending before refresh")
local oldRoute = activeRoute
R.BuildModel = function() return { loading = true } end
R.RefreshPickups()
orderReply(nil)
eq(routeStarts, 0, "failed refresh invalidates the pending ordering callback")
eq(activeRoute, oldRoute, "failed refresh preserves the active route")
R.RouteStops({ R.StopFor(open) })
local waitingOrder = orderReply
R.index = nil; R.building = false
R.RefreshPickups()
waitingOrder(nil)
eq(routeStarts, 0, "index wait invalidates the pending ordering callback")
eq(activeRoute, oldRoute, "index wait preserves the active route")
_G.C_Map, _G.C_QuestLog = oldMap, oldQuestLog

local realPlan = ns.RoutePlanner.PlanSources
ns.RoutePlanner.PlanSources = function() end
R.RouteStops({ R.StopFor(open) })
eq(#Src.Collect({ "repfinder-turnin" }), 0, "turn-in source cannot consume pickup stops")
eq(#Src.Collect({ "repfinder" }), 1, "pickup source retains its stops")
R.RouteStops({ R.TurnInStopFor({ id = 21, name = "Turn in", finisher = finisher }) })
eq(#Src.Collect({ "repfinder" }), 0, "pickup source cannot consume turn-in stops")
eq(#Src.Collect({ "repfinder-turnin" }), 1, "turn-in source retains its stops")
ns.RoutePlanner.PlanSources = realPlan
