assert(setfenv(assert(loadfile(".tools/tests/routeevents_fixture.lua")), getfenv(1)))()
local RP, Src, Mix, RR = ns.RoutePlanner, ns.RouteSources, ns.RouteMix, ns.RouteRows
local legs = ns.RouteState.legs
local errors = {}
Stub({ geterrorhandler = function() return function(err) errors[#errors + 1] = tostring(err) end end })

local clock = 0
local function Slow(on)
    _G.debugprofilestop = on and function() clock = clock + 3; return clock end or nil
end
local function Frames(limit)
    local n = 0
    while #timers > 0 and n < (limit or 500) do
        n = n + 1
        RunTimers()
    end
    return n
end
local function Ids()
    local ids = {}
    for _, leg in ipairs(legs) do
        if not leg.done then for _, id in ipairs(leg.stop.questIds) do ids[#ids + 1] = id end end
    end
    table.sort(ids)
    return table.concat(ids, ",")
end
local function Marks()
    local n = 0
    for _ in pairs(valid) do n = n + 1 end
    return n
end

local active, most, plans = 0, 0, 0
ns.RouteTravel.Plan = function(stops)
    active, plans = active + 1, plans + 1
    most = math.max(most, active)
    local plan = { count = 0, unknown = 0, routed = 0, unreachable = 0, route = {}, total = 0, start = Point("start", "Start", 0, 0) }
    for _, stop in ipairs(stops) do
        for _ = 1, 3 do ns.Async.Yield(true) end
        plan.count, plan.routed = plan.count + #stop.questIds, plan.routed + #stop.questIds
        for field, value in pairs(Point("stop", stop.name, stop.x, 0)) do stop[field] = value end
        plan.route[#plan.route + 1] = { stop = stop, steps = {}, time = 10 }
        plan.total = plan.total + 10
    end
    active = active - 1
    return plan
end

local stops, gone = {}, {}
local function Stops(key, ids)
    local list = {}
    for _, id in ipairs(ids) do list[#list + 1] = { name = key .. id, mapID = 1, x = id / 100, y = 0, quests = { "Q" .. id }, questIds = { id } } end
    stops[key] = list
end
local function Source(key, collect)
    RP.RegisterSource(key, { title = key, hidden = true, collect = collect or function() return stops[key] or {}, 0 end,
        done = function(id) return gone[id] == true end })
end
Source("a"); Source("b")
Source("slow", function()
    for _ = 1, 20 do ns.Async.Yield(true) end
    return stops.slow or {}, 0
end)
activeSettings = { waypoints = "add" }
timers = {}

Stops("a", { 1, 2, 3 })
Slow(true)
local said = {}
RP.AddSources({ "a" }, function(message) said[#said + 1] = message end)
eq(#legs, 0, "a plan does not finish in the frame it starts in")
ok(Src.Planning(), "the planner says it is planning")
eq(RP.View().planning, true, "and the route view shows it")
eq(RP.View(true).message.text, RR.PLANNING, "an empty route says it is planning")
local frames = Frames()
ok(frames >= 2, "the plan spreads over frames: " .. frames)
eq(Ids(), "1,2,3", "and then starts the route")
eq(#said, 1, "the plan reports once")
ok(not Src.Planning(), "planning ends with the plan")
eq(RP.View().planning, nil, "and the view drops the planning state")

Stops("b", { 4, 5 })
said = {}
most = 0
RP.AddSources({ "b" }, function(message) said[#said + 1] = "b:" .. message end)
ok(Src.Planning(), "a second plan runs as a job too")
RP.AddSources({ "a" }, function(message) said[#said + 1] = "a:" .. message end)
Stops("b", { 4, 5, 6 })
RP.AddSources({ "b" }, function(message) said[#said + 1] = "b2:" .. message end)
Frames()
eq(most, 1, "plans never run at the same time")
eq(Ids(), "1,2,3,4,5,6", "a plan asked for while one runs runs after it, with every source asked for")
eq(#said, 3, "every caller hears back: " .. table.concat(said, " | "))
eq(#errors, 0, "no errors: " .. table.concat(errors, " | "))

local order = {}
Src.Queue(function() for _ = 1, 10 do ns.Async.Yield(true) end; order[#order + 1] = "first" end)
Src.Queue(function() order[#order + 1] = "second" end)
eq(#order, 0, "a queued plan waits")
Frames()
eq(table.concat(order, ","), "first,second", "queued plans run in order")

Stops("a", { 7, 8, 9 })
said = {}
RP.Abort()
Stops("a", { 7, 8, 9 })
RP.AddSources({ "a" }, function(message) said[#said + 1] = message end)
ok(Src.Planning(), "planning")
RP.Abort()
ok(not Src.Planning(), "stopping cancels the plan")
Frames()
eq(#legs, 0, "and the cancelled plan never starts a route")
eq(#said, 0, "nor reports")

Stops("a", { 7, 8 })
RP.AddSources({ "a" }); Frames()
Stops("b", { 13 })
RP.AddSources({ "b" })
ok(Src.Planning() and #legs > 0, "adding to a running route")
RP.Abort()
Frames()
eq(#legs, 0, "stopping the route cancels the plan that adds to it")

Stops("slow", { 11, 12 })
RP.AddSources({ "slow" })
Frames()
eq(Ids(), "11,12", "a source whose collect yields plans inside the job")
eq(#errors, 0, "without an error: " .. table.concat(errors, " | "))

RP.Abort(); Frames()
Stops("a", { 21, 22, 23 })
RP.AddSources({ "a" })
gone[22] = true
Fire("QUEST_TURNED_IN", 22)
Frames()
eq(Ids(), "21,23", "a quest turned in while the plan ran is swept from the new route")
gone[22] = nil

local results
ns.Async.Run("KLH_GuardTest", function()
    results = { Mix.Guard(function() for _ = 1, 10 do ns.Async.Yield(true) end; return 5 end) }
end)
Frames()
eq(results and results[1], true, "a guarded call inside a job runs through its yields")
eq(results and results[2], 5, "and returns its value")
Slow(false)

RP.Abort(); Frames()
local base = Marks()
local route = { start = Point("start", "Start", 0, 0), route = {} }
for i = 1, 25 do route.route[i] = Leg("S" .. i, i / 100, { 100 + i }) end
Slow(true)
RP.Start(route, { waypoints = "add" })
local first = Marks() - base
ok(first > 0 and first < 50, "the first frame places only some of the 50 marks: " .. first)
ok(legs[1].uid ~= nil, "the first stop is marked at once")
Frames()
eq(Marks() - base, 50, "the other marks follow over the next frames")
for _, leg in ipairs(legs) do ok(leg.uid ~= nil and #leg.transit == 1, "leg " .. leg.number .. " is marked once") end

RP.Abort(); Frames()
eq(Marks(), base, "stopping removes the marks")
route.route = {}
for i = 1, 25 do route.route[i] = Leg("S" .. i, i / 100, { 200 + i }) end
RP.Start(route, { waypoints = "add" })
RP.Abort()
Frames()
eq(Marks(), base, "a route stopped while its marks are placed leaves none behind")

route.route = {}
for i = 1, 25 do route.route[i] = Leg("S" .. i, i / 100, { 300 + i }) end
RP.Start(route, { waypoints = "add" })
Frames()
local saved = ns.RouteState.Saved()
for _, leg in ipairs(legs) do leg.done = true end
wipe(legs)
for uid in pairs(valid) do valid[uid] = nil end
registry[1] = {}
charStore.turnInRoute.route = saved
RP.Restore()
local restored = Marks()
ok(restored > 0 and restored < 50, "a restore places only some marks in its frame: " .. restored)
Frames()
eq(Marks(), 50, "and the rest after it")
RP.Abort(); Frames()

Slow(false)
local draws, draw = 0, ns.RouteView.Draw
ns.RouteView.Draw = function(...) draws = draws + 1; return draw(...) end
local builds, points = 0, ns.RoutePath.Points
ns.RoutePath.Points = function(step, build)
    if build ~= false then builds, step.built = builds + 1, true end
    return step.built and { 0, 0, 1, 1 } or nil
end
local walk = { start = Point("start", "Start", 0, 0), route = { Leg("W", 0.5, { 61 }) } }
walk.route[1].steps = { { kind = "ground", from = Point("start", "Start", 0, 0), to = Point("stop", "W", 0.5, 0),
    path = { { wx = 0, wy = 0 }, { wx = 500, wy = 0 } } } }
RP.Start(walk, {})
eq(draws, 0, "a new route draws the map on the next frame")
Frames()
eq(draws, 1, "once for all its changes")
eq(builds, 1, "and builds its map paths in the background, even with the map closed")
ns.RouteView.Draw, ns.RoutePath.Points = draw, points
RP.Abort(); Frames()
Slow(true)

RP.RegisterSource("r", { title = "r", hidden = true, refresh = true, collect = function() return stops.r or {}, 0 end,
    done = function() return false end })
Stops("r", { 41, 42 })
RP.AddSources({ "r" })
Frames()
eq(Ids(), "41,42", "a route from a source that can refresh")
Stops("a", { 31 })
RP.AddSources({ "a" })
eq(RP.View(true).banner, RR.PLANNING, "the strip of a running route says when a plan runs")
Frames()
eq(RP.View(true).banner, nil, "and drops it after")
RP.Abort(); Frames()
RP.AddSources({ "r" }); Frames()
local plan = ns.RouteTravel.Plan
order = {}
ns.RouteTravel.Plan = function(...) order[#order + 1] = "refresh"; return plan(...) end
Src.Queue(function() for _ = 1, 10 do ns.Async.Yield(true) end; order[#order + 1] = "first" end)
Stops("r", { 41, 42, 43 })
RP.RefreshRoute()
eq(#order, 0, "a refresh asked for while a plan runs waits")
Frames()
eq(table.concat(order, ","), "first,refresh", "and runs after it")
eq(Ids(), "41,42,43", "routing the source again")
ns.RouteTravel.Plan = plan
Slow(false)
RP.Abort(); Frames()
Cleanup()
