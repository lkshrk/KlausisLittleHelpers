local changed, eventFrame, timers, renders = nil, nil, {}, 0
local oldFrame, oldTimer = _G.CreateFrame, _G.C_Timer
_G.CreateFrame = function()
    eventFrame = {}
    eventFrame.registered = {}
    function eventFrame:RegisterEvent(event) self.registered[event] = true end
    function eventFrame:SetScript(_, fn) self.onEvent = fn end
    return eventFrame
end
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
ns.UI = { Defer = function(_, fn) fn() end }
addon("Core/Reputation.lua"); addon("Features/RepFinder/Logic/Standing.lua")
ns.RepFinder = { RewardItems = { SetChanged = function(fn) changed = fn end }, view = {} }
local R = ns.RepFinder
R.Render = function() renders = renders + 1 end
addon("Core/QuestItemCounts.lua"); addon("Features/RepFinder/Events.lua")
R.WatchEvents()
ok(eventFrame.registered.BAG_UPDATE_DELAYED, "bag changes refresh costs")
ok(eventFrame.registered.CURRENCY_DISPLAY_UPDATE, "currency changes refresh costs")
ok(eventFrame.registered.PLAYER_MONEY, "money changes refresh costs")
ok(eventFrame.registered.UNIT_QUEST_LOG_CHANGED, "objective progress refreshes the turn-in icons")
local a = { faction = { id = 1 }, rewards = { [5] = { 10 }, [8] = { 11 } }, recs = {} }
local b = { faction = { id = 2 }, rewards = { [6] = { 20 } }, recs = {} }
R.window = { model = { factions = { a, b }, byId = { [1] = a, [2] = b } }, page = { fm = b }, IsShown = function() return true end }
changed(10)
eq(#timers, 1, "overview uses active model rather than stale page")
changed(20)
eq(#timers, 1, "overview relevant completions coalesce")
timers[1](); eq(renders, 1, "overview reward completion refreshes")
changed(99); eq(#timers, 1, "irrelevant overview item ignored")
ns.Data = { RepRewardCosts = { [1] = { [10] = { { kind = "item", id = 263439, amount = 15 } } } } }
changed(263439); eq(#timers, 2, "cost item completion refreshes")
timers[2]()
R.view.faction = 1
changed(20); eq(#timers, 3, "other faction completion refreshes cached overview")
changed(11); eq(#timers, 3, "faction completions coalesce")
timers[3](); eq(renders, 3, "faction refresh runs")
a.recs = { [1] = { startItem = { id = 42 }, items = { { id = 43 } } } }
eventFrame.onEvent(nil, "GET_ITEM_INFO_RECEIVED", 43, false)
eq(#timers, 3, "failed objective item load ignored")
eventFrame.onEvent(nil, "GET_ITEM_INFO_RECEIVED", 99, true)
eq(#timers, 3, "unrelated item load ignored")
eventFrame.onEvent(nil, "GET_ITEM_INFO_RECEIVED", 43, true)
eq(#timers, 4, "objective item load refreshes")
eventFrame.onEvent(nil, "GET_ITEM_INFO_RECEIVED", 42, true)
eq(#timers, 4, "start item load coalesces")
timers[4](); eq(renders, 4, "item refresh runs")
local real = { faction = { id = -3469 }, recs = {}, currency = { groups = { { reaction = 1, standing = "Trinkets", items = { 272437 } } }, costs = {} } }
R.window.model.factions[#R.window.model.factions + 1] = real
changed(272437); eq(#timers, 5, "a currency reward's item load refreshes")
_G.CreateFrame, _G.C_Timer = oldFrame, oldTimer
