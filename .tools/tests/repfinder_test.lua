local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local fx = assert(loadfile(".tools/tests/fixtures/repfinder_questie.lua"))()
local db = {
    [100] = { name = "Pouches", reputationReward = { { 576, 150 } }, objectives = { nil, nil, { { 900 } } } },
    [101] = { name = "More Pouches", reputationReward = { { 576, 100 } }, preQuestSingle = { 100 } },
    [102] = { name = "Done", reputationReward = { { 576, 75 } } },
    [103] = { name = "Wrong race", reputationReward = { { 576, 75 } } },
    [104] = { name = "Gated", reputationReward = { { 576, 75 } }, requiredMinRep = { 576, 3000 } },
    [105] = { name = "Other faction", reputationReward = { { 92, 75 } } },
    [117] = { name = "Fixed gate", reputationReward = { { 576, 40 } } },
    [118] = { name = "Fixed repeat", reputationReward = { { 576, 40 } } },
    [119] = { name = "Burrow job", reputationReward = { { 2747, 40 } } },
    [125] = { name = "In log gate", reputationReward = { { 576, 40 } } },
    [133] = { name = "No reward in Questie" },
    [150] = { name = "Sweetpaw Jam", reputationReward = { { 576, 30 } }, preQuestSingle = { 151 } },
    [151] = { name = "Of Friend and Fur" },
}
local states = { [101] = 7, [102] = 1, [103] = 6, [104] = 9, [125] = 2 }
local h = fx.Install(db, states, env)
h.done[102] = true
local savedGlobals = {}
for _, k in ipairs({ "geterrorhandler", "UISpecialFrames", "hooksecurefunc" }) do savedGlobals[k] = { rawget(_G, k) } end
local caught
_G.geterrorhandler = function() return function(e) caught = e end end
_G.UISpecialFrames = {}
_G.hooksecurefunc = function() end

addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Core/Skin.lua")
ns.IS_FOREVER = true
for _, f in ipairs({ "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ProgressBar", "ListRow", "GroupHeader",
    "Section", "RequirementLine", "Toast", "Window" }) do
    addon("Core/UI/" .. f .. ".lua")
end
for _, f in ipairs({ "Data/Factions", "Data/QuestFixes", "Data/Hints", "Logic/Standing", "Logic/Requirements", "Logic/Chains",
    "Logic/Grouping", "Givers", "Questie", "RewardItems", "Model", "State", "Route", "UI/Style", "UI/Crest", "UI/TopFrame", "UI/FactionCard", "UI/Overview", "UI/ChainList", "UI/QuestRow", "UI/ZoneHeader", "UI/QuestList",
    "UI/DetailPage", "UI/RewardsPage", "UI/FactionPage", "UI/Window", "Events", "RepFinder" }) do
    addon("Features/RepFinder/" .. f .. ".lua")
end
local R = ns.RepFinder
local settings, charData = {}, {}
ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
local printed = {}
ns.Print = function(msg) printed[#printed + 1] = msg end
ns.CreateListWindow = function() error("the rep finder must not build a list window") end
local travelCalls, travelOpts = 0, nil
local sources, planned = {}
ns.RouteSources = { CancelPlanning = function() end }
ns.RoutePlanner = {
    RegisterSource = function(k, s) sources[k] = s end,
    Ready = function() return true end,
    Intent = function() return 1 end,
    Active = function() return false end,
    ShowEmpty = function(kind, keys, message) planned = { empty = message, kind = kind, keys = keys } end,
    PlanSources = function(keys, _, done) planned = { keys = keys, stops = sources.repfinder.collect() }; done("Route: 1 quest giver.", true) end,
    TravelTimes = function(points, opts)
        travelCalls, travelOpts = travelCalls + 1, opts
        local out = {}
        for i in ipairs(points) do out[i] = 120 end
        return out
    end,
}

local spec = ns.features.RepFinder
eq(spec.optionalReason, nil, "optional Questie is not described as providing waypoints")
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
R.SelectionClosed()
pending[#pending].run()
eq(R.view.faction, nil, "closed selection expires")
local meta, active = { kind = "turnin", faction = 576 }, true
ns.RouteState = { Meta = function() return meta end, Start = function() return active end }
R.OpenFaction(576)
local count = #pending
R.SelectionClosed()
eq(#pending, count, "matching turn-in route suspends expiry immediately")
R.RouteChanged()
eq(#pending, count, "matching route suspends expiry")
active = false
R.RouteChanged()
eq(pending[#pending].delay, 300, "route end starts a fresh timeout")
pending[#pending].run()
eq(R.view.faction, nil, "selection expires after route ends")
R.OpenFaction(576)
active, meta.faction = true, 92
R.SelectionClosed()
pending[#pending].run()
eq(R.view.faction, nil, "another faction route does not extend selection")
ns.RouteState = nil
clock.After = originalAfter
ok(spec ~= nil, "feature registered")
eq(ns.FEATURE_CLIENTS.RepFinder, "forever"); eq(spec.alwaysOn, true); eq(spec.tab, "helpers"); eq(spec.title, "Rep Finder")
eq(spec.launcher.text, "Rep Finder"); eq(spec.requires, nil); eq(spec.optional[1], "Questie"); eq(spec.optional[2], "TomTom")
eq(spec.commands[1], "rep"); eq(spec.options, nil, "no options page"); eq(spec.disable, nil)
eq(spec.description, "Lists the reputation quests you can still do for the Forever endgame factions, with what each one needs, and routes you to their quest givers.")
eq(spec.help, "Open with /klh rep, a key binding or the helpers menu. Click a faction to see its quests, and a quest to see what it needs. Route takes you to its quest giver; Route all routes you to every quest you can pick up.")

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
eq(sources.repfinder ~= nil, true, "the route source registers")
eq(R.window, nil, "no window before the first open")
local scrolls, realScroll = {}, ns.UI.ScrollArea
ns.UI.ScrollArea = function(...) local area = realScroll(...); scrolls[area] = true; return area end
R.Toggle()
ns.UI.ScrollArea = realScroll
local win = R.window
ok(scrolls[win.overview.grid], "Rep Finder window owns its constructed overview scroll area")
eq(printed[1], "Rep Finder: Questie is still loading. Try again in a moment.")
eq(win.overview.headline.text, printed[1], "the overview shows the notice"); ok(#win.overview.cards > 0, "factions remain accessible")
eq(win.shown, true); eq(win.title.text, "Rep Finder"); eq(win:GetName(), "KLHRepFinderWindow"); eq(win:GetScale(), 1, "drawn at scale 1")
eq(win.width, 800, "the Dungeon Journal's width"); eq(win.height, 496, "and height"); eq(win.titleBar.height, 26)
eq(#_G.UISpecialFrames, 0, "Escape is the window's own")
local settingsOpened = {}
ns.OpenFeatureOptions = function(key) settingsOpened[#settingsOpened + 1] = key end
ok(win.settings ~= nil, "the title bar has a settings gear")
env.Fire(win.settings, "OnEnter"); eq(env.tooltip.text, "Settings"); env.Fire(win.settings, "OnLeave")
env.Fire(win.settings, "OnClick"); eq(settingsOpened[1], "RepFinder", "the gear opens the Rep Finder's settings page")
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
charData.repFinder = { routeFactions = { 576 } }
planned = nil; sources.repfinder.refresh(); sources.repfinder.refresh(); h.Flush()
eq(planned.empty, "Rep Finder: Questie has no reputation quests for these factions. Update Questie or KLH.", "empty production index shows its notice")
eq(planned.kind, "pickup"); eq(planned.keys[1], "repfinder")
eq(win.overview.headline.text, "Rep Finder: Questie has no reputation quests for these factions. Update Questie or KLH.", "an empty index is a notice")
R.Toggle()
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
planned = nil; sources.repfinder.refresh(); h.Flush()
ok(planned ~= nil, "refresh joins production index already in progress")
eq(win.overview.headline.shown, true); eq(win.page.shown, false); eq(win.overview.message.shown, false)
eq(travelOpts.hearth, true, "travel options follow the Turn-in Route settings"); eq(travelOpts.teleports, false)
local card
for _, f in ipairs(env.frames) do
    if f.crest and f.shown and type(f.name) == "table" and f.name.text == "Timbermaw Hold" then card = f end
end
env.Fire(card, "OnClick"); eq(R.view.faction, 576); eq(win.page.shown, true); eq(ns.GetSettings("RepFinder").lastFaction, 576)
eq(win.overview.shown, false)
eq(win.page.detail.title.text, "Pouches", "first available quest selected")
local tm = win.model.byId[576]
eq(tm.recs[102], nil, "completed quests are dropped"); eq(tm.recs[103], nil, "wrong race is dropped"); eq(tm.recs[105], nil, "only wanted factions")
eq(tm.recs[104].reason, "Needs Friendly", "a reputation gate names the standing")
eq(tm.recs[117].state, "open"); eq(tm.recs[117].canStart, false, "a corrected gate blocks a quest Questie calls available")
eq(tm.recs[117].reason, "Needs Friendly")
eq(tm.recs[118].repeatable, true, "a corrected repeatable flag")
eq(tm.recs[125].inProgress, true); eq(tm.recs[125].reason, nil, "a quest in the log is never blocked")
eq(tm.recs[130].canStart, true, "a quest missing from Questie is listed and open"); eq(tm.recs[130].level, 50)
eq(tm.recs[133].rep, 70, "a reward fix indexes a quest Questie gives no reward")
eq(win.model.byId[2747].recs[119].reason, "Needs Unfriendly", "an undiscovered faction uses its start standing")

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
env.Fire(win.overview.hide, "OnClick"); eq(ns.GetSettings("RepFinder").hideFinished, true); eq(builds, 1, "Hide completed redraws without a rebuild")
eq(win.overview.hide.pressed, true)
env.Fire(win.overview.hide, "OnClick"); eq(ns.GetSettings("RepFinder").hideFinished, false)
env.Fire(card, "OnClick"); eq(win.page.fm.faction.id, 576, "a card click opens the faction")
local order = win.model.factions
env.Fire(win.page.next, "OnClick")
eq(R.view.faction, order[2].faction.id, "the arrow steps to the next faction"); eq(win.page.fm.faction.id, order[2].faction.id)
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
eq(RowOf(101), nil, "the later group starts collapsed")
env.Fire(win.page:Header("later"), "OnClick")
eq(R.IsCollapsed("later"), false, "the header click stores the collapse"); ok(RowOf(101), "and the rows follow")
eq(win.page:Header("later").collapsed, false)
env.Fire(RowOf(101), "OnClick"); eq(R.view.selected[576], 101, "a row click selects"); eq(win.page.detail.title.text, "More Pouches")
env.Fire(RowOf(101).chainButton, "OnClick"); eq(R.view.expanded[101], true, "the chain button expands the row")
ok(#win.page.steps >= 2 and #win.page.steps == #RowOf(101).rec.chain, "and its steps show as rows in the list")
env.Fire(win.page.detail.chainToggle, "OnClick"); eq(R.view.detailChain[101], true, "the detail chain toggles")
env.Fire(win.page.home, "OnClick"); eq(win.overview.shown, true, "Factions goes back to the overview")
eq(builds, 1, "view actions redraw the cached model and never rebuild it")
env.Fire(card, "OnClick")

R.Select(576, 150); R.Render()
local jam = win.page.detail.reqLines[1]
eq(win.page.detail.title.text, "Sweetpaw Jam")
eq(jam.text.text, "Complete Of Friend and Fur (available now)", "an outside prerequisite says it is available")
local ar, ag, ab = ns.UI.Accent()
local function Tinted(c, r, g, b) return math.abs(c[1] - r) < 1e-6 and math.abs(c[2] - g) < 1e-6 and math.abs(c[3] - b) < 1e-6 end
local own = { jam.text.textColor[1], jam.text.textColor[2], jam.text.textColor[3] }
ok(not Tinted(jam.text.textColor, ar, ag, ab), "a routable line starts untinted")
env.Fire(jam, "OnEnter"); eq(GameTooltip:IsShown(), true); eq(env.tooltip.text, "Route to Ekkal", "the line offers the route")
ok(Tinted(jam.text.textColor, ar, ag, ab), "hovering a routable line tints its text with the accent")
env.Fire(jam, "OnLeave"); ok(Tinted(jam.text.textColor, own[1], own[2], own[3]), "leaving restores its own colour")
planned = nil
env.Fire(jam, "OnMouseUp", "RightButton"); eq(planned, nil, "a right click does not route")
env.Fire(jam, "OnMouseUp", "MiddleButton"); eq(planned, nil, "a middle click does not route")
env.Fire(jam, "OnMouseUp", "LeftButton")
eq(#planned.stops, 1, "routing the prerequisite plans one stop"); eq(planned.stops[1].name, "Ekkal")
eq(planned.stops[1].questIds[1], 151); eq(planned.stops[1].quests[1], "Of Friend and Fur"); eq(planned.stops[1].pickup, true)
eq(win.toast.text.text, "Route: 1 quest giver.", "and toasts the result")
eq(charData.repFinder.routeFactions[1], 576, "routing records the selected faction per character")
sources.repfinder.refresh()
local refreshed = {}
for _, stop in ipairs(planned.stops) do refreshed[stop.questIds[1]] = true end
ok(refreshed[130], "refresh uses the real model's available quest")
ok(not refreshed[100], "refresh excludes a quest already in the log")
ok(not refreshed[101], "refresh excludes the real model's blocked quest")
states[151] = 2; R.Render(); jam = win.page.detail.reqLines[1]
eq(jam.text.text, "Complete Of Friend and Fur (in progress)"); planned = nil
env.Fire(jam, "OnMouseUp", "LeftButton"); eq(planned, nil, "a prerequisite in the log does not route")
states[151] = 26; R.Render(); jam = win.page.detail.reqLines[1]
eq(jam.text.text, "Complete Of Friend and Fur (not available yet)")
env.Fire(jam, "OnMouseUp", "LeftButton"); eq(planned, nil, "an unavailable prerequisite does not route")
local flat = { jam.text.textColor[1], jam.text.textColor[2], jam.text.textColor[3] }
env.Fire(jam, "OnEnter"); eq(GameTooltip:IsShown(), false, "and offers no route")
ok(Tinted(jam.text.textColor, flat[1], flat[2], flat[3]), "a non-routable line gets no hover tint"); env.Fire(jam, "OnLeave")
states[151] = nil
R.Select(576, 101); R.Render()
eq(win.page.detail.reqLines[1].text.text, "Complete Pouches", "a prerequisite in the faction's set has no state")
env.Fire(win.page.detail.reqLines[1], "OnMouseUp", "LeftButton"); eq(planned, nil)

local showOnMap, routeQuest, routeAll = R.ShowOnMap, R.RouteQuest, R.RouteAll
local routed, routedAll
R.ShowOnMap = function(rec) return "Showing " .. rec.giver.name .. " on the map." end
R.RouteQuest = function(rec, toast) routed = rec; toast("Route: 1 quest giver.") end
R.RouteAll = function(fm, toast) routedAll = fm; toast("Route: 2 quest givers.") end
env.Fire(win.page.detail.mapButton, "OnClick")
eq(win.toast.text.text, "Showing Ekkal on the map.", "Show on Map toasts its result"); eq(win.toast.shown, true)
eq(RowOf(130).routeButton, nil, "rows carry no route button")
env.Fire(RowOf(130), "OnClick"); env.Fire(win.page.detail.routeButton, "OnClick"); eq(routed.id, 130, "Route in the detail routes the selected quest")
eq(win.toast.text.text, "Route: 1 quest giver.")
env.Fire(win.page.routeAll, "OnClick"); eq(routedAll.faction.id, 576, "Route all routes the faction")
eq(win.toast.text.text, "Route: 2 quest givers.")
R.ShowOnMap, R.RouteQuest, R.RouteAll = showOnMap, routeQuest, routeAll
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
local testRec = win.model.byId[576].recs[100]
local oldStart = testRec.startItem
testRec.startItem = { id = 987654, name = "Loading item..." }
env.FireEvent("GET_ITEM_INFO_RECEIVED", 987654, true); h.Flush()
eq(builds, 1, "quest start item completion refreshes the model")
testRec.startItem = oldStart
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
