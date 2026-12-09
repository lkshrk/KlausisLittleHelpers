local TT = dofile(".tools/tests/tomtom_stub.lua")
local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local fx = assert(loadfile(".tools/tests/fixtures/repfinder_questie.lua"))()
local db = {
    [100] = { name = "Pouches", reputationReward = { { 576, 150 } }, objectives = { nil, nil, { { 900 } } } },
    [101] = { name = "More Pouches", reputationReward = { { 576, 100 } }, preQuestSingle = { 100 } },
    [102] = { name = "Done", reputationReward = { { 576, 75 } } },
    [103] = { name = "Wrong race", reputationReward = { { 576, 75 } } },
    [104] = { name = "Gated", reputationReward = { { 576, 75 } }, requiredMinRep = { 576, 3000 } },
    [105] = { name = "Other faction", reputationReward = { { 21, 75 } } },
    [117] = { name = "Fixed gate", reputationReward = { { 576, 40 } } },
    [118] = { name = "Fixed repeat", reputationReward = { { 576, 40 } } },
    [119] = { name = "Burrow job", reputationReward = { { 2747, 40 } } },
    [125] = { name = "In log gate", reputationReward = { { 576, 40 } } },
    [133] = { name = "No reward in Questie" },
    [150] = { name = "Sweetpaw Jam", reputationReward = { { 576, 30 } }, preQuestSingle = { 151 } },
    [151] = { name = "Of Friend and Fur" },
    [160] = { name = "Lead-in", reputationReward = { { 576, 50 } } },
    [161] = { name = "Middle", reputationReward = { { 576, 60 } }, preQuestSingle = { 160 }, requiredLevel = 42 },
    [162] = { name = "Follow-up", reputationReward = { { 576, 70 } }, preQuestSingle = { 161 } },
    [163] = { name = "Honored task", reputationReward = { { 576, 80 } }, preQuestSingle = { 162 }, requiredMinRep = { 576, 3000 } },
}
local states = { [101] = 7, [102] = 1, [103] = 6, [104] = 9, [125] = 2, [160] = 1, [162] = 7, [163] = 9 }
local h = fx.Install(db, states, env)
h.done[102], h.done[160] = true, true
local savedGlobals = {}
for _, k in ipairs({ "geterrorhandler", "UISpecialFrames", "hooksecurefunc" }) do savedGlobals[k] = { rawget(_G, k) } end
local caught
_G.geterrorhandler = function() return function(e) caught = e end end
_G.UISpecialFrames = {}
_G.hooksecurefunc = function() end

addon("Core/Reputation.lua"); addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Core/Skin.lua")
ns.IS_FOREVER = true
for _, f in ipairs({ "Palette", "Textures", "Style", "Menu", "Button", "IconButton", "ScrollArea", "ProgressBar", "ListRow", "GroupHeader", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton",
    "Section", "RequirementLine", "Window" }) do
    addon("Core/UI/" .. f .. ".lua")
end
addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Core/QuestItemCounts.lua")
for _, f in ipairs({ "Data/Factions", "Data/QuestFixes", "Data/Hints", "Logic/Standing", "Logic/Requirements", "Logic/Chains",
    "Logic/Grouping", "Givers", "Questie", "ChainNames", "RewardItems", "Model", "State", "Map", "Vendors", "MapMarks", "UI/Style", "UI/Crest", "UI/TopFrame", "UI/FactionRow", "UI/SearchBox", "UI/FilterButton", "UI/Overview", "UI/QuestRow", "UI/StepRow", "UI/QuestList",
    "UI/ItemEntry", "UI/DetailBody", "UI/DetailMapButton", "UI/DetailPage", "UI/VendorLine", "UI/RewardsPage", "UI/FactionPage", "UI/Window", "Events", "RepFinder" }) do
    addon("Features/RepFinder/" .. f .. ".lua")
end
local R = ns.RepFinder
local function Starred(id)
    for _, v in ipairs(R.Favourites()) do if v == id then return true end end
    return false
end
local settings, charData = {}, {}
ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
local countsDB = { global = {} }
ns.GetDB = function() return countsDB end
local printed = {}
ns.Print = function(msg) printed[#printed + 1] = msg end
ns.CreateListWindow = function() error("the rep finder must not build a list window") end
local travelCalls, travelOpts = 0, nil
local sources = {}
ns.RoutePlanner = {
    RegisterSource = function(k, s) sources[k] = s end,
    Ready = function() return true end,
    Active = function() return false end,
    TravelTimes = function(points, opts)
        travelCalls, travelOpts = travelCalls + 1, opts
        local out = {}
        for i in ipairs(points) do out[i] = 120 end
        return out
    end,
}

local spec = ns.features.RepFinder
eq(spec.optionalReason.Questie, "the quest lists", "a missing Questie reads Install Questie for the quest lists")
eq(spec.optionalReason.TomTom, "waypoints"); eq(spec.optionalReason.BtWQuests, "quest chain names")
local pending = {}
local clock = _G.C_Timer
local originalAfter = clock.After
clock.After = function(delay, fn) pending[#pending + 1] = { delay = delay, run = fn } end
ns.GetSettings("RepFinder").lastFaction = 576
R.SessionStart()
eq(ns.GetSettings("RepFinder").lastFaction, nil, "startup clears persisted faction")
R.OpenFaction(576)
R.SelectionClosed()
eq(pending[#pending].delay, 300, "close schedules five minutes")
local stale = pending[#pending].run
R.SelectionOpened()
stale()
eq(R.view.faction, 576, "reopening invalidates old timer")
R.SetSearch("timber")
R.SelectionClosed()
pending[#pending].run()
eq(R.view.faction, nil, "closed selection expires"); eq(R.view.search, nil, "and the search clears with it")
R.SetSearch("timber"); R.SelectionOpened(); eq(R.view.search, nil, "opening the window starts without a search")
ns.RouteState = { Meta = function() return { kind = "turnin", faction = 576 } end, Start = function() return true end }
R.OpenFaction(576)
R.SelectionClosed()
pending[#pending].run()
eq(R.view.faction, nil, "a running route no longer holds the closed selection")
eq(R.RouteChanged, nil)
ns.RouteState = nil
clock.After = originalAfter
ok(spec ~= nil, "feature registered")
eq(ns.FEATURE_CLIENTS.RepFinder, "forever"); eq(spec.alwaysOn, true); eq(spec.tab, "helpers"); eq(spec.title, "Rep Finder")
eq(spec.launcher.text, "Rep Finder"); eq(spec.requires, nil); eq(spec.optional[1], "Questie"); eq(spec.optional[2], "TomTom"); eq(spec.optional[3], "BtWQuests")
eq(spec.commands[1], "rep"); eq(spec.options, nil, "no options page"); eq(spec.disable, nil)
eq(spec.description, "Lists the reputation quests you can still do for the WoW Forever, Classic, battleground and Merchant's Favor factions, with what each one needs, marks their NPCs on the map and shows each faction's rewards.")
eq(spec.help, "Open with /klh rep, a key binding or the helpers menu. Click a faction to see its quests, and a quest to see what it needs. The map pin marks its NPC; the pin above the list marks the NPCs of every quest you can pick up.")

eq(R.MissingApi({ QuestieDB = {}, ZoneDB = {}, DistanceUtils = {} }), "QuestieDB.QuestPointers")
eq(R.MissingApi({ QuestieDB = { QuestPointers = {} }, ZoneDB = {}, DistanceUtils = {} }), "QuestieDB.DoableStates")
local qdb = { QuestPointers = {}, DoableStates = {}, QueryQuest = function() end, IsDoableVerbose = function() end, GetQuest = function() end, GetNPC = function() end }
eq(R.MissingApi({ QuestieDB = qdb, ZoneDB = { GetUiMapIdByAreaId = function() end }, DistanceUtils = { GetNearestFinisherOrStarter = function() end } }), nil)
eq(R.MissingApi({ QuestieDB = qdb, ZoneDB = {}, DistanceUtils = {} }), "ZoneDB.GetUiMapIdByAreaId")
local fullModules = { QuestieDB = qdb, ZoneDB = { GetUiMapIdByAreaId = function() end }, DistanceUtils = { GetNearestFinisherOrStarter = function() end } }
qdb.questKeys = { name = 1 }
eq(R.MissingApi(fullModules), "QuestieDB.questKeys.reputationReward", "field keys without the reputation reward")
qdb.questKeys = { reputationReward = 26 }
eq(R.MissingApi(fullModules), nil)

local timer = _G.C_Timer
local steps, after = 0, timer.After
timer.After = function(d, fn) steps = steps + 1; after(d, fn) end
local idx, calls = nil, 0
R.BuildIndex({ 1, 2, 3 }, function(id) return ({ [1] = { { 576, 150 } }, [2] = { { 576, -10 } }, [3] = { { 92, 50 } } })[id] end,
    { [576] = true }, 2, function(i) idx = i; calls = calls + 1 end)
eq(idx, nil, "index waits for the scheduler")
h.Flush()
eq(steps, 2, "two steps of two ids"); eq(calls, 1, "done once")
eq(#idx[576], 1); eq(idx[576][1], 1); eq(idx[92], nil)
timer.After = after
R.BuildIndex({}, function() end, {}, 2, function(i) idx = i end)
h.Flush()
eq(next(idx), nil, "empty index")
R.BuildIndex({ 1, 2, 3 }, function(id)
    if id == 2 then error("broken quest") end
    return id == 3 and { 7, { 576, 5 } } or { { 576, 1 } }
end, { [576] = true }, 10, function(i) idx = i end)
h.Flush()
eq(#idx[576], 2, "an erroring or malformed quest is skipped"); eq(idx[576][2], 3)

local quest = { Starts = { NPC = { 235903 } } }
local giver = R.GiverOf(quest, function() return { name = "Ekkal", spawns = { [16] = { { 42.0, 38.9 } } } } end,
    function() return nil end, function(area) return area == 16 and 1447 or nil end)
eq(giver.name, "Ekkal"); eq(giver.mapID, 1447); ok(math.abs(giver.x - 0.42) < 1e-9); ok(math.abs(giver.y - 0.389) < 1e-9)
local near = R.GiverOf(quest, function() error("not used") end, function() return { 50, 25 }, 16, "Near" end, function() return 1447 end)
eq(near.name, "Near"); eq(near.x, 0.5); eq(near.y, 0.25)
eq(R.GiverOf({ Starts = { Item = { 5 } } }, function() end, function() end, function() end), nil, "item starter has no giver")
local lost = R.GiverOf(quest, function() return { name = "Ekkal", spawns = { [16] = { { 42.0, 38.9 } } } } end,
    function() return nil end, function() return 99999 end)
eq(lost.zone, "Unknown zone", "a map without a zone name says so, never a number")
eq(R.GiverOf(nil, function() end, function() end, function() end), nil)

local done = {}
local completed = function(id) return done[id] == true end
local pre = R.Prereqs({ 10, 11 }, { 20, 21 }, completed)
eq(#pre, 3); eq(pre[1], 20); eq(pre[2], 21); eq(pre[3], 10)
done[11] = true; done[20] = true
pre = R.Prereqs({ 10, 11 }, { 20, 21 }, completed)
eq(#pre, 1); eq(pre[1], 21)
eq(#R.Prereqs(nil, nil, completed), 0)
local wrongSide = function(id) return id == 30 end
pre = R.Prereqs({ 30, 31 }, nil, completed, wrongSide, {})
eq(#pre, 1); eq(pre[1], 31, "a dropped alternative is skipped")
pre = R.Prereqs({ 31, 32 }, nil, completed, wrongSide, { [32] = true })
eq(pre[1], 32, "an alternative in the faction's quests is preferred")
eq(R.Prereqs({ 30 }, { 20 }, completed, wrongSide, {}), nil, "no reachable alternative")
done[31] = true
eq(#R.Prereqs({ 30, 31 }, nil, completed, wrongSide, {}), 0, "a completed alternative unlocks")
eq(R.ShortError("Interface/AddOns/Questie/Database/QuestieDB.lua:12: attempt to index nil"), "attempt to index nil")
eq(R.ShortError({}), "unknown error")
eq(R.BlockedText, nil, "version A block text is gone"); eq(R.UnmetStanding, nil); eq(R.StandingText, nil)

ns.Data.RepQuestFixes = {}
local QDB = h.modules.QuestieDB
local fullPointers = QDB.QuestPointers
QDB.QuestPointers = nil
spec.enable({})
eq(next(sources), nil, "the Rep Finder registers no route source")
for _, name in ipairs({ "RouteQuest", "RouteAll", "RegisterRouteSource" }) do eq(R[name], nil, name .. " is gone") end
eq(R.window, nil, "no window before the first open")
local scrolls, realScroll = {}, ns.UI.ScrollArea
ns.UI.ScrollArea = function(...) local area = realScroll(...); scrolls[area] = true; return area end
R.Toggle()
ns.UI.ScrollArea = realScroll
local win = R.window
ok(scrolls[win.overview.grid], "Rep Finder window owns its constructed overview scroll area")
eq(printed[1], "Rep Finder: Questie is still loading. Try again in a moment.")
eq(win.overview.headline.text, printed[1], "the overview shows the notice"); ok(#win.overview.rows > 0, "factions remain accessible")
eq(win.shown, true); eq(win.title.text, "Rep Finder"); eq(win:GetName(), "KLHRepFinderWindow"); eq(win:GetScale(), 1, "drawn at scale 1")
eq(win.width, 800, "the Dungeon Journal's width"); eq(win.height, 496, "and height"); eq(win.titleBar.height, 26)
eq(#_G.UISpecialFrames, 0, "Escape is the window's own")
local settingsOpened = {}
ns.OpenFeatureOptions = function(key) settingsOpened[#settingsOpened + 1] = key end
eq(win.settings, nil, "no settings gear: the Rep Finder has no options"); eq(#settingsOpened, 0)
R.Toggle(); eq(win.shown, false, "toggle closes")
QDB.QuestPointers = {}
local doable = QDB.DoableStates
QDB.DoableStates = nil
R.Toggle()
eq(printed[2], "Rep Finder: this Questie version isn't supported (QuestieDB.DoableStates missing).")
eq(win.overview.headline.text, printed[2])
R.Toggle()
QDB.DoableStates = doable
QDB.QuestPointers = { [105] = 1 }
R.Toggle()
h.Flush()
eq(win.overview.headline.text, "Rep Finder: Questie has no reputation quests for these factions. Update Questie or KLH.", "an empty index is a notice")
R.Toggle()
R.notice, R.index = nil, nil
local printedBefore = #printed
R.StartIndex(function() end, true)
eq(R.building, true, "a quiet caller starts a build")
R.Toggle()
eq(win.overview.headline.text, "Loading quests from Questie...")
R.Toggle(); R.Toggle(); R.Toggle(); R.Toggle()
local renders, realRender = 0, R.Render
R.Render = function() renders = renders + 1; return realRender() end
h.Flush()
R.Render = realRender
eq(renders, 1, "three opens during one build render once when it ends")
local forgot, realForget = 0, R.ForgetVendorLocations
R.ForgetVendorLocations = function() forgot = forgot + 1 end
R.Render()
R.ForgetVendorLocations = realForget
eq(forgot, 1, "a model rebuild forgets the vendor locations")
eq(#printed, printedBefore + 1, "the Rep Finder joining a quiet build still gets the empty-index notice, once")
eq(printed[#printed], "Rep Finder: Questie has no reputation quests for these factions. Update Questie or KLH.")
eq(win.overview.headline.text, printed[#printed], "and shows it instead of the loading text")
R.Toggle()
R.notice, R.index = nil, nil
R.StartIndex(function() end, true)
h.Flush()
eq(#printed, printedBefore + 1, "a quiet build alone prints nothing"); eq(R.notice, nil)
QDB.QuestPointers = fullPointers
ns.Data.RepQuestFixes = {
    [117] = { minRep = { 576, 3000 } }, [118] = { repeatable = true }, [119] = { minRep = { 2747, -3000 } },
    [125] = { minRep = { 576, 3000 } }, [130] = { rep = { { 576, 60 } }, quest = { name = "Not in Questie", npc = 8001, level = 50 } },
    [133] = { rep = { { 576, 70 } } },
}
printed = {}
ns.GetSettings("TurnInRoute").useHearth, ns.GetSettings("TurnInRoute").useTeleports = true, false

R.Toggle()
eq(R.window, win, "the window is built once")
eq(#printed, 0, "no notice with the full API")
eq(win.overview.headline.text, "Loading quests from Questie...")
h.Flush()
eq(win.overview.headline.shown, true); eq(win.page.shown, false); eq(win.overview.message.shown, false)
eq(travelOpts.hearth, true, "travel options follow the Turn-in Route settings"); eq(travelOpts.teleports, false)
local card
for _, f in ipairs(env.frames) do
    if f.star and f.shown and type(f.name) == "table" and f.name.text == "Timbermaw Hold" then card = f end
end
env.Fire(card, "OnClick"); eq(R.view.faction, 576); eq(win.page.shown, true); eq(ns.GetSettings("RepFinder").lastFaction, 576)
eq(win.overview.shown, false)
eq(win.page.detail.title.text, "Pouches", "first available quest selected")
local tm = win.model.byId[576]
eq(tm.recs[102], nil, "completed quests are dropped"); eq(tm.recs[103], nil, "wrong race is dropped"); eq(tm.recs[105], nil, "only wanted factions")
eq(tm.recs[104].reason, "Requires Friendly", "a reputation gate names the standing")
eq(tm.recs[117].state, "open"); eq(tm.recs[117].canStart, false, "a corrected gate blocks a quest Questie calls available")
eq(tm.recs[117].reason, "Requires Friendly")
eq(tm.recs[118].repeatable, true, "a corrected repeatable flag")
eq(tm.recs[125].inProgress, true); eq(tm.recs[125].reason, nil, "a quest in the log is never blocked")
eq(tm.recs[130].canStart, true, "a quest missing from Questie is listed and open"); eq(tm.recs[130].level, 50)
eq(tm.recs[133].rep, 70, "a reward fix indexes a quest Questie gives no reward")
eq(win.model.byId[2747].recs[119].reason, "Requires Unfriendly", "an undiscovered faction uses its start standing")

local additions = { [900001] = 2765, [900002] = 2819 }
for id, faction in pairs(additions) do
    db[id] = { name = "Synthetic reputation quest " .. id, reputationReward = { { faction, 125 } } }
    QDB.QuestPointers[id] = 1
    eq(R.BuildModel().byId[faction].recs[id], nil, "database additions require an index rebuild")
end
local rebuilt = false
R.StartIndex(function() rebuilt = true end)
h.Flush()
eq(rebuilt, true, "index rebuild completes")
local updated = R.BuildModel()
for id, faction in pairs(additions) do
    local indexed = false
    for _, questID in ipairs(R.index[faction] or {}) do if questID == id then indexed = true end end
    ok(indexed, "new explicit reputation reward is indexed for faction " .. faction)
    local rec = updated.byId[faction].recs[id]
    ok(rec ~= nil, "new indexed quest reaches the model for faction " .. faction)
    eq(rec.rep, 125, "the model retains the explicit reputation reward")
    eq(rec.canStart, true, "the available quest is not filtered or blocked")
end
QDB.QuestPointers[900001] = nil
R.StartIndex()
h.Flush()
eq(R.BuildModel().byId[2765].recs[900001], nil, "rebuilding replaces the index after a quest is removed")
ok(R.BuildModel().byId[2819].recs[900002] ~= nil, "rebuilding retains the other faction's quest")

states[100] = 2; env.FireEvent("QUEST_ACCEPTED"); h.Flush(); eq(win.page.detail.title.text, "Pouches", "selection kept across a refresh")
eq(win.model.byId[576].recs[100].inProgress, true, "the refresh reads the new state")
R.Toggle(); eq(win.shown, false); R.Toggle(); eq(win.page.shown, true, "reopens on the same faction")
env.Fire(win, "OnKeyDown", "ESCAPE"); eq(win.shown, false, "Escape closes the window from a faction page")
eq(R.view.faction, 576); eq(ns.GetSettings("RepFinder").lastFaction, 576, "closing keeps the remembered faction")
R.Toggle(); eq(win.page.shown, true, "and reopening restores it")
env.Fire(win.page.home, "OnClick"); eq(win.shown, true); eq(win.overview.shown, true, "Factions goes back")
eq(R.view.faction, nil); eq(ns.GetSettings("RepFinder").lastFaction, nil)
env.Fire(win, "OnKeyDown", "ESCAPE"); eq(win.shown, false, "Escape closes the overview too")
h.Flush()

local builds, build, built = 0, R.BuildModel, nil
R.BuildModel = function() builds = builds + 1; built = build(); return built end
R.Toggle()
eq(builds, 1, "one render per open"); eq(win.model, built, "win.model is the rendered model")
local realMenu = ns.UI.DropdownMenu
ns.UI.DropdownMenu = function() end
env.Fire(win.overview.hide, "OnClick")
eq(ns.GetSettings("RepFinder").hideFinished, true); eq(builds, 1, "Hide completed redraws without a rebuild")
eq(win.overview.filter.text, "Show: All"); eq(win.overview.hide.on, true); eq(R.OverviewFilter(), "all", "the filter choice stays")
env.Fire(win.overview.hide, "OnClick"); eq(ns.GetSettings("RepFinder").hideFinished, false); eq(win.overview.filter.text, "Show: All"); eq(win.overview.hide.on, false)
local stepTo = R.StepTarget(win.model, -1)
ok(stepTo, "the back arrow has a target"); eq(R.view.faction, nil, "asking for the target opens nothing")
env.Fire(win.overview.prev, "OnEnter")
eq(env.tooltip.lines[1].left, "Previous faction"); eq(env.tooltip.lines[2].left, win.model.byId[stepTo].faction.name, "the arrow names the faction it opens")
env.Fire(win.overview.prev, "OnLeave")
ns.UI.DropdownMenu = realMenu
env.Fire(card.star, "OnClick"); eq(Starred(576), true, "the star adds a favourite"); eq(builds, 1, "starring redraws without a rebuild")
eq(win.overview.shown, true, "starring does not open the faction"); eq(win.overview.rows[1].fm.faction.id, 576, "and moves it to the shelf")
env.Fire(win.overview.rows[1].star, "OnClick"); eq(Starred(576), false)
win.overview.search.box:SetText("timber"); env.Fire(win.overview.search.box, "OnTextChanged", true)
eq(R.view.search, "timber"); eq(builds, 1, "search redraws from the cached model")
eq(#win.overview.rows, 1); eq(win.overview.rows[1].fm.faction.id, 576, "search narrows the list")
env.Fire(win.overview.search.box, "OnEscapePressed"); eq(R.view.search, nil, "Escape clears the search")
ok(#win.overview.rows > 1, "and restores the list")
local kind = win.overview.headers[1].key
env.Fire(win.overview.headers[1], "OnClick"); eq(R.IsKindCollapsed(kind), true, "a group header collapses its kind")
eq(win.overview.headers[1].collapsed, true); env.Fire(win.overview.headers[1], "OnClick"); eq(R.IsKindCollapsed(kind), false)
local realDropdown = ns.UI.DropdownMenu
local menuItems
ns.UI.DropdownMenu = function(_, items) menuItems = items end
env.Fire(win.overview.filter, "OnClick"); menuItems[2].onClick()
eq(R.OverviewFilter(), "discovered"); eq(win.overview.filter.text, "Show: Discovered"); eq(builds, 1, "filters redraw without a rebuild")
env.Fire(win.overview.filter, "OnClick"); menuItems[1].onClick(); eq(R.OverviewFilter(), "all")
ns.UI.DropdownMenu = realDropdown
env.Fire(card, "OnClick"); eq(win.page.fm.faction.id, 576, "a card click opens the faction")
local order = ns.RepFinderLogic.OverviewLayout(win.model.factions, R.OverviewOptions()).order
env.Fire(win.page.next, "OnClick")
local at
for i, fm in ipairs(order) do if fm.faction.id == 576 then at = i end end
ok(at, "576 is in the display order")
local nextId = order[at % #order + 1].faction.id
eq(R.view.faction, nextId, "the arrow steps to the next faction in display order"); eq(win.page.fm.faction.id, nextId)
env.Fire(win.page.prev, "OnClick"); eq(R.view.faction, 576)
env.Fire(win.page.home, "OnClick"); eq(R.view.faction, nil, "home shows the overview"); eq(win.overview.shown, true)
env.Fire(win.overview.next, "OnClick"); eq(R.view.faction, order[1].faction.id, "next on the overview opens the first faction")
env.Fire(win.page.home, "OnClick"); env.Fire(win.overview.prev, "OnClick")
eq(R.view.faction, order[#order].faction.id, "prev on the overview opens the last faction"); eq(win.page.shown, true)
env.Fire(win.page.home, "OnClick")
env.Fire(card, "OnClick")
local function RowOf(id)
    for _, row in ipairs(win.page.rows) do if row.rec and row.rec.id == id then return row end end
end
eq(RowOf(104), nil, "the later group starts collapsed")
env.Fire(win.page:Header("later"), "OnClick")
eq(R.IsCollapsed("later"), false, "the header click stores the collapse"); ok(RowOf(104), "and the rows follow")
eq(RowOf(101), nil, "a chain step blocked only by the step before it is no row of its own")
eq(win.page:Header("later").collapsed, false)
env.Fire(RowOf(100), "OnClick"); eq(R.view.selected[576], 100, "a row click selects"); eq(win.page.detail.title.text, "Pouches")
eq(R.view.expanded[100], true, "and expands the row's chain")
ok(#win.page.steps >= 2 and #win.page.steps == #RowOf(100).rec.entry.chain, "its steps show as rows in the list")
local selectStep, spied = R.SelectStep, nil
R.SelectStep = function(factionId, id) spied = { factionId, id }; return selectStep(factionId, id) end
env.Fire(win.page.steps[2], "OnClick"); eq(R.view.selected[576], 101, "a step click selects the later step"); eq(R.view.expanded[100], true, "and leaves the chain open")
R.SelectStep = selectStep
eq(spied and spied[2], 101, "a step row selects through R.SelectStep"); eq(spied and spied[1], 576)
env.Fire(RowOf(100), "OnClick"); eq(R.view.expanded[100], nil, "a click on the open chain's row collapses it"); eq(R.view.selected[576], 100, "and selects the row's quest")
env.Fire(RowOf(100).chainButton, "OnClick"); eq(R.view.expanded[100], true); eq(R.view.selected[576], 100, "the chain icon opens it and selects its first open step")
env.Fire(RowOf(100).chainButton, "OnClick"); eq(R.view.expanded[100], nil, "the chain icon collapses it")
env.Fire(RowOf(100), "OnClick"); eq(R.view.expanded[100], true)
local middle = RowOf(161)
ok(middle, "a chain with a done lead-in lists its current step"); eq(RowOf(162), nil); eq(RowOf(163), nil)
eq(middle.rec.chainRep.remaining, 210); eq(middle.rep.text, "+210", "the row shows the chain still to earn from the model")
eq(middle.chainButton.shown, true); eq(middle.title.text, "Middle", "without BtWQuests the title is the quest")
env.Fire(middle, "OnClick"); eq(R.view.expanded[160], true, "the row expands the chain keyed by its head")
eq(R.view.expanded[100], nil, "and the other open chain collapses")
local kinds = {}
for i, st in ipairs(win.page.steps) do kinds[i] = st.markKind end
eq(table.concat(kinds, ","), "done,current,todo,gate", "the markers follow the real model")
eq(win.page.steps[1].rep.text, "+" .. R.StepRep(160, 576), "a done step's rep comes from R.StepRep"); eq(win.page.steps[1].rep.text, "+50")
local gated = win.page.steps[4]
ok(gated.step.gateReason, "the own gate carries its reason")
env.Fire(gated, "OnEnter"); eq(env.tooltip.lines[2].left, gated.step.gateReason, "the lock's tooltip names the gate"); env.Fire(gated, "OnLeave")
env.Fire(win.page.home, "OnClick"); eq(win.overview.shown, true, "Factions goes back to the overview")
eq(builds, 1, "view actions redraw the cached model and never rebuild it")
env.Fire(win.overview.filter, "OnClick"); eq(ns.UI.IsMenuOpen(win.overview.filter), true, "the Show menu opens")
R.Toggle(); eq(win.shown, false); eq(ns.UI.IsMenuOpen(), false, "hiding the window closes the Show menu")
R.Toggle(); env.Fire(win.overview.filter, "OnClick"); eq(ns.UI.IsMenuOpen(win.overview.filter), true)
R.OpenFaction(576); R.Redraw(); eq(win.page.shown, true); eq(ns.UI.IsMenuOpen(), false, "the faction page closes the Show menu")
R.ShowOverview(); R.Redraw()
local expiry, timerAfter = {}, _G.C_Timer.After
_G.C_Timer.After = function(delay, fn) expiry[#expiry + 1] = fn end
win.overview.search.box:SetText("timber"); env.Fire(win.overview.search.box, "OnTextChanged", true)
R.OpenFaction(576); R.Redraw(); eq(R.view.search, "timber", "a faction opened from a search keeps it")
R.Toggle(); eq(win.shown, false); expiry[#expiry]()
_G.C_Timer.After = timerAfter
R.Toggle(); eq(win.overview.shown, true, "after the expiry the window opens on the overview")
eq(win.overview.search.box.text, "", "with an empty box"); eq(R.view.search, nil)
win.overview.search.box:SetText("timber"); env.Fire(win.overview.search.box, "OnTextChanged", true)
R.Toggle(); R.Toggle(); eq(win.overview.search.box.text, "", "a quick reopen starts without the search too")
local typing = win.overview.search.box
typing:SetFocus(); typing:SetText("timber "); env.Fire(typing, "OnTextChanged", true)
R.Render(); eq(typing.text, "timber ", "a data refresh keeps the typed text and its trailing space")
eq(typing:HasFocus(), true, "and the focus"); eq(R.view.search, "timber")
env.Fire(typing, "OnEscapePressed"); typing:ClearFocus()
env.Fire(card, "OnClick")
local addonLoaded = ns.AddonLoaded
ns.AddonLoaded = function(name) return name == "BtWQuests" or addonLoaded(name) end
_G.BtWQuestsCharacters = { GetPlayer = function() return {} end }
_G.BtWQuestsDatabase = {
    GetQuestItem = function(_, id) return id >= 160 and id <= 163 and { item = { type = "chain", id = 7 } } or nil end,
    GetChainName = function(_, id) return id == 7 and "The Middle Way" or nil end,
}
R.Render()
middle = RowOf(161)
eq(middle.title.text, "The Middle Way", "the title is the BtWQuests chain name"); eq(middle.rec.chainName, "The Middle Way")
eq(middle.sub.text, "|cff808080Next:|r Middle", "line 2 names the next quest"); eq(middle.subState.text, " \194\183 Level 42", "then its level")
eq(middle.subState.shown, true)
ns.AddonLoaded, _G.BtWQuestsCharacters, _G.BtWQuestsDatabase = addonLoaded, nil, nil
R.view.expanded[160] = nil; R.Render()

R.SelectStep(576, 150); R.Render()
local jam = win.page.detail.reqLines[1]
env.Fire(win.page.next, "OnEnter"); eq(env.tooltip.lines[1].left, "Next faction")
eq(env.tooltip.lines[2].left, win.model.byId[R.StepTarget(win.model, 1)].faction.name, "the faction page arrows name their target too")
env.Fire(win.page.next, "OnLeave")
eq(win.page.detail.title.text, "Sweetpaw Jam")
eq(jam.text.text, "Complete Of Friend and Fur"); eq(jam.outsideIcon.icon.iconName, "questAvailable", "an outside prerequisite shows it can be picked up")
local ar, ag, ab = ns.UI.Accent()
local function Tinted(c, r, g, b) return math.abs(c[1] - r) < 1e-6 and math.abs(c[2] - g) < 1e-6 and math.abs(c[3] - b) < 1e-6 end
local own = { jam.text.textColor[1], jam.text.textColor[2], jam.text.textColor[3] }
ok(not Tinted(jam.text.textColor, ar, ag, ab), "a clickable line starts untinted")
env.Fire(jam, "OnEnter"); eq(GameTooltip:IsShown(), true); eq(env.tooltip.lines[1].left, "Mark on the map"); eq(env.tooltip.lines[2].left, "Ekkal (Azshara)", "the line offers its giver on the map")
ok(Tinted(jam.text.textColor, own[1], own[2], own[3]), "hovering keeps the line's own colour; the wash shows the hover")
env.Fire(jam, "OnLeave"); ok(Tinted(jam.text.textColor, own[1], own[2], own[3]), "and leaving keeps it")
local showPrereq, marked
showPrereq, R.ShowPrereqOnMap = R.ShowPrereqOnMap, function(req) marked = req end
env.Fire(jam, "OnMouseUp", "RightButton"); eq(marked, nil, "a right click shows nothing")
env.Fire(jam, "OnMouseUp", "MiddleButton"); eq(marked, nil, "a middle click shows nothing")
env.Fire(jam, "OnMouseUp", "LeftButton")
eq(marked.questId, 151, "a click marks the prerequisite's giver on the map"); eq(marked.giver.name, "Ekkal")
states[151] = 2; R.Render(); jam = win.page.detail.reqLines[1]
eq(jam.outsideIcon.icon.iconName, "questInProgress"); marked = nil
env.Fire(jam, "OnMouseUp", "LeftButton"); eq(marked, nil, "a prerequisite in the log is not clickable")
states[151] = 26; R.Render(); jam = win.page.detail.reqLines[1]
eq(jam.outsideIcon.shown, false, "a prerequisite not available yet has only the line's own lock")
env.Fire(jam, "OnMouseUp", "LeftButton"); eq(marked, nil, "an unavailable prerequisite is not clickable")
local flat = { jam.text.textColor[1], jam.text.textColor[2], jam.text.textColor[3] }
env.Fire(jam, "OnEnter"); eq(GameTooltip:IsShown(), false, "and offers nothing")
ok(Tinted(jam.text.textColor, flat[1], flat[2], flat[3]), "a line that is not clickable gets no hover tint"); env.Fire(jam, "OnLeave")
states[151] = nil
R.SelectStep(576, 101); R.Render()
eq(win.page.detail.reqLines[1].text.text, "Complete Pouches", "a prerequisite in the faction's set has no state")
env.Fire(win.page.detail.reqLines[1], "OnMouseUp", "LeftButton"); eq(marked, nil)
R.ShowPrereqOnMap = showPrereq

local showOnMap, markAll = R.ShowOnMap, R.MarkAll
marked = nil
local savedTomTom = rawget(_G, "TomTom")
_G.TomTom = TT({ AddWaypoint = function() end })
local mapped
R.ShowOnMap = function(rec) mapped = rec end
local onDone
R.MarkAll = function(fm, redraw) marked, onDone = fm, redraw end
env.Fire(win.page.detail.mapButton, "OnClick")
eq(mapped.giver.name, "Ekkal", "the map pin shows the quest on the map")
eq(RowOf(130).routeButton, nil, "rows carry no route button")
env.Fire(win.page.markAll, "OnClick"); eq(marked.faction.id, 576, "the mark control marks the faction")
ok(not win.page.markAll.pressed, "the mark control is never pressed")
eq(type(onDone), "function", "the window passes a redraw for a deferred add")
marked = nil; env.Fire(win.page.markAll, "OnClick"); eq(marked.faction.id, 576, "a second click marks again, never clears")
R.ShowOnMap, R.MarkAll = showOnMap, markAll
_G.TomTom = savedTomTom
h.Flush()

local before = #env.timers
builds = 0
env.FireEvent("UPDATE_FACTION")
env.FireEvent("BAG_UPDATE_DELAYED")
eq(#env.timers, before + 1, "refresh is throttled")
h.Flush(); eq(builds, 1, "one refresh for both events")
for _, event in ipairs({ "QUEST_TURNED_IN", "QUEST_REMOVED", "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP" }) do
    builds = 0; env.FireEvent(event); h.Flush(); eq(builds, 1, event .. " refreshes")
end
builds = 0; env.FireEvent("GET_ITEM_INFO_RECEIVED", 123, true); h.Flush(); eq(builds, 0, "unrelated item information does not rebuild quests")
local progress = { id = 100, items = { { 10, 900 } } }
_G.GetQuestID = function() return progress.id end
_G.GetNumQuestItems = function() return #progress.items end
_G.GetQuestItemInfo = function(list, i)
    local item = progress.items[i]
    if list == "required" and item then return "Pouch", 1, item[1], 1, true, item[2] end
end
builds = 0; env.FireEvent("QUEST_PROGRESS"); h.Flush()
eq(countsDB.global.RepTracker.counts[100][900], 10, "the Rep Finder learns a quest dialog's counts")
eq(builds, 1, "a learned count refreshes the shown window")
eq(win.model.byId[576].recs[100].items[1].need, 10, "and the record shows the amount needed")
builds = 0; env.FireEvent("QUEST_PROGRESS"); h.Flush(); eq(builds, 0, "a dialog with known counts does not rebuild")
local testRec = win.model.byId[576].recs[100]
local oldStart = testRec.startItem
testRec.startItem = { id = 987654, name = "Loading item..." }
env.FireEvent("GET_ITEM_INFO_RECEIVED", 987654, true); h.Flush()
eq(builds, 1, "quest start item completion refreshes the model")
testRec.startItem = oldStart
local fmExtra = win.model.byId[576].extra
win.model.byId[576].extra = { [9001] = { id = 9001, items = { { id = 987655, name = "Loading item..." } } } }
builds = 0; env.FireEvent("GET_ITEM_INFO_RECEIVED", 987655, true); h.Flush()
eq(builds, 1, "an outside chain step's item refreshes the model")
win.model.byId[576].extra = fmExtra
local calls0 = travelCalls
env.FireEvent("BAG_UPDATE_DELAYED"); h.Flush(); eq(travelCalls, calls0, "a bag refresh reuses the travel times")
before, builds = #env.timers, 0
env.FireEvent("PLAYER_LEVEL_UP", 41); env.FireEvent("PLAYER_LEVEL_UP", 42)
eq(#env.timers, before + 1, "level ups are throttled")
h.Flush(); eq(builds, 1, "a level up rebuilds the model once"); eq(travelCalls, calls0, "and reuses the travel times")
env.FireEvent("ZONE_CHANGED_NEW_AREA"); h.Flush(); eq(travelCalls, calls0 + 1, "a zone change recomputes the travel times")
R.Toggle(); R.Toggle(); eq(travelCalls, calls0 + 2, "reopening recomputes the travel times")

builds = 0
env.combat = true
env.FireEvent("QUEST_TURNED_IN"); h.Flush()
eq(builds, 0, "no refresh during combat")
env.combat = false
env.FireEvent("PLAYER_REGEN_ENABLED")
eq(builds, 1, "refresh runs after combat")
R.Toggle(); eq(win.shown, false)
local hiddenTimers = #env.timers
env.FireEvent("UPDATE_FACTION")
eq(#env.timers, hiddenTimers, "no refresh while hidden")

env.combat = true
R.Toggle(); eq(win.shown, true, "the window opens in combat too"); eq(win.keyboard, false, "keyboard capture waits for combat end")
env.combat = false
env.FireEvent("PLAYER_REGEN_ENABLED"); eq(win.keyboard, true, "and starts after it")

ns.GetSettings("RepFinder").windowPoint = { "TOPLEFT", "TOPLEFT", 40, -60 }
R.OpenFaction(576); R.Render()
ns.GetSettings("RepFinder").lastFaction = 529
builds = 0
spec.onReset()
eq(win.points[1][1], "TOPLEFT", "a profile reset restores the position"); eq(win.points[1][3], "TOPLEFT")
eq(win.points[1][4], 40); eq(win.points[1][5], -60); eq(builds, 1, "and re-renders")
eq(R.view.faction, nil, "profile changes discard persisted faction"); eq(ns.GetSettings("RepFinder").lastFaction, nil)
R.Toggle()

R.BuildModel = build
R.OpenFaction(576)
caught = nil
QDB.IsDoableVerbose = function() error("Questie/Database/QuestieDB.lua:9: boom", 0) end
R.Toggle()
eq(win.overview.message.text, "Rep Finder: couldn't read Questie (boom).", "a Questie error is one message")
eq(win.overview.shown, true)
ok(caught and caught:find("boom", 1, true), "and goes to the error handler")
eq(R.view.faction, nil, "the error leaves the faction page"); eq(ns.GetSettings("RepFinder").lastFaction, 576, "and keeps the saved faction")
env.Fire(win, "OnKeyDown", "ESCAPE"); eq(win.shown, false, "one Escape closes the window after an error")

for k, s in pairs(savedGlobals) do _G[k] = s[1] end
h.Restore()
