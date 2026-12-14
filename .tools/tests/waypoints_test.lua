local deferred
local printed = {}
ns.Print = function(m) printed[#printed + 1] = m end
ns.UI = { Defer = function(key, fn)
    if deferred then deferred[#deferred + 1] = { key = key, fn = fn } else fn() end
end }
local routeActive = false
ns.RoutePlanner = { Active = function() return routeActive end }
addon("Core/Waypoints.lua")
addon("Core/Guidance/TomTom.lua")
addon("Core/Guidance/Game.lua")
local Wp = ns.Waypoints

local saved = {}
for _, k in ipairs({ "TomTom", "C_AddOns", "C_Timer", "C_Map", "C_SuperTrack", "UiMapPoint", "OpenWorldMap" }) do saved[k] = { rawget(_G, k) } end

local timers = {}
_G.C_Timer = { After = function(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end }
local function RunTimers()
    local due = timers
    timers = {}
    for _, t in ipairs(due) do t.fn() end
end
_G.C_AddOns = { IsAddOnLoaded = function() return true end, GetAddOnMetadata = function() return "v4.5.0-release" end }
local opened, userPoint, superTracked = {}, nil, nil
_G.OpenWorldMap = function(m) opened[#opened + 1] = m end
_G.C_Map = { CanSetUserWaypointOnMap = function(m) return m ~= 999 end,
    SetUserWaypoint = function(p) userPoint = p end,
    GetUserWaypoint = function() return userPoint end, ClearUserWaypoint = function() userPoint = nil end }
_G.C_SuperTrack = { SetSuperTrackedUserWaypoint = function(on) superTracked = on end }
_G.UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m = m, x = x, y = y } end }

local added, existing, arrowEmpty = {}, {}, true
local function Key(m, x, y, t) return m .. ":" .. x .. ":" .. y .. ":" .. tostring(t) end
local tomtom = { callbacks = {}, registrations = 0 }
local validUids = {}
tomtom.AddWaypoint = function(_, m, x, y, o)
    local uid = { from = o.from, title = o.title }
    validUids[uid] = true
    added[#added + 1] = { m = m, x = x, y = y, opts = o, uid = uid }
    return uid
end
tomtom.RemoveWaypoint = function() end
tomtom.IsValidWaypoint = function(_, uid) return validUids[uid] == true end
tomtom.DefaultCallbacks = function() return { distance = {} } end
tomtom.SetCrazyArrow = function() end
tomtom.ClearCrazyArrowPoint = function() end
tomtom.WaypointExists = function(_, m, x, y, t) return existing[Key(m, x, y, t)] == true end
tomtom.IsCrazyArrowEmpty = function() return arrowEmpty end
tomtom.RegisterCallback = function(owner, event, fn)
    assert(type(owner) == "table", "listener table")
    tomtom.registrations = tomtom.registrations + 1
    tomtom.callbacks[event] = fn
end

local a = { mapID = 1, x = 0.1, y = 0.2, title = "A" }
local b = { mapID = 2, x = 0.3, y = 0.4, title = "B" }
local targets = { a, b }

_G.TomTom = nil
eq(#Wp.Unmarked(targets), 2, "without TomTom every target is unmarked")
Wp.AddAll(targets, "k"); eq(#added, 0, "without TomTom nothing is added")
Wp.Show(a, "A", { deferKey = "show" })
eq(userPoint and userPoint.m, 1, "without TomTom the user waypoint is set")
eq(superTracked, true, "and super-tracked")
eq(#opened, 0, "Show never opens the world map, which would taint it")
ok(printed[#printed]:find("A: marked with", 1, true), "it says what it marked")
userPoint = nil
Wp.Show({ mapID = 999, x = 0.5, y = 0.5 }, "X", { deferKey = "show" })
eq(userPoint, nil, "no user waypoint where the map does not allow one")
eq(#opened, 0)

_G.TomTom = tomtom
existing[Key(1, 0.1, 0.2, "A")] = true
local open = Wp.Unmarked(targets)
eq(#open, 1, "a target already a waypoint is skipped"); eq(open[1], b)
Wp.AddAll(targets, "k")
eq(#added, 1, "AddAll skips existing waypoints"); eq(added[1].m, 2)
eq(added[1].opts.crazy, false, "AddAll never takes the arrow")
eq(added[1].opts.from, "KlausisLittleHelpers"); eq(added[1].opts.persistent, false)
eq(added[1].opts.title, "B")

added, existing = {}, {}
local done = 0
Wp.AddAll(targets, "k", function() done = done + 1 end)
eq(#added, 2); eq(done, 0, "onDone runs only after a deferred add")
deferred = {}
Wp.AddAll(targets, "combat", function() done = done + 1 end)
eq(#added, 2, "in combat nothing is added yet"); eq(deferred[1].key, "combat")
existing[Key(1, 0.1, 0.2, "A")] = true
deferred[1].fn(); deferred = nil
eq(#added, 3, "the deferred add re-checks existing waypoints"); eq(done, 1, "and calls onDone")

added, existing = {}, {}
Wp.Show(b, "B", { deferKey = "show" })
eq(added[1].opts.crazy, true, "Show takes a free arrow"); eq(added[1].opts.title, "B")
routeActive = true
Wp.Show(a, "A", { deferKey = "show" })
eq(added[2].opts.crazy, false, "Show leaves the arrow to an active route")
routeActive, arrowEmpty = false, false
Wp.Show({ mapID = 3, x = 0.1, y = 0.1 }, "C", { deferKey = "show" })
eq(added[3].opts.crazy, false, "Show leaves a busy TomTom arrow alone")
arrowEmpty = true
existing[Key(2, 0.3, 0.4, "B")] = true
Wp.Show(b, "B", { deferKey = "show" })
eq(#added, 3, "Show adds no duplicate"); eq(#opened, 0)
deferred = {}
Wp.Show(a, "A", { deferKey = "mykey" })
eq(deferred[1].key, "mykey", "Show defers under its key"); deferred = nil

local okAdd, errAdd = pcall(Wp.AddAll, targets)
eq(okAdd, false, "AddAll without a defer key raises")
ok(tostring(errAdd):find("deferKey", 1, true), "naming the missing defer key")
local okShow, errShow = pcall(Wp.Show, a, "A", {})
eq(okShow, false, "Show without a defer key raises")
ok(tostring(errShow):find("deferKey", 1, true), "naming the missing defer key")
eq(select(1, pcall(Wp.Show, a, "A")), false, "Show without opts raises")

local calls = { one = 0, two = 0 }
Wp.OnChanged("one", function() calls.one = calls.one + 1 end)
Wp.Unmarked(targets)
local pairCount = tomtom.registrations
eq(pairCount, 4, "one set of TomTom callbacks")
Wp.OnChanged("two", function() calls.two = calls.two + 1 end)
Wp.Unmarked(targets); Wp.AddAll(targets, "k")
eq(tomtom.registrations, pairCount, "a second owner adds no TomTom callbacks")
timers = {}
tomtom.callbacks.WaypointAdded("WaypointAdded", {})
tomtom.callbacks.WaypointRemoved("WaypointRemoved", {})
eq(calls.one, 0, "owners wait for the next frame")
eq(#timers, 2, "one timer per owner"); eq(timers[1].delay, 0)
RunTimers()
eq(calls.one, 1, "two events in one frame call each owner once"); eq(calls.two, 1)
tomtom.callbacks.WaypointRemoved("WaypointRemoved", {}); RunTimers()
eq(calls.one, 2, "the next frame calls again")

local late
late = { AddWaypoint = tomtom.AddWaypoint, RemoveWaypoint = tomtom.RemoveWaypoint, IsValidWaypoint = tomtom.IsValidWaypoint, DefaultCallbacks = tomtom.DefaultCallbacks, SetCrazyArrow = tomtom.SetCrazyArrow, ClearCrazyArrowPoint = tomtom.ClearCrazyArrowPoint, IsCrazyArrowEmpty = tomtom.IsCrazyArrowEmpty, callbacks = {}, registrations = 0, RegisterCallback = function(_, event, fn)
    late.registrations = late.registrations + 1
    late.callbacks[event] = fn
end }
_G.TomTom = late
Wp.Unmarked(targets)
eq(late.registrations, 4, "a TomTom table loaded later is watched too")

local infoCalls, secretMap = 0, {}
_G.issecretvalue = function(v) return v == secretMap end
_G.C_Map = { GetMapInfo = function(id)
    infoCalls = infoCalls + 1
    if id == 10 then return { mapID = 10 } end
    if id == 20 then return secretMap end
end }
eq(Wp.MapKnown(10), true); eq(Wp.MapKnown(11), false)
eq(Wp.MapKnown(10), true); eq(Wp.MapKnown(11), false)
eq(infoCalls, 2, "map knowledge is asked once per map")
local secretInfo = true
_G.C_Map.GetMapInfo = function(id)
    infoCalls = infoCalls + 1
    if id == 10 then return { mapID = 10 } end
    if id == 20 and secretInfo then return secretMap end
end
infoCalls = 0
eq(Wp.MapKnown(20), true, "a secret map info counts as known for that call")
secretInfo = false
eq(Wp.MapKnown(20), false, "a secret map info is not cached")
eq(infoCalls, 2, "the map is asked again after a secret answer")
eq(Wp.MapKnown(secretMap), false, "a secret map id is unknown"); eq(Wp.MapKnown(nil), false)
_G.issecretvalue = nil

for k, v in pairs(saved) do _G[k] = v[1] end
