local TT = dofile(".tools/tests/tomtom_stub.lua")
local printed = {}
ns.UI = { Defer = function(_, fn) fn() end }
ns.Print = function(m) printed[#printed + 1] = m end
ns.GetSettings = function(k) return { key = k } end
local sources = {}
ns.RoutePlanner = { Ready = function() return true end, RegisterSource = function(k, s) sources[k] = s end, Active = function() return false end }
local function FreshMaps() addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Core/Guidance/Game.lua") end
addon("Features/RepFinder/Givers.lua"); addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Core/Guidance/Game.lua"); addon("Features/RepFinder/Map.lua")
local R = ns.RepFinder
for _, name in ipairs({ "RouteAll", "RouteAllStops", "RouteQuest", "RoutePrereq", "RouteStops", "RefreshPickups", "RefillStops",
    "DropStops", "StopFor", "TurnInStopFor", "DropStopFor", "RouteNpc", "RegisterRouteSource" }) do
    eq(R[name], nil, "no Rep Finder route code: " .. name)
end
eq(next(sources), nil, "the Rep Finder registers no route source")
local giver = { name = "Lorekeeper Lydros", zone = "Dire Maul", mapID = 236, x = 0.5, y = 0.5, npcId = 14368 }
local hint = { text = "t", entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance" } }
local open = { id = 7, name = "Libram", level = "52", giver = giver, canStart = true, hint = hint }
local finisher = { name = "Isillien", zone = "Eastern Plaguelands", mapID = 1423, x = 0.4, y = 0.6, npcId = 14368 }
local scaldaron = { name = "Scaldaron", zone = "Riverglades", mapID = 2557, x = 0.31, y = 0.73, npcId = 263141 }
local head = { id = 271612, name = "Head of Scaldaron", have = 0 }
local hunt = { id = 95935, name = "Hail the Dragonslayer", level = 36, startItem = head, dropFrom = scaldaron, awaitsItem = true }
eq(R.MapNpc({ inProgress = true, giver = giver, finisher = finisher }), finisher, "the map pin marks the finisher of a quest in the log")
eq(R.MapNpc({ inProgress = true, giver = giver }), giver, "no known finisher keeps the giver")
eq(R.HasTomTom, nil, "the TomTom alias is gone")
eq(R.MapNpc(hunt), scaldaron, "the map pin targets the drop NPC"); eq(R.MapNpc({ startItem = head }), nil)
eq(R.MapNpc({ startItem = head, dropFrom = { name = "Nowhere" } }), nil, "an unlocated drop NPC has no map target")
eq(R.MapNpc({ giver = giver, dropFrom = scaldaron }), giver, "a giver comes before a drop"); eq(R.MapNpc(nil), nil)
local opened, waypoint, user
local function Record()
    local show = ns.Waypoints.Show
    ns.Waypoints.Show = function(point, title, opts)
        show(point, title, opts)
        ns.UI.Defer("record", function() opened = point.mapID end)
    end
end
local Reload = FreshMaps
FreshMaps = function() Reload(); Record() end
Record()
local defer = ns.UI.Defer
local saved = { nil, rawget(_G, "TomTom"), rawget(_G, "C_Map"), rawget(_G, "UiMapPoint"), rawget(_G, "C_SuperTrack") }
local good, problem = pcall(function()
    local known, removed, tracked = { [236] = true, [1444] = true }, {}, nil
    local marks, arrowEmpty, routeActive, added, uids = {}, true, false, 0, {}
    local function Key(m, x, y, t) return m .. ":" .. x .. ":" .. y .. ":" .. tostring(t) end
    _G.TomTom = TT({
        AddWaypoint = function(_, m, x, y, o)
            waypoint = { m, x, y, o.title, crazy = o.crazy, from = o.from, persistent = o.persistent }
            marks[Key(m, x, y, o.title)] = true; added = added + 1
            local uid = { m, x, y }
            uids[#uids + 1] = uid
            return uid
        end,
        WaypointExists = function(_, m, x, y, t) return marks[Key(m, x, y, t)] == true end,
        IsCrazyArrowEmpty = function() return arrowEmpty end,
        RemoveWaypoint = function(_, uid) removed[#removed + 1] = uid end })
    local active = ns.RoutePlanner.Active
    ns.RoutePlanner.Active = function() return routeActive end
    _G.C_Map = { GetMapInfo = function(m) return known[m] and {} or nil end }; FreshMaps()
    eq(R.CanShowOnMap(open), true, "a giver on a known map can be shown")
    eq(select("#", R.ShowOnMap(open)), 0, "showing on the map returns nothing"); eq(opened, 236); eq(waypoint[4], "Lorekeeper Lydros")
    eq(waypoint.from, "KlausisLittleHelpers"); eq(waypoint.persistent, false)
    eq(waypoint.crazy, true, "with no route and an empty arrow the arrow points at the new waypoint")
    opened, waypoint = nil, nil
    R.ShowOnMap(open)
    eq(waypoint, nil); eq(added, 1); eq(opened, 236, "the point is still shown"); eq(#removed, 0, "an existing waypoint is not added again, and none is removed")
    known[236] = nil; arrowEmpty = false; FreshMaps()
    eq(R.CanShowOnMap(open), true, "a giver on a missing map with a known entrance can be shown")
    R.ShowOnMap(open)
    eq(opened, 1444); eq(waypoint[1], 1444); eq(waypoint[2], 0.59); eq(waypoint[3], 0.45); eq(#removed, 0, "the earlier waypoint stays")
    eq(waypoint.crazy, false, "an arrow pointing elsewhere is kept"); eq(added, 2)
    eq(waypoint[4], "Lorekeeper Lydros via Dire Maul entrance", "the entrance waypoint names the NPC first")
    marks = {}; arrowEmpty = true; routeActive = true; known[236] = true; FreshMaps()
    R.ShowOnMap(open); eq(waypoint.crazy, false, "an active route keeps the arrow")
    routeActive = false; ns.RoutePlanner.Active = active; marks = {}; known[236] = nil; FreshMaps()
    R.ShowOnMap(open)
    known[1444] = nil; opened, waypoint = nil, nil; FreshMaps()
    eq(R.CanShowOnMap(open), false, "an entrance on a missing map is no entrance")
    R.ShowOnMap(open)
    eq(opened, nil); eq(waypoint, nil); eq(#removed, 0)
    known[1444] = true; FreshMaps()
    opened, waypoint = nil, nil
    eq(R.CanShowOnMap({ id = 2, giver = giver }), false, "a giver on a missing map without an entrance cannot be shown")
    R.ShowOnMap({ id = 2, giver = giver })
    eq(opened, nil, "no map and no entrance shows nothing"); eq(waypoint, nil); eq(#removed, 0)
    known[236] = true; FreshMaps()
    _G.TomTom = nil
    local canSet = true
    _G.C_Map = { GetMapInfo = function(m) return known[m] and {} or nil end, CanSetUserWaypointOnMap = function() return canSet end,
        SetUserWaypoint = function(p) user = p end, GetUserWaypoint = function() return user end }; FreshMaps()
    _G.UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m, x, y } end }
    _G.C_SuperTrack = { SetSuperTrackedUserWaypoint = function(on) tracked = on end }
    R.ShowOnMap(open); eq(user[1], 236); eq(tracked, true, "the user waypoint is supertracked")
    user, tracked, opened, canSet = nil, nil, nil, false
    R.ShowOnMap(open); eq(user, nil, "no user waypoint where the map forbids one"); eq(tracked, nil); eq(opened, 236)
    _G.C_Map.SetUserWaypoint = nil; FreshMaps()
    eq(ns.Waypoints.Provider(), nil, "no TomTom and no game waypoint: no provider")
    user, opened = nil, nil
    R.ShowOnMap(open); eq(opened, 236, "with no provider the pin errors on nothing"); eq(user, nil)
    _G.C_Map.SetUserWaypoint = function(p) user = p end; FreshMaps()
    opened = nil; R.ShowOnMap({ id = 1 }); eq(opened, nil, "no giver, nothing shown"); eq(R.CanShowOnMap({ id = 1 }), false); eq(R.CanShowOnMap(nil), false)
    eq(R.CanShowOnMap({ id = 1, giver = { name = "Unplaced" } }), false, "a giver without a map id cannot be shown")
    local pointless = { name = "Pointless", mapID = 236 }
    eq(R.CanShowOnMap({ id = 4, giver = pointless }), false, "a giver on a known map without coordinates cannot be shown")
    eq(R.CanShowOnMap({ id = 4, giver = pointless, hint = hint }), true, "it falls back to its entrance")
    local p, t = R.MapPoint(pointless, hint); eq(p.mapID, 1444); eq(t, "Pointless via Dire Maul entrance")
    local inside = { name = "Jereman", mapID = 1444, x = 0.1, y = 0.2, via = "Hyjal Summit entrance" }
    p, t = R.MapPoint(inside); eq(p, inside); eq(t, "Jereman via Hyjal Summit entrance", "a giver placed at its entrance says so")
    known[2557] = true; opened = nil; FreshMaps()
    R.ShowOnMap(hunt); eq(opened, 2557, "an item-started quest shows the drop NPC")
    opened = nil; R.ShowOnMap({ id = 3, startItem = head, dropFrom = { name = "Nowhere" } }); eq(opened, nil, "an unlocated drop shows nothing")
    eq(R.CanShowOnMap({ id = 3, startItem = head, dropFrom = { name = "Nowhere" } }), false)
    known[1423] = true; opened = nil; FreshMaps()
    local going = { id = 22, giver = giver, finisher = finisher, inProgress = true, hint = hint }
    R.ShowOnMap(going); eq(opened, 1423, "an in-progress quest shows its finisher")
    known[1423] = nil; opened = nil; FreshMaps()
    R.ShowOnMap(going); eq(opened, nil, "the giver's entrance is not the finisher's"); eq(R.CanShowOnMap(going), false)
    local hints = ns.Data and ns.Data.RepHints
    ns.Data = ns.Data or {}; ns.Data.RepHints = { [finisher.npcId] = { entrance = { mapID = 1444, x = 0.1, y = 0.2, name = "Scholomance entrance" } } }
    R.ShowOnMap(going); eq(opened, 1444, "a finisher on a missing map shows its own entrance"); eq(R.CanShowOnMap(going), true)
    ns.Data.RepHints = hints
    known[1423] = true; opened = nil; FreshMaps()
    R.ShowOnMap({ id = 23, giver = giver, inProgress = true }); eq(opened, 236, "no known finisher keeps the giver")
    opened = nil; R.ShowOnMap({ id = 24, giver = giver, finisher = finisher, canStart = true }); eq(opened, 236, "a quest not in progress keeps the giver")
    local queued
    ns.UI.Defer = function(_, fn) queued = fn end
    opened = nil
    R.ShowOnMap(open)
    eq(opened, nil, "in combat the waypoint waits"); queued(); eq(opened, 236, "the queued waypoint is set after combat")
end)
ns.UI.Defer = defer
_G.TomTom, _G.C_Map, _G.UiMapPoint, _G.C_SuperTrack = saved[2], saved[3], saved[4], saved[5]
if not good then error(problem, 0) end

local saved2 = { nil, rawget(_G, "TomTom"), rawget(_G, "C_Map") }
local points = {}
_G.TomTom = TT({ AddWaypoint = function(_, m, x, y, o) points[#points + 1] = { m, x, y, o.title }; return {} end,
    WaypointExists = function() return false end, IsCrazyArrowEmpty = function() return true end })
_G.C_Map = { GetMapInfo = function(m) return (m == 236 or m == 1444) and {} or nil end }; FreshMaps()
R.HintFor = function(g) return g == giver and hint or nil end
eq(R.CanShowPrereqOnMap({ questId = 151, need = "Of Friend and Fur", giver = giver, mappable = true }), true)
eq(select("#", R.ShowPrereqOnMap({ questId = 151, need = "Of Friend and Fur", giver = giver, mappable = true })), 0)
eq(#points, 1, "a prerequisite adds a waypoint for its giver"); eq(points[1][1], 236); eq(points[1][4], "Lorekeeper Lydros")
local away = { name = "Away", mapID = 999, x = 0.2, y = 0.3, npcId = 1 }
R.HintFor = function(g) return g == away and hint or nil end
eq(R.CanShowPrereqOnMap({ questId = 152, need = "x", giver = away, mappable = true }), true, "a giver on a missing map shows its own entrance")
R.ShowPrereqOnMap({ questId = 152, need = "x", giver = away, mappable = true }); eq(points[2][1], 1444)
R.ShowPrereqOnMap({ questId = 151, need = "x" }); R.ShowPrereqOnMap(nil); eq(#points, 2, "no giver, nothing to show")
eq(R.CanShowPrereqOnMap({ questId = 151, need = "x" }), false); eq(R.CanShowPrereqOnMap(nil), false)
R.HintFor = function() return nil end
eq(R.CanShowPrereqOnMap({ questId = 152, need = "x", giver = away, mappable = true }), false, "no map and no entrance: nothing to mark")
R.ShowPrereqOnMap({ questId = 152, need = "x", giver = away, mappable = true }); eq(#points, 2)
_G.TomTom, _G.C_Map = saved2[2], saved2[3]
