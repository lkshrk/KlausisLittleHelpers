local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
local h, R = S.h, S.R
local Hub = ns.Hub

ns.Data.RepQuestFixes = {}
_G.Questie = { started = true }
local builds, realBuild = 0, R.BuildModel
R.BuildModel = function(...) builds = builds + 1; return realBuild(...) end

S.spec.enable({})
eq(R.window, nil, "the page is not built at login")
S.env.RunTimers(30)
eq(builds, 0, "the background build waits well past login")
eq(R.index, nil, "and so does the index")
h.Flush()
local pre = R.model
ok(pre and pre.loading == false and pre.byId[576], "once Questie is ready the model is built in the background")
eq(builds, 1, "once")
eq(R.CurrentModel(), pre, "hub readers see it before the page opens")
ok(R.HubCell().value ~= "-", "the hub cell counts quests without an open")

Hub.Open("reputation")
h.Flush()
eq(R.window.model, pre, "the first open shows the background model")
eq(builds, 1, "without building again")
eq(R.model, nil, "the page takes it over")

R.Prebuild(); h.Flush()
eq(builds, 1, "a later prebuild does nothing while a model exists")

R.window.model = { loading = true, questsUnavailable = "Loading", factions = {}, byId = {} }
R.Prebuild(); h.Flush()
eq(builds, 2, "a loading or notice model does not stop the background build")
ok(R.window.model.loading == false, "which replaces it")

local window = R.window
R.window = nil
R.model = { loading = false, factions = {}, byId = {} }
local good = R.BuildModel
R.BuildModel = function() return R.LoadingModel() end
R.Render(); h.Flush()
eq(R.outdated, true, "a background rebuild that yields no real model leaves it outdated")
R.outdated = false
local stale = R.model
R.BuildModel = function() return { loading = false, questsUnavailable = "Questie is off", factions = {}, byId = {} } end
R.Render(); h.Flush()
eq(R.model, stale, "a finished model whose quests are unavailable is not kept")
eq(R.outdated, true, "and leaves the cache outdated")
R.BuildModel, R.window, R.outdated = good, window, false
