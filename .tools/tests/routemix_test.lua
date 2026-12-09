local charStore = {}
ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
local Mix, Src = ns.RouteMix, ns.RouteSources

local errors = 0
local oldHandler = _G.geterrorhandler
_G.geterrorhandler = function() return function() errors = errors + 1 end end

local function stop(id) return { name = "S" .. id, mapID = 1, x = id / 100, y = 0.5, quests = { "Q" .. id }, questIds = { id } } end

Src.Register("x", { title = "X title", count = function() return 4 end, collect = function() return { stop(1) } end })
Src.Register("y", { title = "Y title", count = function() return 2 end, collect = function() return { stop(2) } end })
Src.Register("bad", { title = "Bad", count = function() error("boom") end, collect = function() return {} end })
Src.Register("plain", { title = "Plain", collect = function() return {} end })

eq(Src.Get("x").dedup, "x"); Src.Register("z", { title = "Z", dedup = "shared", collect = function() return {} end })
eq(Src.Get("z").dedup, "shared")
eq(Mix.Count("x"), 4)
eq(Mix.Count("bad"), nil); eq(errors, 1, "error handler called once")
eq(Mix.Count("plain"), nil); eq(Mix.Count("nope"), nil)
eq(Mix.Enabled("nope"), true)

Mix.SetEnabled("y", false)
eq(charStore.turnInRoute.sourcesOff.y, true)
eq(Mix.Enabled("y"), false); eq(Mix.Count("y"), nil, "off source has no count")
local stops, _, count, _, off = Src.Collect({ "x", "y" })
eq(#stops, 1); eq(stops[1].questIds[1], 1); eq(count, 1)
eq(#off, 1); eq(off[1], "Y title")
Mix.SetEnabled("y", true)
eq(charStore.turnInRoute.sourcesOff.y, nil)
stops, _, _, _, off = Src.Collect({ "x", "y" })
eq(#stops, 2); eq(#off, 0)

local function Plan(n)
    local plan = { count = n, unknown = 0, routed = n, unreachable = 0, route = {}, total = 100 }
    for i = 1, n do plan.route[i] = { stop = stop(i), steps = {}, time = 10 } end
    return plan
end
local plan = Mix.Cap(Plan(26))
eq(#plan.route, 25); eq(plan.leftOut, 1); eq(plan.routed, 25); eq(plan.leftOutQuests, 1); eq(plan.count, plan.routed + plan.leftOutQuests); eq(plan.route[25].stop.questIds[1], 25)
eq(plan.route[1].stop.questIds[1], 1); eq(plan.total, 250)
plan = Mix.Cap(Plan(25))
eq(#plan.route, 25); eq(plan.leftOut, 0); eq(plan.leftOutQuests, 0); eq(plan.routed, 25); eq(plan.total, 250)

eq(Mix.LeftOut(), 0)
charStore.turnInRoute.leftOut = 3
eq(Mix.LeftOut(), 3)

local seenErrors = {}
_G.geterrorhandler = function() return function(err) seenErrors[#seenErrors + 1] = err end end
local ran = Mix.Batch(function() error("batch boom") end)
eq(ran, nil, "a failed batch returns nothing"); eq(#seenErrors, 1, "the failure reaches the error handler once")
ok(tostring(seenErrors[1]):find("batch boom"), "with its own message")
local calls = 0
Mix.Memo("m", function() calls = calls + 1; return 1 end); Mix.Memo("m", function() calls = calls + 1; return 1 end)
eq(calls, 2, "a failed batch is cleared: nothing is memoised afterwards")
eq(Mix.Batch(function() return 4, 5 end), 4, "a good batch returns its results")

Src.Register("lg", { title = "LG", collect = function() return {} end })
Src.Register("nolog", { title = "NoLog", collect = function() return {} end, questLog = false })
local unkeyed = { questIds = { 1 }, quests = { "A" } }
eq(Mix.QuestLogDriven(unkeyed, 1, { "lg" }), true, "unkeyed, every key log-driven")
eq(Mix.QuestLogDriven(unkeyed, 1, { "lg", "nolog" }), false, "unkeyed, one key is not log-driven")
eq(Mix.QuestLogDriven({ questIds = { 1 }, sourceKeys = { "lg" } }, 1, { "lg", "nolog" }), true, "keyed: its own source decides")
eq(Mix.QuestLogDriven({ questIds = { 1 }, sourceKeys = { "nolog" } }, 1, { "lg" }), false)

local function Stop(id, key, x)
    return { name = "S" .. id, mapID = 1, x = x or id / 100, y = 0.5, quests = { "Q" .. id }, questIds = { id }, sourceKeys = { key }, levels = { false } }
end
Src.Register("b-here", { title = "Here", dedup = "books", collect = function() return {} end })
Src.Register("b-all", { title = "All", dedup = "books", collect = function() return {} end })
local legs = { { stop = Stop(1, "b-here") }, { stop = Stop(2, "x"), done = true }, { stop = Stop(3, "unloaded") } }
local merged, fresh = Mix.Join({ Stop(1, "b-all"), Stop(4, "b-all"), Stop(2, "x") }, legs, { "b-here", "x" })
local ids = {}
for _, st in ipairs(merged) do for k, id in ipairs(st.questIds) do ids[#ids + 1] = id .. st.sourceKeys[k] end end
table.sort(ids)
eq(table.concat(ids, ","), "1b-here,2x,3unloaded,4b-all", "a dedup group keeps one copy; a done leg is not carried but is re-collected")
eq(fresh, 2, "new quests = 4 and 2 (quest 1 was already routed)")
_, fresh = Mix.Join({ Stop(1, "b-all") }, legs, { "b-here" })
eq(fresh, 0, "nothing new")
eq(#legs[1].stop.questIds, 1, "carrying never touches the live legs")

Src.Register("withcount", { title = "WC", count = function() return nil end, collect = function() return {} end })
local carryLegs = { { stop = Stop(1, "b-here") }, { stop = Stop(9, "withcount") }, { stop = Stop(8, "withcount"), done = true } }
local carried = Mix.Carry({ "b-here", "withcount" }, carryLegs, { "withcount" })
eq(#carried, 1); eq(carried[1].questIds[1], 9, "only the remaining stops of a source that failed")
eq(#Mix.Carry({ "b-here", "withcount" }, carryLegs, {}), 0, "a source that collected, even with no count, is not carried")
Mix.SetEnabled("withcount", false)
eq(#Mix.Carry({ "withcount" }, { { stop = Stop(9, "withcount") } }, {}), 0, "an off source is named, not carried")
Mix.SetEnabled("withcount", true)

local deferred, combat, planned = {}, false, {}
ns.UI = { Defer = function(key, fn) if combat then deferred[key] = fn else fn() end end }
ns.GetSettings = function() return { waypoints = "add" } end
local RP = ns.RoutePlanner
RP.PlanSources = function(keys, settings, done, getSettings, opts) planned[#planned + 1] = { keys = keys, opts = opts }; done("msg", true) end
local reported = 0
local handlerWas = _G.geterrorhandler
_G.geterrorhandler = function() return function() reported = reported + 1 end end
eq(RP.AddSources, Mix.Add, "AddSources is the mix add")
local doneCalls, quiet = 0, {}
local function Done(_, _, q) doneCalls = doneCalls + 1; quiet[#quiet + 1] = tostring(q) end
combat = true
RP.AddSources({ "a" }, Done)
RP.AddSources({ "b", "a" }, Done)
eq(#planned, 0, "nothing plans in combat")
combat = false
deferred.KLH_RouteAdd()
eq(#planned, 1, "two adds plan once"); eq(table.concat(planned[1].keys, ","), "a,b"); eq(planned[1].opts.add, true)
eq(doneCalls, 2, "each caller hears the result")
eq(table.concat(quiet, ","), "true,false", "only the last caller prints")
RP.AddSources({ "c" })
eq(#planned, 2); eq(table.concat(planned[2].keys, ","), "c", "the queue is empty after a run")
local realPlan = RP.PlanSources
RP.PlanSources = function() error("plan boom") end
RP.AddSources({ "bad" })
eq(reported, 1, "an error inside the add reaches the error handler")
RP.PlanSources = realPlan
RP.AddSources({ "d" })
eq(#planned, 3); eq(table.concat(planned[3].keys, ","), "d", "the failed add left nothing queued")
local order = {}
RP.PlanSources = function(keys, _, done) done("m", true) end
combat = true
RP.AddSources({ "e" }, function() order[#order + 1] = 1; error("done boom") end)
RP.AddSources({ "f" }, function() order[#order + 1] = 2 end)
combat = false
local reportedBefore = reported
deferred.KLH_RouteAdd()
eq(table.concat(order, ","), "1,2", "one failing caller does not stop the others"); eq(reported, reportedBefore + 1)
_G.geterrorhandler = handlerWas
_G.geterrorhandler = oldHandler

do
    local saved = ns.RouteState
    local multi = { name = "M", questIds = { 1, 2, 3 }, sourceKeys = { "b-here", "b-here", "b-all" } }
    local mixed = { name = "X", questIds = { 4, 5 }, sourceKeys = { "x", "b-all" } }
    local loose = { name = "U", questIds = { 6 } }
    local finished = { name = "D", questIds = { 7 }, sourceKeys = { "b-all" } }
    ns.RouteState = { legs = { { stop = multi }, { stop = mixed }, { stop = loose }, { stop = finished, done = true } } }
    eq(Mix.RoutedStops("b-here"), 2, "a multi-quest stop counts once, a mixed one by any quest of the group")
    eq(Mix.RoutedStops("b-all"), 2, "books-here and books-all share a group")
    eq(Mix.RoutedStops("x"), 1, "a mixed stop counts for each source in it")
    eq(Mix.RoutedStops("y"), 0, "no stops of that source")
    ns.RouteState = { legs = { { stop = loose } } }
    eq(Mix.RoutedStops("x"), 0, "an loose stop counts for no source")
    ns.RouteState = saved
end

