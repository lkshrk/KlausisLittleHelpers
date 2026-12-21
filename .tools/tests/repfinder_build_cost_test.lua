local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
local h, R, QDB, db = S.h, S.R, S.QDB, S.db

ns.Data.RepQuestFixes = ns.Data.RepQuestFixes or {}
db[170] = { name = "Kin A", reputationReward = { { 576, 50 } }, preQuestSingle = { 100 } }
db[171] = { name = "Kin B", reputationReward = { { 576, 50 } }, preQuestSingle = { 100 } }
db[172] = { name = "Started by data", reputationReward = { { 576, 20 } }, startedBy = { { 8001 } } }
for id = 170, 172 do QDB.QuestPointers[id] = 1 end

local doable, getQuest, queried = {}, 0, {}
local isDoable, query = QDB.IsDoableVerbose, QDB.QueryQuest
QDB.IsDoableVerbose = function(id, ...)
    doable[id] = (doable[id] or 0) + 1
    return isDoable(id, ...)
end
QDB.GetQuest = function(id) getQuest = id == 172 and getQuest + 1 or getQuest; return { Starts = { NPC = { 8001 } } } end
QDB.QueryQuest = function(id, fields)
    queried[#queried + 1] = fields
    local rec = db[id]
    if not rec then return nil end
    local out = {}
    for i, f in ipairs(fields) do out[i] = rec[f] end
    if id ~= 172 then
        for i, f in ipairs(fields) do if f == "startedBy" then out[i] = nil end end
    end
    return out
end

S.spec.enable({})
h.Flush()
R.StartIndex(function() end, true)
h.Flush()
local model = R.BuildModel()
ok(model.byId[576], "the build finishes")
for id, n in pairs(doable) do eq(n, 1, "Questie is asked once per build about quest " .. id) end
eq(doable[100], 1, "a prerequisite shared by two quests is asked once")
eq(R.memo, nil, "the memo ends with the build")
ns.Data.RepRewards = ns.Data.RepRewards or {}
local savedRewards = ns.Data.RepRewards[576]
ns.Data.RepRewards[576] = { [8] = { 12345 } }
local gets, realGet = 0, R.RewardItems.Get
R.RewardItems.Get = function(...) gets = gets + 1; return realGet(...) end
local nextModel = R.BuildModel()
R.RewardItems.Get = realGet
eq(gets, 0, "a build requests no reward item names")
local timber = nextModel.byId[576]
eq(timber.next and timber.next.items[1], 12345, "the next reward keeps item ids")
ns.Data.RepRewards[576] = savedRewards

local rec = model.byId[576].recs[172]
ok(rec and rec.giver and rec.giver.npcId == 8001, "a giver comes from the quest's startedBy field")
eq(getQuest, 0, "without building Questie's full quest object")

ok(model.gates[576] and model.gates[576].at[3000], "the model keeps the reputation gates its quests use")

for k in pairs(doable) do doable[k] = nil end
R.BuildModel()
eq(doable[100], 1, "a second build asks Questie again")

local L = ns.RepFinderLogic
local clock, savedClock, every = 0, _G.debugprofilestop, ns.Async.CHECK_EVERY
_G.debugprofilestop = function() return clock end
ns.Async.CHECK_EVERY = 1
local recs, ctx = {}, R.ChainContext(ns.Data.RepFactions[6])
for i = 1, 30 do
    local chain = {}
    for k = 1, 4 do chain[k] = { id = 5000 + i * 10 + k, state = "todo" } end
    recs[i] = { id = chain[1].id, chain = chain, canStart = true }
end
local slices, after = 0, C_Timer.After
_G.C_Timer.After = function(d, fn) slices = slices + 1; return after(d, fn) end
ns.Async.Run("KLH_FoldTest", function()
    return L.FoldChains(recs, function(id)
        clock = clock + 1
        for _, r in ipairs(recs) do if r.id == id then return r end end
    end)
end, function(good, entries) ok(good and #entries == 30, "the fold finishes as a job") end)
h.Flush()
_G.C_Timer.After = after
ok(slices > 1, "the chain fold yields when a slice spends its budget")
_G.debugprofilestop, ns.Async.CHECK_EVERY = savedClock, every
QDB.IsDoableVerbose, QDB.QueryQuest = isDoable, query
ok(ctx.steps ~= nil, "a chain context shares step tables within one build")

ns.Hub.Open("reputation"); h.Flush()
R.OpenFaction(576); R.Redraw()
local page = R.window.page
local single, chained
for _, row in ipairs(page.rows) do
    local chain = row.rec.entry and row.rec.entry.chain or row.rec.chain or {}
    if #chain < 2 and not single then single = row elseif #chain >= 2 and not chained then chained = row end
end
ok(single and chained, "the fixture lists a single quest and a chain")
local builds, realBuild = 0, page.BuildList
page.BuildList = function(...) builds = builds + 1; return realBuild(...) end
S.env.Fire(single, "OnClick")
eq(builds, 0, "clicking a single quest repaints the selection only")
eq(R.view.selected[576], single.rec.id); eq(single.selected, true); eq(page.detail.rec, single.rec)
S.env.Fire(chained, "OnClick")
eq(builds, 1, "opening a chain rebuilds the list")
local redraws, realRedraw = 0, R.Redraw
R.Redraw = function(...) redraws = redraws + 1; return realRedraw(...) end
local savedTomTom, added = rawget(_G, "TomTom"), 0
_G.TomTom = S.TT({ AddWaypoint = function() added = added + 1 end })
ns.Waypoints.ProviderChanged(); h.Flush(); page.markAll:Refresh()
ok(page.markAll.enabled, "the fixture has NPCs to mark")
redraws = 0
S.env.Fire(page.markAll, "OnClick"); h.Flush()
ok(added > 0, "Mark all marks")
eq(redraws, 0, "Mark all refreshes the mark state, not the quest list")
R.Redraw, _G.TomTom = realRedraw, savedTomTom

local starts, realRun = 0, ns.Async.Run
ns.Async.Run = function(key, ...) if key == R.BUILD then starts = starts + 1 end; return realRun(key, ...) end
local now = 0
local savedTicks = _G.debugprofilestop
_G.debugprofilestop = function() now = now + 1; return now end
local renders, realRender = 0, page.Update
page.Update = function(...) renders = renders + 1; return realRender(...) end
R.Render()
ok(ns.Async.Running(R.BUILD), "a slow build is still running")
local drawsBefore = renders
R.Render(true); R.Render(true)
eq(starts, 1, "a render while a build runs starts no second build")
eq(renders, drawsBefore, "a quiet render keeps the drawn model without redrawing it")
_G.debugprofilestop = savedTicks
h.Flush()
ok(starts >= 2, "the build that was asked for during the run follows it")
ns.Async.Run, page.Update = realRun, realRender
page.BuildList = realBuild

local win = R.window
local drawn = win.model
win.model = nil
_G.debugprofilestop = function() now = now + 1; return now end
R.Render()
ok(ns.Async.Running(R.BUILD), "a slow build runs under the loading placeholder")
eq(win.model and win.model.indexing, true, "the page shows the loading placeholder")
_G.debugprofilestop = savedTicks
h.Flush()
local joined = win.model
ok(joined and joined.loading == false, "the build lands after the placeholder")
ok(joined and joined.gates[576] and joined.gates[576].at[3000], "a placeholder drawn mid-build keeps the build's gates")
eq(R.memo, nil, "the memo is dropped when the build ends")
if not joined then win.model = drawn end

local today = S.spec.hub.today
local model2 = R.CachedModel()
local first = today()
ok(first and first[2], "the Dashboard lists reputation quests and a held start item")
local saved = {}
for i, fm in ipairs(model2.factions) do
    saved[i] = fm.recs
    fm.recs = setmetatable({}, { __index = saved[i] })
end
local again = today()
for i, fm in ipairs(model2.factions) do fm.recs = saved[i] end
eq(again and #again, #first, "the Dashboard reads the start list the build kept, not every record")
S.Restore()
