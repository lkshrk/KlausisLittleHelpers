local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
local R, env, h, HF = S.R, S.env, S.h, S.HF

local counts = { readiness = 0, questie = 0, ensure = 0, index = 0, turnIns = 0, build = 0, tsm = 0 }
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
_G.C_Map = { GetMapInfo = function(id) return { mapID = id, name = "Zone" } end }
_G.IsInInstance = function() return false end
_G.C_Map.GetBestMapForUnit = function() return nil end
_G.GetTime = function() return 1000 end
_G.GetRealZoneText = function() return "Westfall" end
_G.GetSubZoneText = function() return "" end
_G.time = function() return 1700000000 end
ns.QuestieReady = function() counts.readiness = counts.readiness + 1; return false end
ns.RegisterSlashCommand = function() end
local routeSources = {}
local realRegister = ns.RoutePlanner.RegisterSource
ns.RoutePlanner.RegisterSource = function(key, spec) routeSources[key] = spec; if realRegister then return realRegister(key, spec) end end
ns.RoutePlanner.LegCount = function() return 2 end
ns.RoutePlanner.Active = function() return true end
ns.RouteState = { Meta = function() return { keys = {} } end, legs = { { number = 1, stop = { name = "A", questIds = {} }, steps = {} } } }
ns.RouteWaypoints = ns.RouteWaypoints or { ArrowLeg = function() end }

local QuestieDB = setmetatable({}, { __index = function() counts.questie = counts.questie + 1; return function() end end })
_G.QuestieLoader = { ImportModule = function() return QuestieDB end, started = true }
_G.Questie = { started = true }
R.StartIndex = Count("index")
R.BuildModel = function() counts.build = counts.build + 1; return { loading = false, factions = {}, byId = {}, available = 0 } end

addon("Features/Books/Logic.lua"); addon("Features/Books/Route.lua"); addon("Features/Books/UI/Page.lua"); addon("Features/Books/Books.lua")
addon("Features/TurnInRoute/RouteSources.lua"); addon("Features/TurnInRoute/RouteMix.lua"); addon("Features/TurnInRoute/RouteProgress.lua"); addon("Features/TurnInRoute/RoutePage.lua"); addon("Features/TurnInRoute/TurnInRouteSources.lua"); addon("Features/TurnInRoute/TurnInRoute.lua")
addon("Core/UI/WatcherParts.lua"); addon("Core/UI/Watcher.lua"); addon("Core/GlobalPatterns.lua")
for _, f in ipairs({ "FarmTrackerLogic", "FarmTrackerLoot", "FarmTracker", "FarmTrackerHub" }) do addon("Features/FarmTracker/" .. f .. ".lua") end
addon("Features/RepFinder/RepQuests.lua")
for _, f in ipairs({ "Data/TurnInCounts", "RepTrackerLogic", "RepTrackerTurnIns", "RepTrackerState", "RepTrackerLines", "RepTrackerEvents", "RepTrackerItems", "RepTrackerRoute", "RepTracker", "RepTrackerHub" }) do
    addon("Features/RepTracker/" .. f .. ".lua")
end
_G.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function() end } }, Database = { GetPriceHistory = function() return {} end } }
addon("Data/Writs.lua"); addon("Data/WaylaidCrates.lua")
for _, f in ipairs({ "WritCrateSearch", "WritCrateState", "WritCrateDepth", "WritCrateHistory", "WritPlanCore", "WritPlanOptions", "WritPlanPrice",
    "WritPlanRows", "WritPlanText", "WritPlanRun", "WritPlanDepth", "WritPlanList", "WritPlanEvents", "UI/AHHost", "UI/AHButton", "UI/Layout", "UI/OptionRow",
    "UI/LineRow", "UI/Controls", "UI/PlanPane", "UI/Page", "WritCrateUse", "WritCratePlanner" }) do
    addon("Features/WritCrate/" .. f .. ".lua")
end
HF.SetLoaded("Auctionator", true)
_G.TSM_API = setmetatable({}, { __index = function() counts.tsm = counts.tsm + 1; return function() end end })
ns.Data.Recipes = { professions = {}, list = {}, byItem = {} }
for _, f in ipairs({ "DemandConfig", "DemandStrings", "DemandCooldown", "DemandFormat", "DemandRemaining", "DemandMaterials", "DemandLogic", "DemandState", "DemandTsm", "DemandCatalog", "DemandStore", "DemandScan", "DemandTooltip",
    "DemandView", "UI/TeachTool", "UI/SearchHead", "UI/RecipeList", "UI/Page", "CraftDemand" }) do
    addon("Features/CraftDemand/" .. f .. ".lua")
end
HF.SetLoaded("TradeSkillMaster", true)
local entries = ns.Hub.Entries()
local seen = {}
for _, e in ipairs(entries) do seen[e.key] = true end
ok(seen.RepFinder and seen.Books and seen.TurnInRoute, "the Rep Finder, Books and the Turn-in Route are registered")
ok(seen.CraftDemand, "Craft Demand is registered, with TradeSkillMaster poisoned")

for _, e in ipairs(entries) do
    if e.key == "Books" then ok(e.hub.section and e.hub.section.count, "the Books section and its count are walked") end
end

R.window = {
    IsShown = function() return false end, Render = function() end,
    model = { loading = false, available = 5, factions = {}, byId = {} },
}
do
    local fm = { available = 5, discovered = true, standing = { cur = 1, max = 3 }, faction = { id = 576, name = "Timbermaw Hold" }, groups = { zones = { { quests = { { id = 9100, name = "A", canStart = true, giver = { name = "Elder", mapID = 1, x = 0.3, y = 0.3 } } } } } } }
    R.window.model.factions[1], R.window.model.byId[576] = fm, fm
end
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
R.RegisterRoutes(); ns.TurnInRouteSources.Register({ QuestieDB = QuestieDB })
ns.RepTracker.Start(576)
ns.FarmTracker.ToggleFarming()
ok(ns.RepTracker.Current() and ns.RepTrackerItems.TurnIns(576) and #ns.RepTrackerItems.TurnIns(576) > 0, "a rep session with cached turn-ins runs")
ok(ns.FarmTracker.Current(), "and a farm session")
ns.RepQuests.Ensure = Count("ensure")
ns.CharData("repFinder").routeFactions = { [576] = true }
ns.RepQuests.HandIn = function() counts.questie = counts.questie + 1; return { name = "Grumnus", mapID = 1, x = 0.4, y = 0.5 } end
_G.C_Item.GetItemCount = function(id) return id == 777 and 100 or 0 end
ns.RepTrackerItems.TurnIns(576)[1].items[1][2], ns.RepTrackerItems.TurnIns(576)[1].unknown = 5, nil
ns.RepTrackerRoute.Reset(); routeSources.repitems.count(); env.RunTimers()
HF.Open(HF.Other())
ok(ns.Hub.IsShown(), "the hub is shown on another page")
ns.RepTrackerItems.EnsureTurnIns = Count("turnIns")
for _, f in ipairs({ "Grid", "TitleBand", "Panel", "TwoLineRow", "FactLine" }) do addon("Core/UI/" .. f .. ".lua") end
for _, f in ipairs({ "RouteRows", "RouteStopRow", "RouteSourcesPanel", "RouteStopItems", "RouteStopColumns", "RouteCurrentStop", "RouteStart", "RouteStopsPanel" }) do
    addon("Features/TurnInRoute/" .. f .. ".lua")
end
local routeLegs = ns.RouteState.legs
local function RouteView(legs)
    return function() return ns.RouteRows.View(legs, { words = ns.RouteSources.Words(), sourceOf = ns.RouteSources.Get }) end
end
ns.RoutePlanner.View = RouteView(routeLegs)
local routePage = ns.RoutePage.HubSection.build(CreateFrame("Frame", nil, UIParent), 800, 470)
local function DrawRoutePage()
    local handler, reported = _G.geterrorhandler, {}
    _G.geterrorhandler = function() return function(e) reported[#reported + 1] = tostring(e) end end
    local good, err = pcall(function()
        for _, legs in ipairs({ {}, routeLegs }) do
            ns.RoutePlanner.View = RouteView(legs)
            ns.Hub.Pass(ns.RoutePage.HubSection.show, routePage)
        end
    end)
    _G.geterrorhandler = handler
    if not good then error(err, 0) end
    if #reported > 0 then error(table.concat(reported, "; "), 0) end
end
local NAMES = { tsm = "TradeSkillMaster", build = "R.BuildModel", questie = "QuestieDB or Questie readiness", ensure = "RepQuests.Ensure", index = "R.StartIndex", turnIns = "I.EnsureTurnIns" }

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
            today = hub.today, running = hub.running, progress = hub.progress, state = hub.helper and hub.helper.state, count = hub.section and hub.section.count,
            helperRunning = hub.helper and hub.helper.running, refresh = hub.section and hub.section.refresh,
        }
        for name, fn in pairs(functions) do
            local good, err = pcall(fn)
            if not good then failures[#failures + 1] = e.key .. " " .. name .. " errors: " .. tostring(err) end
        end
    end
    do
        local good, err = pcall(R.HubFactions, 12)
        if not good then failures[#failures + 1] = "R.HubFactions errors: " .. tostring(err) end
    end
    for _, s in ipairs(ns.Hub.Sections()) do
        local good, err = pcall(ns.Hub.OwnerOf, s.id)
        if not good then failures[#failures + 1] = s.id .. " OwnerOf errors: " .. tostring(err) end
    end
    do
        local good, err = pcall(DrawRoutePage)
        if not good then failures[#failures + 1] = "the Route page draw errors: " .. tostring(err) end
    end
    for _, key in ipairs({ "books-here", "books-all" }) do
        local good, err = pcall(routeSources[key].count)
        if not good then failures[#failures + 1] = key .. " count errors: " .. tostring(err) end
    end
    local previews = 0
    for key, spec in pairs(routeSources) do
        if spec.preview then
            previews = previews + 1
            local good, err = pcall(spec.preview, 25)
            if not good then failures[#failures + 1] = key .. " preview errors: " .. tostring(err) end
        end
    end
    if previews < 5 then failures[#failures + 1] = "only " .. previews .. " previews were walked" end
    local repitems = routeSources.repitems
    if repitems then
        for name, fn in pairs({ count = repitems.count, done = function() return repitems.done(9001) end }) do
            local good, err = pcall(fn)
            if not good then failures[#failures + 1] = "repitems " .. name .. " errors: " .. tostring(err) end
        end
    end
    for _, fn in ipairs({ ns.HubToday.Collect, ns.HubToday.SECTION.count, ns.HubHelpers.Groups,
        function() return ns.Hub.CountOf("reputation") end, ns.Hub.Running }) do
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
ok(#routeSources.repgivers.preview(25) > 0, "the givers preview lists a stop, so the guard covers real work")
ok(#routeSources.repitems.preview(25) > 0, "and the hand-ins preview lists a stop from the prepared cache")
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
    RepFinder = { count = "5", state = "5 to pick up", lines = 1, first = "Reputation quests", progress = "table" },
    Books = { count = "0/1", state = "Every book is found.", lines = 1, first = "Library Books", progress = "table" },
    TurnInRoute = { count = "2 stops", state = "2 stops", lines = 1, first = "Quest turn-ins", progress = "table", running = "table", helperRunning = true },
    WritCratePlanner = { count = nil, lines = 0 },
    CraftDemand = { count = nil, state = "Open Crafting to evaluate recipes", lines = 0 },
    FarmTracker = { state = "Farming", running = "table", helperRunning = true },
    RepTracker = { state = "Tracking", lines = 1, first = "Rep hand-ins", running = "table", helperRunning = true },
}
ns.RepTracker.lastModel = ns.RepTracker.Model()
for _, e in ipairs(entries) do
    local hb, want = e.hub, EXPECT[e.key]
    if want then
        local t = hb.today and hb.today()
        eq(hb.section and hb.section.count and hb.section.count(), want.count, e.key .. " section count")
        eq(hb.helper and hb.helper.state and hb.helper.state(), want.state, e.key .. " helper state")
        eq(t and #t or 0, want.lines or 0, e.key .. " today lines")
        eq(t and t[1] and t[1].text, want.first, e.key .. " first today line")
        eq(type(hb.running and hb.running()), want.running or "nil", e.key .. " running")
        eq(type(hb.progress and hb.progress()), want.progress or "nil", e.key .. " progress")
        eq(hb.helper and hb.helper.running and hb.helper.running(), want.helperRunning, e.key .. " helper running")
    end
end

local turnIn
for _, e in ipairs(entries) do if e.key == "TurnInRoute" then turnIn = e.hub end end
local seeds = {
    questie = function() local _ = QuestieDB.GetQuest end,
    ensure = function() ns.RepQuests.Ensure(576) end,
    index = function() R.StartIndex() end,
    turnIns = function() ns.RepTrackerItems.EnsureTurnIns(576) end,
    tsm = function() local _ = _G.TSM_API.GetCustomPriceValue end,
    error = function() error("boom") end,
}
local repHub
for _, e in ipairs(entries) do if e.key == "RepFinder" then repHub = e.hub end end
local targets = {
    { name = "today", tbl = turnIn, field = "today" },
    { name = "progress", tbl = repHub, field = "progress" },
    { name = "HubFactions", tbl = R, field = "HubFactions" },
    { name = "the quests preview", tbl = routeSources.quests, field = "preview" },
    { name = "the books preview", tbl = routeSources["books-here"], field = "preview" },
    { name = "the rep givers preview", tbl = routeSources.repgivers, field = "preview" },
    { name = "the rep hand-ins preview", tbl = routeSources.repitems, field = "preview" },
    { name = "the Route page's stop items", tbl = ns.RouteStopItems, field = "Of" },
    { name = "the Route page's sources panel", tbl = ns.RouteSourcesPanel, field = "Fill" },
}
for _, target in ipairs(targets) do
    local real = target.tbl[target.field]
    for key, seed in pairs(seeds) do
        target.tbl[target.field] = function(...) seed(); return real(...) end
        failures = Walk()
        target.tbl[target.field] = real
        ok(#failures > 0, "the guard reports a seeded " .. key .. " violation in " .. target.name)
        if key ~= "error" then ok(counts[key] > 0, "and the " .. key .. " counter moved") end
    end
end
eq(Join(Walk()), "", "the guard is clean again after the seeds")

do
    local function Previews()
        for key in pairs(counts) do counts[key] = 0 end
        local rows = {}
        for _, key in ipairs({ "repgivers", "repitems" }) do rows[key] = #routeSources[key].preview(25) end
        return rows
    end
    local clean = Previews()
    ok(clean.repgivers > 0 and clean.repitems > 0, "both previews list a stop through their real readers")
    eq(counts.questie + counts.ensure + counts.index + counts.build + counts.turnIns, 0, "and read no Questie data, index or build")
    local R_, I_ = ns.RepFinder, ns.RepTrackerItems
    local realPoint, realTurnIns = R_.MapPoint, I_.TurnIns
    R_.MapPoint = function(...) local _ = QuestieDB.GetQuest; return realPoint(...) end
    Previews()
    R_.MapPoint = realPoint
    ok(counts.questie > 0, "Questie read inside the real givers path trips the guard")
    I_.TurnIns = function(...) local _ = QuestieDB.GetQuest; return realTurnIns(...) end
    Previews()
    I_.TurnIns = realTurnIns
    ok(counts.questie > 0, "and inside the real hand-ins path")
    Previews()
    eq(counts.questie, 0, "clean again")
end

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

for _, e in ipairs(ns.Hub.Entries()) do
    local good, r = pcall(e.hub.running or function() end)
    ok(good, e.key .. ": running() does not throw")
    ok(not (good and type(r) == "table" and r.section == "helpers"), e.key .. ": no running entry names helpers")
    local todayOk, lines = pcall(e.hub.today or function() return {} end)
    ok(todayOk, e.key .. ": today() does not throw")
    lines = todayOk and lines or {}
    for _, line in ipairs(lines) do
        ok(line.section ~= "helpers" and line.color == nil, e.key .. ": no Ready line names helpers or sets a colour")
    end
end

do
    addon("Core/OptionsModel.lua")
    if not ns.BuildOptionsTable then addon("Core/Options.lua") end
    local order = {}
    for _, e in ipairs(ns.Hub.Entries()) do order[#order + 1] = e.key end
    local root = ns.BuildOptionsTable(ns.features, order, { isForever = true, isLoaded = function() return true end, settings = function() return {} end })
    local pages = {}
    for _, entry in ipairs(ns.OptionsModel.Entries(root)) do pages[entry.id] = true end
    local function CheckOwners(report)
        local checked, owned = {}, 0
        for _, section in ipairs(ns.Hub.Sections()) do
            local owner = ns.Hub.OwnerOf(section.id)
            if owner then
                owned = owned + 1
                checked[owner] = true
                report(pages[ns.OptionsPageId(owner)], section.id .. ": the owner " .. owner .. " has an options page")
            end
        end
        return checked, owned
    end
    local checked, owned = CheckOwners(ok)
    ok(checked.RepFinder, "the reputation section's owner is checked for an options page")
    ok(owned >= 3, "the real sections with an owner are checked")

    local realPageId, reports = ns.OptionsPageId, {}
    ns.OptionsPageId = function(owner) return owner == "RepFinder" and "helpers.missing" or realPageId(owner) end
    CheckOwners(function(good, name) reports[#reports + 1] = { good, name } end)
    ns.OptionsPageId = realPageId
    local failed
    for _, r in ipairs(reports) do if not r[1] then failed = r[2] end end
    eq(failed, "reputation: the owner RepFinder has an options page", "the guard reports an owner with no options page")
end
S.Restore()
