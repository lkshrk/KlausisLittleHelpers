local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
local h, R = S.h, S.R
local Hub, A = ns.Hub, ns.Async

ns.Data.RepQuestFixes = {}
S.spec.enable({})
Hub.Open("reputation")
h.Flush()
local win = R.window
local first = win.model
ok(first and first.byId[576], "the page draws a real model")
eq(A.Running("KLH_RepFinderBuild"), false, "without a clock the build finished at once")

local now = 0
_G.debugprofilestop = function() return now end
local travel = ns.RoutePlanner.TravelTimes
local slow = true
ns.RoutePlanner.TravelTimes = function(points, opts)
    if slow then
        now = now + 10
        for _ = 1, A.CHECK_EVERY do A.Yield() end
    end
    return travel(points, opts)
end

local renders, realRender = 0, win.Render
win.Render = function(self, model) renders = renders + 1; return realRender(self, model) end
R.Retime(); R.Render()
eq(A.Running("KLH_RepFinderBuild"), true, "a slow build runs over several frames")
eq(win.model, first, "the page keeps the old model meanwhile"); eq(renders, 1, "and draws it at once")
eq(R.CurrentModel(), first, "hub readers see the old model")
h.Flush()
eq(A.Running("KLH_RepFinderBuild"), false, "the build finishes")
ok(win.model ~= first and win.model.byId[576], "the new model is drawn"); eq(win.model.loading, false)
eq(renders, 2, "once")

R.Retime(); R.Render()
R.Retime()
h.Flush()
local calls = S.travelCalls
R.BuildModel(); eq(S.travelCalls, calls + 1, "a Retime during a build times the givers again on the next build")
R.BuildModel(); eq(S.travelCalls, calls + 1, "and only then")

local builds, build = 0, R.BuildModel
R.BuildModel = function() builds = builds + 1; R.Retime(); return build() end
R.Retime(); R.Render(); R.Render(); R.Render()
eq(builds, 1, "a render during a build starts no second build")
h.Flush()
eq(builds, 2, "but builds once more afterwards")
R.BuildModel = build

S.caught = nil
ns.RoutePlanner.TravelTimes = function()
    now = now + 10
    for _ = 1, A.CHECK_EVERY do A.Yield() end
    error("travel broke", 0)
end
local kept = win.model
R.Retime(); R.Render()
eq(win.model, kept, "the old model stays while the build runs")
h.Flush()
eq(S.caught, "travel broke", "a travel error is reported")
ok(win.model ~= kept and not win.model.notice, "and the page still builds")
eq(win.model.byId[576].recs[100].time, math.huge, "with unknown travel times")

S.caught = nil
ns.RoutePlanner.TravelTimes = travel
local factionQuests = R.FactionQuests
R.FactionQuests = function(...)
    now = now + 10
    for _ = 1, A.CHECK_EVERY do A.Yield() end
    error("questie broke", 0)
end
kept = win.model
R.Render()
eq(win.model, kept, "a failing build keeps the old model until it fails")
h.Flush()
ok(win.model.notice and win.model.notice:find("couldn't read Questie", 1, true), "a failed build shows the notice")
eq(S.caught, "questie broke", "and reports the error")
R.FactionQuests = factionQuests

slow = false
ns.RoutePlanner.TravelTimes = travel
win.model = nil
R.view.faction = nil
ns.RoutePlanner.TravelTimes = function(points, opts)
    now = now + 10
    for _ = 1, A.CHECK_EVERY do A.Yield() end
    return travel(points, opts)
end
R.Retime(); R.Render()
eq(win.model.indexing, true, "without a cached model the page shows the loading model")
ok(win.model.questsUnavailable, "with its message")
h.Flush()
ok(win.model.byId[576] and win.model.loading == false, "then the real model")

ns.RoutePlanner.TravelTimes = travel
win.Render = realRender
S.Restore()
