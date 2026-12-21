local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()

local now, epoch = 1000, 1700000000
local fakeDB = { char = {}, global = {}, profile = { features = {} } }
local factions = {
    [576] = { name = "Timbermaw Hold", standing = 9000 },
    [609] = { name = "Cenarion Circle", standing = 0 },
}
local listed = { 576, 609 }
local listCalls = 0
local bagCount, totalCount = {}, {}
local loot = {}
local quest = { id = 8466, items = { { count = 5, itemID = 21377 } } }
local secretText
local printed = {}

local THRESHOLDS = { { -42000, 1 }, { -6000, 2 }, { -3000, 3 }, { 0, 4 }, { 3000, 5 }, { 9000, 6 }, { 21000, 7 }, { 42000, 8 }, { 43000, 8 } }
local function Data(id)
    local f = factions[id]
    if not f then return end
    local cur, nxt, reaction = -42000, -6000, 1
    for i = 1, #THRESHOLDS - 1 do
        if f.standing >= THRESHOLDS[i][1] then cur, nxt, reaction = THRESHOLDS[i][1], THRESHOLDS[i + 1][1], THRESHOLDS[i][2] end
    end
    return { factionID = id, name = f.name, currentStanding = f.standing, currentReactionThreshold = cur,
        nextReactionThreshold = nxt, reaction = reaction, isHeader = false }
end

_G.GetBuildInfo = function() return "1.0", "1", "", 16001 end
_G.C_AddOns = { IsAddOnLoaded = function() return false end }
_G.geterrorhandler = function() return function(e) error(e, 0) end end
_G.LibStub = function(name) if name == "AceDB-3.0" then return { New = function() return fakeDB end } end end
_G.SlashCmdList = {}
_G.print = function(msg) printed[#printed + 1] = msg end
_G.GetTime = function() return now end
_G.time = function() return epoch end
_G.issecretvalue = function(v) return secretText ~= nil and v == secretText end
_G.UnitFactionGroup = function() return "Alliance" end
_G.FACTION_STANDING_INCREASED = "Reputation with %s increased by %d."
_G.C_Reputation = {
    GetNumFactions = function() listCalls = listCalls + 1; return #listed end,
    GetFactionDataByIndex = function(i) return Data(listed[i]) end,
    GetFactionDataByID = function(id) return Data(id) end,
}
_G.C_Item = {
    GetItemCount = function(id, bank) return (bank and totalCount[id]) or bagCount[id] or 0 end,
    GetItemInfo = function(id) if id == 21377 then return "Deadwood Headdress Feather", nil, 1, nil, nil, nil, nil, nil, nil, 133940 end end,
}
_G.GetQuestID = function() return quest.id end
_G.GetNumQuestItems = function() return #quest.items end
_G.GetQuestItemInfo = function(kind, i)
    local item = quest.items[i]
    if kind == "required" and item then return "Item", 1, item.count, 1, true, item.itemID end
end
_G.GetNumLootItems = function() return #loot end
_G.GetLootSlotLink = function(i) return "|cffffffff|Hitem:" .. loot[i].id .. "::::|h[x]|h|r" end
_G.GetLootSlotInfo = function(i) return 0, "x", loot[i].qty, nil, 1 end
_G.GetLootSlotType = function() return 1 end
_G.GetLootSourceInfo = function(i) return loot[i].guid, loot[i].qty end
_G.IsFishingLoot = function() return false end
_G.GetRealZoneText = function() return "Felwood" end
_G.GetSubZoneText = function() return "" end

local tickers = {}
_G.C_Timer.NewTicker = function(_, fn)
    local t = { fn = fn }
    function t.Cancel() t.cancelled = true end
    tickers[#tickers + 1] = t
    return t
end
local function Ticker()
    for i = #tickers, 1, -1 do if not tickers[i].cancelled then return tickers[i] end end
end

local probe = CreateFrame("Frame")
local FrameMethods = getmetatable(probe).__index
FrameMethods.RegisterUnitEvent = function(self, event, unit) self.events[event] = unit end

local questieReady, ensureQuiet, buildCalls, emptyIndex = true, {}, 0, false
local REPEATABLES = { [576] = { { id = 8466, rep = 50, items = { 21377 } }, { id = 8467, rep = 50, items = { 21377 } } } }
local FILES = {
    "Core/Core.lua", "Core/Reputation.lua", "Core/GlobalPatterns.lua", "Core/QuestItemCounts.lua", "Core/UI.lua", "Core/Skin.lua",
    "Core/UI/Palette.lua", "Core/UI/Textures.lua", "Core/UI/Style.lua", "Core/UI/Menu.lua", "Core/UI/ProgressBar.lua",
    "Core/UI/WatcherParts.lua", "Core/UI/Watcher.lua",
    "Features/RepFinder/Data/Factions.lua",
    "Features/RepTracker/Data/TurnInCounts.lua", "Features/RepTracker/RepTrackerLogic.lua",
    "Features/RepTracker/RepTrackerTurnIns.lua", "Features/RepTracker/RepTrackerState.lua",
    "Features/RepTracker/RepTrackerLines.lua", "Features/RepTracker/RepTrackerEvents.lua", "Features/RepTracker/RepTrackerItems.lua",
    "Features/RepTracker/RepTrackerRoute.lua", "Features/RepTracker/RepTracker.lua", "Features/RepTracker/RepTrackerHub.lua",
    "Features/FarmTracker/FarmTrackerLogic.lua", "Features/FarmTracker/FarmTrackerLoot.lua", "Features/FarmTracker/FarmTracker.lua",
}

local function Boot()
    env.RunTimers(0)
    for _, f in ipairs(env.frames) do f.events = {} end
    tickers = {}
    ns = { Data = {} }
    for _, path in ipairs(FILES) do addon(path) end
    ns.RepQuests = {
        Ensure = function(fn, quiet)
            ensureQuiet[#ensureQuiet + 1] = quiet
            if not questieReady then return false end
            fn()
            return true
        end,
        Repeatables = function(id)
            buildCalls = buildCalls + 1
            return not emptyIndex and REPEATABLES[id] or {}
        end,
        HasIndex = function() return questieReady and not emptyIndex end,
    }
    env.FireEvent("PLAYER_LOGIN")
end

Boot()
local spec = ns.features.RepTracker
ok(spec ~= nil, "registers on Forever")
eq(spec.page, nil); eq(spec.pageOrder, 3); ok(spec.alwaysOn, "always on"); eq(spec.commands[1], "repfarm")
eq(spec.defaults.idleMinutes, 5); eq(spec.defaults.recentMinutes, 10)
eq(ns.FEATURE_CLIENTS.RepTracker, "forever")
eq(spec.title, "Rep Tracker"); eq(spec.launcher.text, "Toggle rep tracking")
eq(spec.optional[1], "Questie"); eq(spec.optionalReason.Questie, "turn-in values")
local RT, W = ns.RepTracker, ns.UI.Watcher
local function Fire(event, ...) env.FireEvent(event, ...) end
local function Header() return W.Frame().header.text end
local function Settle() env.RunTimers(0) end

local ownSide = 0
for _, f in ipairs(ns.Data.RepFactions) do
    if f.side == nil or f.side == "Alliance" then ownSide = ownSide + 1 end
end
ok(ownSide < #ns.Data.RepFactions, "the data has factions of the other side")
ns.RunCommand("repfarm")
ok(RT.Current() ~= nil, "/klh repfarm starts a session")
eq(buildCalls, ownSide, "a session start builds the turn-ins of every faction of the player's side")
eq(W.Shown(), "rep"); ok(W.Frame():IsShown())
eq(Header(), "Reputation - waiting for a kill")
ok(Ticker() ~= nil, "a session runs a ticker")
ns.RunCommand("repfarm")
eq(RT.Current(), nil, "a second /klh repfarm stops it")
ok(not W.Frame():IsShown(), "and hides the watcher")
ok(Ticker() == nil, "the ticker stops")

secretText = "Reputation with Timbermaw Hold increased by 50."
RT.Toggle()
factions[576].standing = 9050
Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", secretText)
Fire("UPDATE_FACTION"); Fire("UPDATE_FACTION"); Settle()
eq(RT.Current().faction, nil, "a secret chat text plus an UPDATE_FACTION diff does not set the faction")
eq(RT.Current().factions[576].gain, 50, "the diff still counts the gain, once")
secretText = nil
factions[576].standing = 9055
Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Timbermaw Hold increased by 5.")
eq(RT.Current().faction, 576, "a readable chat gain sets the faction")
eq(buildCalls, ownSide, "setting a cached faction rebuilds nothing")
eq(RT.Current().manual, false)
eq(RT.Current().factions[576].gain, 55)
Fire("UPDATE_FACTION"); Settle()
eq(RT.Current().factions[576].gain, 55, "a second signal for the same change adds nothing")
eq(Header(), "Reputation - Timbermaw Hold")
factions[609].standing = 25
Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Cenarion Circle increased by 25.")
eq(RT.Current().faction, 576, "a later gain for another faction keeps the tracked one")
eq(RT.Current().factions[609].gain, 25)

local calls = listCalls
Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Nobody increased by 5.")
ok(listCalls > calls, "an unknown name rebuilds the name cache")
calls = listCalls
Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Nobody increased by 5.")
eq(listCalls, calls, "only once")
eq(RT.Current().faction, 576)
local rebuilds = 0
local realRebuild = ns.RepTrackerEvents.RebuildNames
ns.RepTrackerEvents.RebuildNames = function() rebuilds = rebuilds + 1; realRebuild() end
for _, name in ipairs({ "Ghost A", "Ghost B", "Ghost A", "Ghost B" }) do
    Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with " .. name .. " increased by 5.")
end
eq(rebuilds, 2, "two unknown names in turn rebuild once each, not on every message")
ns.RepTrackerEvents.RebuildNames = realRebuild

factions[2747] = { name = "Barkskin Burrow", standing = -3000 }
listed[#listed + 1] = 2747
factions[2747].standing = -2850
Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Barkskin Burrow increased by 150.")
eq(RT.Current().factions[2747].gain, 150, "a first-seen faction counts its readable chat amount once")
Fire("UPDATE_FACTION"); Settle()
eq(RT.Current().factions[2747].gain, 150)

loot = { { id = 21377, qty = 5, guid = "Creature-1" }, { id = 2589, qty = 2, guid = "Creature-1" } }
Fire("LOOT_READY"); Fire("LOOT_READY")
eq(RT.Current().factions[576].looted[21377], 5, "LOOT_READY twice before LOOT_CLOSED counts once")
eq(RT.Current().factions[576].looted[2589], nil, "other items are not counted")
Fire("LOOT_CLOSED")
Fire("LOOT_READY"); Fire("LOOT_CLOSED")
eq(RT.Current().factions[576].looted[21377], 5, "the same corpse is not counted again")
loot = { { id = 21377, qty = 3, guid = "Item-1" } }
Fire("LOOT_READY"); Fire("LOOT_CLOSED")
eq(RT.Current().factions[576].looted[21377], 8, "container loot counts")

local frame = W.Frame()
env.Fire(frame.pause, "OnClick")
eq(RT.Current().paused, true, "the pause button pauses the rep session")
eq(Header(), "Reputation - Timbermaw Hold (Paused)", "and the watcher redraws")
loot = { { id = 21377, qty = 5, guid = "Creature-2" } }
Fire("LOOT_READY"); Fire("LOOT_CLOSED")
eq(RT.Current().factions[576].looted[21377], 8, "loot while paused counts nothing")
factions[576].standing = 9155
Fire("UPDATE_FACTION"); Settle()
eq(RT.Current().factions[576].gain, 55, "a gain while paused counts nothing")
env.Fire(frame.pause, "OnClick")
eq(RT.Current().paused, false)
eq(Header(), "Reputation - Timbermaw Hold")
factions[576].standing = 9205
Fire("FACTION_STANDING_CHANGED", 576, 9205)
eq(RT.Current().factions[576].gain, 105, "resuming does not count the paused gain")

bagCount[21377], totalCount[21377] = 3, 15
Fire("BAG_UPDATE_DELAYED")
local m = RT.Model()
eq(m.held[21377], 3, "before a bank visit held is bags only")
eq(m.itemNames[21377] and m.itemNames[21377].icon, 133940, "the model keeps the item icon")
eq(m.bankState, "unknown")
local view = ns.RepTrackerLines.View(m)
eq(view.hint.text, "Bank not seen: open your bank once")
Fire("BANKFRAME_OPENED")
m = RT.Model()
eq(m.held[21377], 15, "a bank visit gives held 15"); eq(m.bankState, "fresh")
eq(ns.RepTrackerLines.View(m).hint, nil, "and no hint")
eq(fakeDB.char.repTracker.bank.counts[21377], 12)
Fire("BANKFRAME_CLOSED")
eq(fakeDB.char.repTracker.bank.counts[21377], 12, "closing the bank keeps the snapshot")
local function toLine(model, label)
    for _, l in ipairs(ns.RepTrackerLines.View(model).summary) do if l.label == label .. ":" then return l end end
end
m = RT.Model()
ok(m.elapsed < 60, "the session is under a minute old")
eq(toLine(m, "To Revered").value, "-", "under a minute of looting gives no item rate")
now = now + 600
m = RT.Model()
eq(m.recentRate, nil, "no rep in the last 10 minutes")
local to = toLine(m, "To Revered")
ok(to.value:find(" items only$"), "the To line runs on the looted items")
eq(to.tooltip[3][1], "From turn-in items looted this session: 480 rep/hour.", "8 feathers, 3 of them a part hand-in, at 50 per 5")
eq(to.tooltip[4][1], "No reputation from kills in the last 10 minutes.")
eq(to.value, "24h 16m items only", "11,645 rep after the held feathers at 480 an hour")
RT.TogglePause()
now = now + 1000
eq(toLine(RT.Model(), "To Revered").value, "24h 16m items only", "paused time does not dilute the item rate")
RT.TogglePause()

quest.id = 8466
Fire("QUEST_PROGRESS")
eq(fakeDB.global.RepTracker.counts[8466][21377], 5, "QUEST_PROGRESS stores the learned count")
eq(#printed, 0, "a count matching the table is not reported")
quest.id, quest.items = 8467, { { count = 6, itemID = 21377 } }
local learnedBuilds = buildCalls
Fire("QUEST_PROGRESS")
eq(fakeDB.global.RepTracker.counts[8467][21377], 6)
eq(buildCalls, learnedBuilds, "a learned count rebuilds the turn-ins from the cached repeatables")
ok(printed[1] and printed[1]:find("8467", 1, true), "a count differing from the table is reported")
Fire("QUEST_PROGRESS"); eq(#printed, 1, "once")
quest.id, quest.items = 1234, { { count = 6, itemID = 21377 } }
local unknownBuilds, unknownPrinted = buildCalls, #printed
Fire("QUEST_PROGRESS")
eq(fakeDB.global.RepTracker.counts[1234][21377], 6, "any quest's dialog is learned for the Rep Finder")
eq(#printed, unknownPrinted, "a quest outside the turn-ins is not reported"); eq(buildCalls, unknownBuilds)
fakeDB.global.RepTracker.counts[1234] = nil
fakeDB.global.RepTracker.counts[8467] = nil
quest.id, quest.items = 8466, { { count = 5, itemID = 21377 } }

Fire("QUEST_COMPLETE")
factions[576].standing = 9255
Fire("FACTION_STANDING_CHANGED", 576)
Fire("QUEST_TURNED_IN", 8466, 0, 0)
Fire("QUEST_FINISHED")
eq(RT.Current().factions[576].turnInGain, 50, "a hand-in gain is a turn-in gain")
now = now + 3
Ticker().fn()
eq(fakeDB.char.repTracker.observed[8466].rep, 50, "the ticker settles the observed value")
local rt = ns.RepTrackerEvents.Runtime()
eq(rt.window.open, false, "QUEST_FINISHED closes the quest window")

Fire("QUEST_COMPLETE")
Fire("QUEST_TURNED_IN", 8467, 0, 0)
factions[576].standing = 9305
Fire("FACTION_STANDING_CHANGED", 576)
Fire("QUEST_FINISHED")
eq(RT.Current().factions[576].turnInGain, 100, "a gain after QUEST_TURNED_IN is still the turn-in's")
eq(RT.Current().faction, 576)
now = now + 3
Ticker().fn()
eq(fakeDB.char.repTracker.observed[8467].rep, 50, "and settles as its observed value")
Fire("QUEST_COMPLETE")
Fire("QUEST_TURNED_IN", 8466, 0, 0)
Fire("QUEST_FINISHED")
factions[576].standing = 9355
Fire("UPDATE_FACTION"); Settle()
eq(RT.Current().factions[576].turnInGain, 150, "also when the gain follows QUEST_FINISHED")
now = now + 3
Ticker().fn()
now = now + 600
Fire("QUEST_COMPLETE")
factions[576].standing = 9405
Fire("FACTION_STANDING_CHANGED", 576)
Fire("QUEST_TURNED_IN", 8466, 0, 0)
Fire("QUEST_FINISHED")
now = now + 3
Ticker().fn()
m = RT.Model()
eq(m.recentRate, nil, "a hand-in in the window is no kill rate")
eq(toLine(m, "Rep/hour").value, "-")
ok(toLine(m, "To Revered").value:find(" items only$"), "kills give nothing and items are handed in: still items only")

local s = RT.Current()
local before = s.factions[576].gain
Fire("PLAYER_LOGOUT")
factions[576].standing = 9400
now = now + 500
epoch = epoch + 7200
questieReady, ensureQuiet = false, {}
Boot()
RT, W = ns.RepTracker, ns.UI.Watcher
ok(RT.Current() ~= nil, "the session survives a reload")
eq(W.Shown(), "rep", "the watcher shows it again")
ok(Ticker() ~= nil, "and the ticker runs")
eq(RT.Current().factions[576].gain, before, "the offline change is not counted")
eq(RT.Model().hasTurnIns, false, "turn-ins wait for Questie after login")
env.RunTimers(5)
eq(#ensureQuiet, 2, "a failed Ensure retries after 5 s")
Ticker().fn()
eq(#ensureQuiet, 2, "the ticker waits while a retry is pending")
env.RunTimers(100)
eq(#ensureQuiet, 4, "three retries at most")
eq(RT.Model().hasTurnIns, false, "the retries ran out")
now = now + 1
Ticker().fn()
eq(#ensureQuiet, 5, "then the ticker tries again")
now = now + 29
Ticker().fn()
eq(#ensureQuiet, 5, "at most every 30 s")
questieReady, emptyIndex = true, true
now = now + 1
Ticker().fn()
eq(#ensureQuiet, 6); eq(RT.Model().hasTurnIns, false, "a build that ends without an index has no turn-ins")
now = now + 30
Ticker().fn()
eq(#ensureQuiet, 7, "and keeps polling")
emptyIndex = false
now = now + 30
Ticker().fn()
eq(#ensureQuiet, 8)
eq(RT.Model().hasTurnIns, true, "a later tick builds the turn-ins once the index is ready")
now = now + 60
Ticker().fn()
eq(#ensureQuiet, 8, "no poll once built")
for i = 1, #ensureQuiet do eq(ensureQuiet[i], true, "the Rep Tracker asks quietly") end
questieReady = false
ns.RepTrackerItems.EnsureTurnIns(576)
env.RunTimers(5)
eq(#ensureQuiet, 10, "a failed Ensure retries after 5 s")
questieReady = true
env.RunTimers(10)
eq(#ensureQuiet, 11, "and succeeds on a later retry")
env.RunTimers(100)
eq(#ensureQuiet, 11, "no retry after a success")
factions[576].standing = 9450
Fire("FACTION_STANDING_CHANGED", 576)
eq(RT.Current().factions[576].gain, before + 50, "a real gain after a reload counts")
Fire("BAG_UPDATE_DELAYED")
m = RT.Model()
eq(m.bankState, "stale")
eq(m.held[21377], 15, "a stale bank keeps the saved count")
local hint = ns.RepTrackerLines.View(m).hint
ok(hint and hint.text:find("^Bank count from "), "after a reload the hint reads Bank count from ...")
eq(hint.text, "Bank count from 2 h ago")

spec = ns.features.RepTracker
local options = spec.options()
eq(options.recentMinutes.min, 5); eq(options.recentMinutes.max, 60); eq(options.recentMinutes.max, ns.RepTrackerState.MAX_RECENT_MINUTES, "the option max is the sample horizon"); eq(options.recentMinutes.step, 1)
eq(options.recentMinutes.name, "Rate window (minutes)")
eq(options.idleMinutes.min, 0); eq(options.idleMinutes.max, 60)
eq(options.idleMinutes.name, "Pause after idle minutes (0 = never)")
local session = RT.Current()
session.samples[576] = { { 10, 100 }, { 900, 200 } }
session.seconds, session.segmentStart = 1000, now
m = RT.Model()
eq(m.recentMinutes, 10)
eq(m.recentRate, 200 / (600 / 3600), "the default window counts the last 10 minutes")
options.recentMinutes.set(nil, 20)
eq(options.recentMinutes.get(), 20)
m = RT.Model()
eq(m.recentMinutes, 20, "the setter changes the window")
eq(m.recentRate, 300 / (1000 / 3600), "the ETA rate uses the new window")
ok(ns.RepTrackerLines.View(m).summary[4].tooltip[2][1]:find("Last 20 minutes", 1, true), "and the tooltip names it")
options.recentMinutes.set(nil, 10)

options.idleMinutes.set(nil, 5)
eq(options.idleMinutes.get(), 5)
local start = now
factions[576].standing = factions[576].standing + 5
Fire("FACTION_STANDING_CHANGED", 576)
eq(session.lastActivity, start, "a gain is activity")
for _ = 1, 299 do now = now + 1; Ticker().fn() end
eq(RT.Current().paused, false, "not paused before the idle minutes")
now = now + 1
Ticker().fn()
eq(RT.Current().paused, true, "300 s without a gain pauses the session")
ok(W.Frame().header.text:find(" %(Paused%)$"), "the title ends in (Paused)")
env.Fire(W.Frame().pause, "OnClick")
options.idleMinutes.set(nil, 0)
now = now + 10000
Ticker().fn()
eq(RT.Current().paused, false, "0 never pauses")
options.idleMinutes.set(nil, 5)

local title = W.Frame().titleButton
ok(title:IsShown(), "the title is a button")
eq(RT.MODE.titleVerb, "Open Reputation")
eq(RT.MODE.titleDetail[1], "Shows the tracked faction in Klausi's Little Helpers."); eq(RT.MODE.titleDetail[2], "Right-click: choose faction.")
env.Fire(title, "OnEnter")
eq(env.tooltip.lines[1].left, "Open Reputation"); eq(env.tooltip.lines[2].left, RT.MODE.titleDetail[1]); eq(env.tooltip.lines[3].left, RT.MODE.titleDetail[2])
env.Fire(title, "OnLeave")
do
    local opens, menus = {}, 0
    ns.Hub = { Open = function(section, target) opens[#opens + 1] = { section, target }; return true end }
    local realMenu = ns.UI.DropdownMenu
    ns.UI.DropdownMenu = function(...) menus = menus + 1; return realMenu(...) end
    env.Fire(title, "OnClick", "LeftButton")
    eq(#opens, 1, "title left opens the faction"); eq(opens[1][1], "reputation"); eq(opens[1][2].faction, RT.Current().faction)
    eq(menus, 0, "a left click opens no menu")
    ns.UI.CloseMenus()
    env.Fire(title, "OnClick", "RightButton")
    eq(menus, 1, "right keeps the menu"); eq(#opens, 1, "and records no Open")
    ns.UI.CloseMenus()
    local curSession = RT.Current()
    local faction = curSession.faction
    curSession.faction = nil
    env.Fire(title, "OnClick", "LeftButton")
    eq(#opens, 2); eq(opens[2][1], "reputation"); eq(opens[2][2], nil, "no faction: no target")
    curSession.faction = faction
    ns.Hub.Open = function() opens[#opens + 1] = { "refused" }; return false end
    menus = 0
    env.Fire(title, "OnClick", "LeftButton")
    eq(menus, 1, "left click falls back to the faction menu when the section does not open")
    ns.UI.CloseMenus()
    menus, opens[#opens] = 0, nil
    ns.Hub = nil
    env.Fire(title, "OnClick", "LeftButton")
    eq(menus, 1, "left click with ns.Hub nil opens the faction menu"); eq(#opens, 2, "and records no Open")
    ns.UI.CloseMenus()
    ns.UI.DropdownMenu = realMenu
end
env.Fire(title, "OnClick", "RightButton")
local menu
for _, f in ipairs(env.frames) do if f.strata == "FULLSCREEN_DIALOG" and f:IsShown() then menu = f end end
ok(menu ~= nil, "a title click opens the dropdown")
local anchor = menu.owner
eq(anchor.points[1][1], "TOPLEFT"); eq(anchor.points[1][2], title); eq(anchor.points[1][3], "TOPLEFT")
ok(anchor.width >= 200, "the menu anchor is wider than the title text")
eq(anchor.height, title.height)
eq(menu.points[1][2], anchor); eq(menu.points[1][3], "BOTTOMLEFT", "the menu opens below the title's left edge")
local items = menu.items
eq(items[1].text, "Timbermaw Hold", "gained factions first, largest gain first")
eq(items[2].text, "Barkskin Burrow"); eq(items[3].text, "Cenarion Circle")
ok(items[4].divider, "then a divider")
local names = {}
for i = 5, #items do if items[i].text then names[items[i].text] = items[i] end end
ok(names["Theramore Expeditionary Force"] ~= nil, "data factions for the player's side")
eq(names["Darkspear Raiders"], nil, "not the other side's")
eq(names["Timbermaw Hold"], nil, "a gained faction is not listed twice")
ok(items[#items - 1].divider); eq(items[#items].text, "Automatic")
eq(items[#items].isActive, true, "Automatic is the current choice")
eq(items[1].isActive, false)
items[3].onClick()
eq(RT.Current().faction, 609); eq(RT.Current().manual, true)
eq(W.Frame().header.text, "Reputation - Cenarion Circle (set)")
ns.UI.CloseMenus()
env.Fire(title, "OnClick")
items = menu.items
eq(items[3].isActive, true, "the manual faction is the current choice"); eq(items[#items].isActive, false)
items[#items].onClick()
eq(RT.Current().faction, nil, "Automatic clears the faction"); eq(RT.Current().manual, false)
ns.UI.CloseMenus()

printed = {}
ns.RunCommand("repfarm timb")
eq(RT.Current().faction, 576, "/klh repfarm <faction> with a session sets the faction")
eq(RT.Current().manual, true)
ok(RT.Current().factions[576].gain > 0, "and keeps the session")
ns.RunCommand("repfarm zzz")
eq(printed[1], "|cff0cd29dKLH:|r Rep Tracker: no faction matches zzz.")
factions[700] = { name = "Timber Two", standing = 0 }
listed[#listed + 1] = 700
ns.RunCommand("repfarm timber")
ok(printed[2]:find("Rep Tracker: Timber Two, Timbermaw Hold", 1, true), "several matches are listed")
eq(RT.Current().faction, 576)
local builds = buildCalls
RT.SetFaction(700)
eq(buildCalls, builds + 1, "a faction outside the data builds only its own turn-ins")
RT.SetFaction(576)
eq(buildCalls, builds + 1)

local resets = spec.options()
eq(resets.resetFaction.confirmText, "Clear this faction's reputation history on this character?")
eq(resets.resetAll.confirmText, "Clear all reputation history on this character?")
ok(resets.resetFaction.confirm and resets.resetAll.confirm, "both resets confirm")
eq(resets.resetFaction.disabled(), false)
local store = fakeDB.char.repTracker
store.history = { [576] = { seconds = 10, gain = 5, turnInGain = 0, looted = {} }, [609] = { seconds = 1, gain = 1, turnInGain = 0, looted = {} } }
resets.resetFaction.func()
eq(store.history[576], nil, "reset this faction clears its history"); ok(store.history[609] ~= nil, "only its")
resets.resetAll.func()
eq(store.history, nil, "reset all clears every faction")
RT.SetFaction(nil)
eq(resets.resetFaction.disabled(), true, "disabled without a tracked faction")

ns.GetSettings("Watcher").point = { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 77, y = 66 }
spec.onReset()
eq(W.Frame().points[1][4], 77, "onReset re-places the watcher")
ok(fakeDB.char.repTracker.session ~= nil, "and keeps character data")
ok(fakeDB.global.RepTracker.counts[8466] ~= nil, "and the learned counts")

local FT = ns.FarmTracker
RT.Stop()
FT.ToggleFarming()
eq(W.Shown(), "farm")
RT.Toggle()
eq(W.Shown(), "rep", "starting rep while farming shows rep")
ok(W.Frame().switch:IsShown(), "and the switch shows")
FT.ResetArea()
eq(W.Shown(), "rep", "an automatic farm restart does not switch the shown mode")
env.Fire(W.Frame().switch, "OnClick")
eq(W.Shown(), "farm")
env.Fire(W.Frame().stop, "OnClick")
eq(W.Shown(), "rep", "stopping farm shows rep")
env.Fire(W.Frame().stop, "OnClick")
eq(RT.Current(), nil, "the stop button stops the rep session")
ok(not W.Frame():IsShown())

questieReady, ensureQuiet = false, {}
Boot()
RT = ns.RepTracker
RT.Toggle()
env.RunTimers(100)
eq(#ensureQuiet, 4, "a new session tries once and retries three times")
now = now + 1
Ticker().fn()
eq(#ensureQuiet, 5, "then the ticker polls")
RT.Stop()
RT.Toggle()
env.RunTimers(100)
eq(#ensureQuiet, 9)
now = now + 1
Ticker().fn()
eq(#ensureQuiet, 10, "a new session's first poll past the retries is not throttled by the last session's")
RT.Stop()

RT.Toggle()
Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Latecomer increased by 5.")
factions[2748] = { name = "Latecomer", standing = 100 }
listed[#listed + 1] = 2748
RT.Stop()
RT.Toggle()
factions[2748].standing = 105
Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Latecomer increased by 5.")
ok(RT.Current().factions[2748] ~= nil and RT.Current().factions[2748].gain == 5, "a name unknown in the last session resolves in the next, and its chat gain counts")
factions[2749] = { name = "Standing First", standing = 200 }
listed[#listed + 1] = 2749
factions[2749].standing = 230
Fire("FACTION_STANDING_CHANGED", 2749, 230)
Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Standing First increased by 30.")
ok(RT.Current().factions[2749] ~= nil and RT.Current().factions[2749].gain == 30,
    "a first standing event without an amount does not swallow the chat gain")
ns.RepTrackerEvents.Tick()
factions[2749].standing = 240
Fire("FACTION_STANDING_CHANGED", 2749)
eq(RT.Current().factions[2749].gain, 40, "a chat-seeded faction is not seeded again on the next tick")
factions[2750] = { name = "Silent Rise", standing = 300 }
listed[#listed + 1] = 2750
factions[2750].standing = 320
Fire("FACTION_STANDING_CHANGED", 2750)
now = now + 3
ns.RepTrackerEvents.Tick()
factions[2750].standing = 345
Fire("FACTION_STANDING_CHANGED", 2750)
ok(RT.Current().factions[2750] ~= nil and RT.Current().factions[2750].gain == 25,
    "a first sighting no chat gain seeds is seeded on the next tick after the window, so later gains count")
factions[2751] = { name = "Quiet Rise", standing = 400 }
listed[#listed + 1] = 2751
factions[2751].standing = 410
Fire("FACTION_STANDING_CHANGED", 2751)
now = now + 3
factions[2751].standing = 430
Fire("FACTION_STANDING_CHANGED", 2751)
ok(RT.Current().factions[2751] ~= nil and RT.Current().factions[2751].gain == 20,
    "a later standing event after the window seeds from the first sighting without a tick")
RT.Stop()

local wardens
for _, f in ipairs(ns.Data.RepFactions) do
    if not factions[f.id] and f.name then wardens = f; break end
end
printed = {}
RT.Toggle()
ns.RunCommand("repfarm " .. wardens.name:lower())
eq(RT.Current().faction, wardens.id, "an undiscovered data faction is found by its data name")
local burrow
for _, f in ipairs(ns.Data.RepFactions) do
    if not factions[f.id] and (f.start or 0) ~= 0 then burrow = f; break end
end
RT.SetFaction(burrow.id)
eq(RT.Model().start, burrow.start, "a faction without data carries its start standing into the model")
RT.Stop()

do
    local Wn = ns.UI.Watcher
    local refreshes = 0
    local realRefresh = Wn.Refresh
    Wn.Refresh = function() refreshes = refreshes + 1; return realRefresh() end
    local itemCounts = 0
    local realCount = _G.C_Item.GetItemCount
    _G.C_Item.GetItemCount = function(...) itemCounts = itemCounts + 1; return realCount(...) end
    Fire("BAG_UPDATE_DELAYED"); Settle()
    eq(refreshes, 0, "without a session a bag update redraws nothing"); eq(itemCounts, 0, "and counts no bags")
    _G.C_Item.GetItemCount = realCount

    RT.Toggle()
    Settle()
    refreshes = 0
    ns.RepTrackerEvents.Redraw(); ns.RepTrackerEvents.Redraw(); ns.RepTrackerEvents.Redraw()
    eq(refreshes, 0, "a redraw waits for the next frame")
    Settle()
    eq(refreshes, 1, "several redraws in a frame draw once")

    local farm = ns.FarmTracker
    farm.ToggleFarming()
    local live = 0
    for _, t in ipairs(tickers) do if not t.cancelled then live = live + 1 end end
    eq(live, 1, "farm and rep share the watcher's one ticker")
    local modeRep, repTicks = RT.MODE, 0
    local repTick = modeRep.tick
    modeRep.tick = function() repTicks = repTicks + 1; return repTick() end
    refreshes = 0
    now = now + 1
    Ticker().fn()
    eq(repTicks, 1, "the rep logic ticks"); eq(refreshes, 1, "one watcher refresh per second for both modes")
    farm.Stop()
    Settle()

    RT.TogglePause()
    Settle()
    refreshes = 0
    now = now + 1
    Ticker().fn()
    eq(refreshes, 0, "a paused session's tick redraws nothing")
    modeRep.tick = function() return true end
    Ticker().fn()
    eq(refreshes, 1, "unless its tick changed something")
    modeRep.tick = repTick
    Wn.Refresh = realRefresh
    RT.Stop()
end
do
    local hub = ns.features.RepTracker.hub
    setfenv(assert(loadfile(".tools/tests/hub_contract_guard.lua")), getfenv(1))()(hub)
    local I = ns.RepTrackerItems
    factions[529] = { name = "Argent Dawn", standing = 0 }
    listed[#listed + 1] = 529
    ns.RepTrackerEvents.RebuildNames()
    local opens, refreshed = {}, 0
    ns.Hub = { Open = function(section, target) opens[#opens + 1] = { section, target }; return true end,
        Refresh = function() refreshed = refreshed + 1 end }
    ok(ns.features.RepTracker.help:find("Tracking page", 1, true), "help names the Tracking page")

    ok(RT.Current() == nil, "no session to start")
    eq(hub.today(), nil, "no today line without a session")
    eq(hub.running(), nil, "no running entry without a session")
    eq(hub.helper.state(), nil); eq(hub.helper.running(), false)

    local started = {}
    local Wn = ns.UI.Watcher
    local realStarted = Wn.Started
    Wn.Started = function(key) started[#started + 1] = key; return realStarted(key) end
    RT.Track(529)
    eq(RT.Current().faction, 529, "Track starts a session on the faction")
    ok(RT.Current().manual, "and pins it")
    eq(started[1], "rep", "and shows the rep mode")
    local text, color = hub.helper.state()
    eq(text, "Tracking"); eq(color, "green"); eq(hub.helper.running(), true)
    local entry = hub.running()
    eq(entry.text, "Argent Dawn"); eq(entry.section, "reputation"); eq(entry.target.faction, 529)
    eq(entry.icon, "hubReputation"); eq(entry.detail, ns.Reputation.Standing(ns.RepTrackerEvents.FactionData(529), nil).label, "the standing, no rate yet")
    local live = RT.Current()
    live.samples[529] = { { 3500, 10 } }
    live.seconds, live.segmentStart = 3600, nil
    local standing = ns.Reputation.Standing(ns.RepTrackerEvents.FactionData(529), nil)
    local running = hub.running()
    eq(running.value, "01:00:00"); eq(running.bar.cur, standing.cur); eq(running.bar.max, standing.max); eq(running.bar.reaction, standing.reaction)
    eq(running.pause, RT.TogglePause); eq(running.stop, RT.Stop); eq(running.paused, nil)
    eq(hub.helper.hint, "Start one on the Tracking page.")
    local realData = ns.RepTrackerEvents.FactionData
    ns.RepTrackerEvents.FactionData = function(id)
        local data = realData(id)
        if data then data.nextReactionThreshold = data.currentReactionThreshold end
        return data
    end
    eq(hub.running().bar, nil, "a capped standing has no bar")
    ns.RepTrackerEvents.FactionData = function() end
    eq(hub.running().bar, nil, "no faction data, no bar")
    ns.RepTrackerEvents.FactionData = realData
    eq(hub.running().detail, entry.detail .. ns.UI.Style.SEP .. "60/h", "the standing and the recent rate")
    live.samples[529] = {}
    hub.helper.open()
    eq(opens[#opens][1], "reputation"); eq(opens[#opens][2].faction, 529, "Open goes to the session faction")

    local realTurnIns, realModel, realPlanner = I.TurnIns, RT.Model, ns.RoutePlanner
    eq(hub.today(), nil, "no today line while the turn-ins are unknown")
    I.TurnIns = function(id) if id == 529 then return nil end end
    eq(hub.today(), nil, "nil without turn-ins")
    I.TurnIns = function(id) if id == 529 then return {} end end
    local model = { name = "Argent Dawn", hasTurnIns = true, value = 1250, turnIns = { { items = { { 21377, 5 } }, quests = { 8466 }, rep = 50 } }, sAfter = 0, observed = {},
        held = { [21377] = 14 }, looted = {}, itemNames = { [21377] = { name = "Deadwood Headdress Feather" } } }
    RT.Model = function() return model end
    RT.MODE.view()
    local icon
    for _, f in ipairs(ns.Data.RepFactions) do if f.id == 529 then icon = f.icon end end
    ok(icon ~= nil, "Argent Dawn has an icon")
    local line = hub.today()[1]
    eq(line.text, "Rep hand-ins"); eq(line.detail, "14 Deadwood Headdress Feather held (Argent Dawn)")
    eq(line.value, "+1,250"); eq(line.valueColor, "green"); eq(line.color, nil); eq(line.iconFile, icon, "no item icon cached: the faction icon")
    model.itemNames[21377].icon = 133940
    eq(hub.today()[1].iconFile, 133940, "the held item's icon leads the line")
    model.itemNames[21377].icon = nil
    local named = model.itemNames[21377]
    model.itemNames[21377] = nil
    eq(hub.today()[1].detail, "14 held (Argent Dawn)", "an uncached item name is left out, never an item id")
    model.itemNames[21377] = named
    eq(line.section, "reputation"); eq(line.target.faction, 529); eq(line.action, nil, "no planner, no action")
    local added
    ns.RoutePlanner = { Ready = function() return true end, AddSources = function(keys) added = keys end }
    line = hub.today()[1]
    eq(line.action.icon, "add"); eq(line.action.verb, "Add to the route"); eq(line.action.detail, "Routes the hand-in NPCs.")
    line.action.run(); eq(added[1], "repitems")
    ns.RoutePlanner.Ready = function() return false end
    eq(hub.today()[1].action, nil, "a planner that is not ready, no action")
    local blocked = { items = { { 21377, 5 } }, quests = { 8467 }, rep = 50, maxRep = 0 }
    local open = { items = { { 21378, 5 } }, quests = { 8468 }, rep = 50 }
    model.turnIns, model.sAfter, model.observed = { blocked }, 0, {}
    eq(hub.today()[1].detail, "Argent Dawn", "a turn-in that can no longer be handed in is not the main item")
    model.turnIns, model.held[21378], model.itemNames[21378] = { blocked, open }, 7, { name = "Other Item" }
    eq(hub.today()[1].detail, "7 Other Item held (Argent Dawn)", "the first allowed turn-in's item")
    ns.RoutePlanner = { Ready = function() return true end, AddSources = function(keys) added = keys end }
    local run = hub.today()[1].action.run
    added = nil
    ns.RoutePlanner.Ready = function() return false end
    run(); eq(added, nil, "the action checks the planner again when it runs")
    ns.RoutePlanner = nil
    model.turnIns = {}
    model.value = 0
    eq(hub.today(), nil, "nil at 0")
    model.value = 1250
    ok(hub.today() ~= nil)
    I.TurnIns = function() return {} end
    live.faction = 576
    eq(hub.today(), nil, "a model drawn for another faction is not shown")
    live.faction = 529
    ok(hub.today() ~= nil)
    RT.SetFaction(576)
    eq(RT.lastFaction == 529 and RT.lastModel ~= nil, false, "a faction switch forgets the drawn model")
    RT.SetFaction(529)
    RT.Model, I.TurnIns, ns.RoutePlanner, RT.lastModel = realModel, realTurnIns, realPlanner, nil

    refreshed = 0
    RT.TogglePause()
    text, color = hub.helper.state()
    eq(text, "Paused"); eq(color, "grey")
    entry = hub.running()
    eq(entry.text, "Argent Dawn"); eq(entry.detail, "Paused"); eq(entry.icon, "hubReputation"); eq(entry.paused, true)
    ok(refreshed >= 1, "pausing refreshes the hub")
    RT.TogglePause()

    started = {}
    RT.Track(576)
    eq(RT.Current().faction, 576, "Track on a running session sets the faction")
    ok(RT.Current().manual, "manual")
    eq(started[1], "rep", "and shows the rep mode")
    Wn.Started = realStarted
    RT.Stop()
    ok(RT.Current() == nil)
    hub.helper.toggle()
    ok(RT.Current() ~= nil, "toggle starts a session")
    hub.helper.toggle()
    ok(RT.Current() == nil, "toggle stops it")
    RT.Start()
    RT.Current().faction = nil
    entry = hub.running()
    eq(entry.text, "Rep tracking"); eq(entry.section, "today"); eq(entry.target, nil, "no faction yet"); eq(entry.bar, nil)
    eq(entry.detail, "Waiting for a kill"); eq(entry.icon, "hubReputation")
    RT.Stop()
    refreshed = 0
    RT.Start(529)
    ok(refreshed >= 1, "Start refreshes the hub")
    refreshed = 0
    RT.SetFaction(576)
    ok(refreshed >= 1, "SetFaction refreshes the hub")
    refreshed = 0
    RT.MODE.stop()
    ok(refreshed >= 1, "the rep mode's stop refreshes the hub")
    ok(RT.Current() == nil)

    local Ev = ns.RepTrackerEvents
    local realTick, hubCalls = Ev.Tick, 0
    ns.Hub.Refresh = function() hubCalls = hubCalls + 1 end
    Ev.Tick = function() return true end
    eq(RT.MODE.tick(), true); eq(hubCalls, 1, "a tick that changed something refreshes the hub")
    Ev.Tick = function() return false end
    eq(RT.MODE.tick(), false); eq(hubCalls, 1, "a quiet tick does not")
    Ev.Tick = realTick

    hubCalls = 0
    Ev.Redraw()
    Settle()
    eq(hubCalls, 0, "a coalesced redraw without a session does not refresh the hub")
    RT.Start(529)
    hubCalls = 0
    Ev.Redraw(); Ev.Redraw()
    Settle()
    eq(hubCalls, 1, "a coalesced redraw with a session refreshes the hub once")
    RT.Stop()
    ns.Hub = nil
end
do
    local counts, reports, realPrint = ns.Data.RepTurnInCounts, {}, ns.Print
    counts[999001] = { [111] = 2, extra = { [222] = 3 } }
    ns.Print = function(msg) reports[#reports + 1] = msg end
    ns.RepTrackerItems.OnProgress(999001, { { 111, 5 }, { 222, 3 } }, false)
    eq(#reports, 1, "a count unlike the table is reported, a matching extra count is not")
    ok(reports[1]:find("item 111;", 1, true), "the report names the item")
    ns.RepTrackerItems.OnProgress(999001, { { 222, 4 } }, false)
    eq(#reports, 2, "an extra count unlike the table is reported too")
    ok(reports[2]:find("says 3.", 1, true), "with the declared extra count")
    counts[999001], ns.Print = nil, realPrint
end
do
    if RT.Current() then RT.Stop() end
    local reads, realData = 0, C_Reputation.GetFactionDataByID
    _G.C_Reputation.GetFactionDataByID = function(id) reads = reads + 1; return realData(id) end
    Fire("UPDATE_FACTION"); Settle()
    Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Timbermaw Hold increased by 5.")
    Fire("FACTION_STANDING_CHANGED", 576)
    eq(reads, 0, "without a session a rep event reads no faction")
    _G.C_Reputation.GetFactionDataByID = realData
end
do
    questieReady, emptyIndex = true, false
    Boot()
    local clock, savedClock, every = 0, _G.debugprofilestop, ns.Async.CHECK_EVERY
    _G.debugprofilestop = function() return clock end
    ns.Async.CHECK_EVERY = 1
    local repeatables = ns.RepQuests.Repeatables
    ns.RepQuests.Repeatables = function(id) clock = clock + 3; return repeatables(id) end
    buildCalls = 0
    local frames, after = 0, C_Timer.After
    _G.C_Timer.After = function(d, fn) frames = frames + 1; return after(d, fn) end
    ok(not ns.RepTrackerItems.BuildNow(), "the turn-in build does not finish in one frame")
    ok(buildCalls > 0 and buildCalls < 5, "it stops when the frame's budget is spent: " .. buildCalls)
    Settle()
    _G.C_Timer.After = after
    ok(frames > 2, "and continues over later frames")
    ok(ns.RepTrackerItems.Built(), "until every faction of the player's side is built")
    _G.debugprofilestop, ns.Async.CHECK_EVERY, ns.RepQuests.Repeatables = savedClock, every, repeatables
end
do
    questieReady, emptyIndex = true, false
    Boot()
    local I = ns.RepTrackerItems
    local clock, savedClock, every = 0, _G.debugprofilestop, ns.Async.CHECK_EVERY
    _G.debugprofilestop = function() return clock end
    ns.Async.CHECK_EVERY = 1
    local repeatables, refreshBags, savedHub = ns.RepQuests.Repeatables, I.RefreshBags, ns.Hub
    ns.RepQuests.Repeatables = function(id) clock = clock + 3; return repeatables(id) end
    local bagSweeps, hubRefreshes = 0, 0
    I.RefreshBags = function(...) bagSweeps = bagSweeps + 1; return refreshBags(...) end
    ns.Hub = { Refresh = function() hubRefreshes = hubRefreshes + 1 end }
    I.BuildNow(); I.BuildNow(); I.BuildNow()
    Settle()
    ok(I.Built(), "the turn-ins are built")
    eq(bagSweeps, 1, "requests queued while the build runs finish once")
    eq(hubRefreshes, 1, "the hub is refreshed when the build ends")

    Boot()
    I = ns.RepTrackerItems
    local errors, handler = 0, _G.geterrorhandler
    _G.geterrorhandler = function() return function() errors = errors + 1 end end
    ns.RepQuests.Repeatables = function() error("broken index") end
    I.BuildNow(); Settle()
    eq(errors, 1, "a failing turn-in build is reported")
    ok(I.Failed(), "and remembered")
    ok(not I.BuildNow(), "a later click does not rebuild"); I.EnsureTurnIns(576); I.Poll(1e6); Settle()
    eq(errors, 1, "nor do polls and events while the index is the same")
    I.SessionStarted(); I.BuildNow(); Settle()
    eq(errors, 2, "a new session tries again")
    _G.geterrorhandler, ns.Hub = handler, savedHub
    _G.debugprofilestop, ns.Async.CHECK_EVERY, ns.RepQuests.Repeatables = savedClock, every, repeatables
end
env.Restore()
