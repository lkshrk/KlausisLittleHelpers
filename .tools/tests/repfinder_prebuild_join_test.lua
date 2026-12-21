local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
local h, R = S.h, S.R
local Hub = ns.Hub

ns.Data.RepQuestFixes = {}
_G.Questie = { started = true }
local builds, realBuild = 0, R.BuildModel
R.BuildModel = function(...) builds = builds + 1; return realBuild(...) end

S.spec.enable({})
h.Flush()
ok(R.index and R.model, "the first background build ran")
local starts, realStart = 0, R.StartIndex
R.StartIndex = function(...) starts = starts + 1; return realStart(...) end
R.model = nil

local now = 0
_G.debugprofilestop = function() return now end
local travel = ns.RoutePlanner.TravelTimes
ns.RoutePlanner.TravelTimes = function(points, opts)
    now = now + 10
    for _ = 1, ns.Async.CHECK_EVERY do ns.Async.Yield() end
    return travel(points, opts)
end
local queued = {}
local after = _G.C_Timer.After
_G.C_Timer.After = function(delay, fn)
    if delay == 0 then queued[#queued + 1] = fn else after(delay, fn) end
end
R.Retime(); R.Prebuild()
_G.C_Timer.After = after
eq(starts, 0, "a background build reuses an index that exists")
eq(builds, 2); eq(ns.Async.Running("KLH_RepFinderBuild"), true, "and runs as a job")
R.Prebuild()
eq(builds, 2, "a second prebuild while it runs does nothing")

R.QueueRefresh()
eq(R.outdated, true, "an event during a background build is not lost")
R.outdated = false

Hub.Open("reputation")
eq(builds, 2, "opening the page during the background build starts no second build")
eq(R.window.model.indexing, true, "the page waits for it")
for _, fn in ipairs(queued) do fn() end
h.Flush()
ok(R.window.model.loading == false and R.window.model.byId[576], "and draws its result")
eq(builds, 2, "without building twice")
ns.RoutePlanner.TravelTimes = travel
_G.debugprofilestop = nil
