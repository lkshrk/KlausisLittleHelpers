local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
local h, R = S.h, S.R
local Hub = ns.Hub

ns.Data.RepQuestFixes = {}
_G.Questie = { started = true }
local builds, realBuild = 0, R.BuildModel
R.BuildModel = function(...) builds = builds + 1; return realBuild(...) end

S.spec.enable({})
eq(R.window, nil, "the page is not built at login")
h.Flush()
local pre = R.model
ok(pre and pre.loading == false and pre.byId[576], "once Questie is ready the model is built in the background")
eq(builds, 1, "once")
eq(R.CurrentModel(), pre, "hub readers see it before the page opens")

R.Retime(); R.QueueRefresh()
eq(R.outdated, true, "a change before the first open marks the background model outdated")
local now = 0
_G.debugprofilestop = function() return now end
local travel = ns.RoutePlanner.TravelTimes
ns.RoutePlanner.TravelTimes = function(points, opts)
    now = now + 10
    for _ = 1, ns.Async.CHECK_EVERY do ns.Async.Yield() end
    return travel(points, opts)
end
Hub.Open("reputation")
eq(R.window.model, pre, "the first open still shows it at once")
eq(ns.Async.Running("KLH_RepFinderBuild"), true, "and rebuilds it in the background")
h.Flush()
ok(R.window.model ~= pre and R.window.model.byId[576], "the rebuilt model replaces it")
eq(builds, 2)
ns.RoutePlanner.TravelTimes = travel
