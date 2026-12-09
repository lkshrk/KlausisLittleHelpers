local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
local R, env, h, HF = S.R, S.env, S.h, S.HF

local counts = { questie = 0, ensure = 0, index = 0, turnIns = 0, build = 0 }
local function Count(key) return function() counts[key] = counts[key] + 1 end end

ns.Data.Books = {
    continents = { [1415] = "Eastern Kingdoms" },
    zones = { [10] = { name = "Westfall", continent = 1415 } },
    milestones = { { books = 1, quest = 900, name = "Friend" } },
    list = { { quest = 1, item = 101, name = "Book A", spots = { { mapID = 10, x = 0.1, y = 0.1 } } } },
}
ns.Data.Writs = {}
_G.C_QuestLog = {
    IsQuestFlaggedCompleted = function() return false end, GetLogIndexForQuestID = function(q) return q end,
    IsComplete = function() return true end, GetNumQuestLogEntries = function() return 2 end,
    GetInfo = function(i) return { questID = i } end,
}
_G.C_Item = { GetItemCount = function() return 0 end, GetItemNameByID = function() end }
_G.UnitLevel = function() return 60 end
_G.IsInInstance = function() return false end
_G.GetTime = function() return 1000 end
_G.GetRealZoneText = function() return "Westfall" end
_G.GetSubZoneText = function() return "" end
_G.time = function() return 1700000000 end
ns.QuestieReady = function() counts.questie = counts.questie + 1; return false end
ns.RegisterSlashCommand = function() end
local routeSources = {}
local realRegister = ns.RoutePlanner.RegisterSource
ns.RoutePlanner.RegisterSource = function(key, spec) routeSources[key] = spec; if realRegister then return realRegister(key, spec) end end
ns.RoutePlanner.LegCount = function() return 2 end
ns.RoutePlanner.Active = function() return true end
ns.RouteState = { Meta = function() return { keys = {} } end }

local QuestieDB = setmetatable({}, { __index = function() counts.questie = counts.questie + 1; return function() end end })
_G.QuestieLoader = { ImportModule = function() return QuestieDB end, started = true }
_G.Questie = { started = true }
R.StartIndex = Count("index")
R.BuildModel = function() counts.build = counts.build + 1; return { loading = false, factions = {}, byId = {}, available = 0 } end

addon("Features/Books/Logic.lua"); addon("Features/Books/Route.lua"); addon("Features/Books/UI/Page.lua"); addon("Features/Books/Books.lua")
addon("Features/TurnInRoute/RouteMix.lua"); addon("Features/TurnInRoute/RoutePage.lua"); addon("Features/TurnInRoute/TurnInRoute.lua")
addon("Core/UI/WatcherParts.lua"); addon("Core/UI/Watcher.lua"); addon("Core/GlobalPatterns.lua")
for _, f in ipairs({ "FarmTrackerLogic", "FarmTrackerLoot", "FarmTracker", "FarmTrackerHub" }) do addon("Features/FarmTracker/" .. f .. ".lua") end
addon("Features/RepFinder/RepQuests.lua")
for _, f in ipairs({ "Data/TurnInCounts", "RepTrackerLogic", "RepTrackerTurnIns", "RepTrackerState", "RepTrackerLines", "RepTrackerEvents", "RepTrackerItems", "RepTrackerRoute", "RepTracker" }) do
    addon("Features/RepTracker/" .. f .. ".lua")
end
local entries = ns.Hub.Entries()
local seen = {}
for _, e in ipairs(entries) do seen[e.key] = true end
ok(seen.RepFinder and seen.Books and seen.TurnInRoute, "the Rep Finder, Books and the Turn-in Route are registered")

for _, e in ipairs(entries) do
    if e.key == "Books" then ok(e.hub.section and e.hub.section.count, "the Books section and its count are walked") end
end

R.window = {
    IsShown = function() return false end, Render = function() end,
    model = { available = 5, byId = { [576] = { available = 5, faction = { id = 576, name = "Timbermaw Hold" } } } },
}
R.index = {}
R.ToggleFavourite(576)

ns.RepQuests.Ensure = function(done) done(); return true end
ns.RepQuests.HasIndex = function() return true end
ns.RepQuests.HandIn = function() end
ns.RepQuests.Repeatables = function() return { { id = 9001, rep = 100, items = { 777 } } } end
local createFrame = _G.CreateFrame
_G.CreateFrame = function(...)
    local f = createFrame(...)
    f.RegisterUnitEvent = f.RegisterUnitEvent or f.RegisterEvent
    return f
end
for _, key in ipairs({ "RepTracker", "FarmTracker", "Books", "TurnInRoute" }) do ns.features[key].enable() end
ns.RepTracker.Start(576)
ns.FarmTracker.ToggleFarming()
ok(ns.RepTracker.Current() and ns.RepTrackerItems.TurnIns(576) and #ns.RepTrackerItems.TurnIns(576) > 0, "a rep session with cached turn-ins runs")
ok(ns.FarmTracker.Current(), "and a farm session")
ns.RepQuests.Ensure = Count("ensure")
HF.Open(HF.Other())
ok(ns.Hub.IsShown(), "the hub is shown on another page")
ns.RepTrackerItems.EnsureTurnIns = Count("turnIns")
local NAMES = { build = "R.BuildModel", questie = "QuestieDB or Questie readiness", ensure = "RepQuests.Ensure", index = "R.StartIndex", turnIns = "I.EnsureTurnIns" }

local lastQueued
local function Walk()
    for key in pairs(counts) do counts[key] = 0 end
    local failures = {}
    env.FireEvent("QUEST_LOG_UPDATE"); env.FireEvent("BAG_UPDATE_DELAYED")
    h.Flush()
    local queuedBuilds = counts.build
    lastQueued = queuedBuilds
    for _, e in ipairs(entries) do
        local hub = e.hub
        local functions = {
            today = hub.today, running = hub.running, state = hub.helper and hub.helper.state, count = hub.section and hub.section.count,
            helperRunning = hub.helper and hub.helper.running, refresh = hub.section and hub.section.refresh,
        }
        for name, fn in pairs(functions) do
            local good, err = pcall(fn)
            if not good then failures[#failures + 1] = e.key .. " " .. name .. " errors: " .. tostring(err) end
        end
    end
    for _, key in ipairs({ "books-here", "books-all" }) do
        local good, err = pcall(routeSources[key].count)
        if not good then failures[#failures + 1] = key .. " count errors: " .. tostring(err) end
    end
    local repitems = routeSources.repitems
    if repitems then
        for name, fn in pairs({ count = repitems.count, done = function() return repitems.done(9001) end }) do
            local good, err = pcall(fn)
            if not good then failures[#failures + 1] = "repitems " .. name .. " errors: " .. tostring(err) end
        end
    end
    for _, fn in ipairs({ ns.HubToday.Collect, ns.HubHelpers.Groups }) do
        local good, err = pcall(fn)
        if not good then failures[#failures + 1] = "hub page collect errors: " .. tostring(err) end
    end
    counts.build = counts.build - queuedBuilds
    for key, name in pairs(NAMES) do
        if counts[key] > 0 then failures[#failures + 1] = name .. " was used" end
    end
    return failures
end

local function Join(failures) return table.concat(failures, "; ") end

eq(routeSources["books-here"].count(), 0, "the books count reads cached states only: no continent, nothing here")
eq(routeSources["books-all"].count(), 0, "and all continents counts none: the one book is already in the log (non-zero values: books_route_test)")
local failures = Walk()
eq(Join(failures), "", "no hub function builds the index, asks Questie or errors")
R.outdated = true
eq(Join(Walk()), "", "nor does an outdated Rep Finder model asking for a background rebuild")
h.Flush()
eq(lastQueued, 1, "the background rebuild ran once, through the throttled queue")
eq(R.outdated, false, "and leaves the model current")
local ready, running = ns.HubToday.Collect()
ok(#ready > 0, "Today collects lines from the cached data")
ok(#running > 0, "and running entries")
ok(#ns.HubHelpers.Groups() > 0, "the Helpers page lists rows")
local EXPECT = {
    RepFinder = { count = "5", state = "5 to pick up", lines = 2, first = "5 reputation quests to pick up" },
    Books = { count = "0/1", state = "0/1", lines = 1, first = "1 book ready to hand in" },
    TurnInRoute = { count = "2 stops", state = "2 stops", lines = 1, first = "2 quests ready to turn in", running = "table", helperRunning = true },
    FarmTracker = { state = "Farming", running = "table", helperRunning = true },
    RepTracker = { state = "Tracking", running = "table", helperRunning = true },
}
for _, e in ipairs(entries) do
    local hb, want = e.hub, EXPECT[e.key]
    if want then
        local t = hb.today and hb.today()
        eq(hb.section and hb.section.count and hb.section.count(), want.count, e.key .. " section count")
        eq(hb.helper and hb.helper.state and hb.helper.state(), want.state, e.key .. " helper state")
        eq(t and #t, want.lines, e.key .. " today lines")
        eq(t and t[1] and t[1].text, want.first, e.key .. " first today line")
        eq(type(hb.running and hb.running()), want.running or "nil", e.key .. " running")
        eq(hb.helper and hb.helper.running and hb.helper.running(), want.helperRunning, e.key .. " helper running")
    end
end

local turnIn
for _, e in ipairs(entries) do if e.key == "TurnInRoute" then turnIn = e.hub end end
local realToday = turnIn.today
local seeds = {
    questie = function() local _ = QuestieDB.GetQuest end,
    ensure = function() ns.RepQuests.Ensure(576) end,
    index = function() R.StartIndex() end,
    turnIns = function() ns.RepTrackerItems.EnsureTurnIns(576) end,
    error = function() error("boom") end,
}
for key, seed in pairs(seeds) do
    turnIn.today = function() seed(); return realToday() end
    failures = Walk()
    turnIn.today = realToday
    ok(#failures > 0, "the guard reports a seeded " .. key .. " violation")
    if key ~= "error" then ok(counts[key] > 0, "and the " .. key .. " counter moved") end
end
eq(Join(Walk()), "", "the guard is clean again after the seeds")

do
    local hasIndex, handIn = ns.RepQuests.HasIndex, ns.RepQuests.HandIn
    ns.RepQuests.HasIndex = function() return false end
    ns.RepQuests.HandIn = function() counts.questie = counts.questie + 1 end
    for key in pairs(counts) do counts[key] = 0 end
    ns.RepTrackerRoute.Reset()
    eq(routeSources.repitems.count(), nil, "no index: the hand-ins count is nil")
    env.RunTimers()
    eq(counts.questie + counts.ensure + counts.index + counts.build, 0, "no deferred hand-in build runs without the index")
    ns.RepQuests.HasIndex = function() return true end
    ns.RepTrackerRoute.Reset()
    routeSources.repitems.count()
    env.RunTimers()
    ok(counts.questie > 0, "with the index the deferred build does read hand-ins, so the spy can see it")
    ns.RepQuests.HasIndex, ns.RepQuests.HandIn = hasIndex, handIn
    ns.RepTrackerRoute.Reset()
end
S.Restore()
