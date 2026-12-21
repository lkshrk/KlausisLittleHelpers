local changed, eventFrame, timers, renders, redraws, rewardDraws = nil, nil, {}, 0, 0, 0
_G.CreateFrame = function()
    eventFrame = {}
    eventFrame.registered = {}
    function eventFrame:RegisterEvent(event) self.registered[event] = true end
    function eventFrame:SetScript(_, fn) self.onEvent = fn end
    return eventFrame
end
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local counts, standings, currencies = {}, {}, {}
_G.C_Item = { GetItemCount = function(id) return counts[id] or 0 end }
_G.C_Reputation = { GetFactionDataByID = function(id) return standings[id] end }
_G.C_CurrencyInfo = { GetCurrencyInfo = function(id) return currencies[id] end }
ns.UI = { Defer = function(_, fn) fn() end }
addon("Core/Reputation.lua"); addon("Features/RepFinder/Logic/Standing.lua"); addon("Features/RepFinder/Logic/Grouping.lua")
addon("Features/RepFinder/Logic/Requirements.lua")
ns.RepFinder = { RewardItems = { SetChanged = function(fn) changed = fn end }, view = {} }
local R = ns.RepFinder
R.Render = function() renders = renders + 1 end
R.Redraw = function() redraws = redraws + 1 end
addon("Core/QuestItemCounts.lua"); addon("Features/RepFinder/Givers.lua"); addon("Features/RepFinder/State.lua")
addon("Features/RepFinder/IndexCache.lua"); addon("Features/RepFinder/Questie.lua"); addon("Features/RepFinder/Currencies.lua"); addon("Features/RepFinder/Model.lua"); addon("Features/RepFinder/Events.lua")
R.WatchEvents()
local function Fire(event, ...) eventFrame.onEvent(nil, event, ...) end
local function RunAll()
    while timers[1] do table.remove(timers, 1)() end
end
ok(eventFrame.registered.BAG_UPDATE_DELAYED, "bag changes refresh costs")
ok(eventFrame.registered.CURRENCY_DISPLAY_UPDATE, "currency changes refresh costs")
ok(eventFrame.registered.PLAYER_MONEY, "money changes refresh costs")
ok(eventFrame.registered.UNIT_QUEST_LOG_CHANGED, "objective progress refreshes the turn-in icons")

local rewardsShown = true
local a = { faction = { id = 1 }, rewards = { [5] = { 10 }, [8] = { 11 } }, recs = {} }
local b = { faction = { id = 2 }, rewards = { [6] = { 20 } }, recs = {} }
local function Rebuild() R.window.model = { loading = false, factions = { a, b }, byId = { [1] = a, [2] = b } } end
R.window = { IsShown = function() return true end,
    page = { fm = b, IsShown = function() return true end,
        rewards = { IsShown = function() return rewardsShown end, Update = function() rewardDraws = rewardDraws + 1 end } } }
Rebuild()

changed(10)
eq(#timers, 1, "a reward name of any faction redraws the shown rewards")
changed(20)
eq(#timers, 1, "reward completions coalesce")
RunAll(); eq(rewardDraws, 1, "the rewards pane redraws"); eq(renders, 0, "a reward name never rebuilds the model")
changed(99); eq(#timers, 0, "irrelevant item ignored")
rewardsShown = false
changed(10); eq(#timers, 0, "with the rewards hidden nothing redraws")
rewardsShown = true
ns.Data = { RepRewardCosts = { [1] = { [10] = { { kind = "item", id = 263439, amount = 15 } } } },
    RepCurrencies = { { id = -3469, currency = 3469, rewards = {} } }, RepFactions = { { id = 1, name = "A" }, { id = 2, name = "B" } } }
changed(263439); eq(#timers, 0, "the item set is kept until the model is rebuilt")
Rebuild()
changed(263439); eq(#timers, 1, "cost item completion redraws"); RunAll()

rewardDraws = 0
Fire("PLAYER_MONEY"); Fire("PLAYER_MONEY")
eq(#timers, 1, "money redraws the shown rewards once"); RunAll()
eq(rewardDraws, 1); eq(renders, 0, "money never rebuilds the model")
rewardsShown = false
Fire("PLAYER_MONEY"); eq(#timers, 0, "money with the quest list shown does nothing")
rewardsShown = true

a.recs = { [1] = { startItem = { id = 42, have = 0 }, items = { { id = 43, have = 2 } } } }
counts[43] = 2
Rebuild()
Fire("GET_ITEM_INFO_RECEIVED", 43, false); eq(#timers, 0, "failed objective item load ignored")
Fire("GET_ITEM_INFO_RECEIVED", 99, true); eq(#timers, 0, "unrelated item load ignored")
Fire("GET_ITEM_INFO_RECEIVED", 43, true); eq(#timers, 1, "objective item load refreshes")
Fire("GET_ITEM_INFO_RECEIVED", 42, true); eq(#timers, 1, "start item load coalesces")
RunAll(); eq(renders, 1, "item refresh runs")

renders, rewardDraws = 0, 0
counts[777] = 5
Fire("BAG_UPDATE_DELAYED"); eq(#timers, 1, "a bag change redraws the shown rewards for item costs")
RunAll(); eq(rewardDraws, 1); eq(renders, 0, "looting an item the model does not use starts no build")
rewardsShown = false
Fire("BAG_UPDATE_DELAYED"); eq(#timers, 0, "with the rewards hidden a bag change does nothing")
rewardsShown = true
counts[43] = 3
Fire("BAG_UPDATE_DELAYED"); eq(#timers, 1, "a changed count of a quest item rebuilds")
RunAll(); eq(renders, 1)
counts[43] = 2

local real = { faction = { id = -3469 }, recs = {}, currency = { held = 1, groups = { { reaction = 1, standing = "Trinkets", items = { 272437 } } }, costs = {} } }
R.window.model.factions[#R.window.model.factions + 1] = real
R.window.model.byId[-3469] = real
rewardDraws = 0
changed(272437); eq(#timers, 1, "a currency reward's item load redraws"); RunAll(); eq(rewardDraws, 1)

renders, redraws = 0, 0
currencies[3469] = { quantity = 40, discovered = true }
Fire("CURRENCY_DISPLAY_UPDATE", 1792); eq(#timers, 0, "another currency changes nothing")
Fire("CURRENCY_DISPLAY_UPDATE", 3469)
eq(real.currency.held, 40, "a tracked currency updates the model in place")
eq(#timers, 1, "and redraws"); RunAll(); eq(redraws, 1); eq(renders, 0, "without a rebuild")
currencies[3469] = { quantity = 41, discovered = true }
Fire("CURRENCY_DISPLAY_UPDATE"); eq(real.currency.held, 41, "an event without an id also updates it")
RunAll()

renders, redraws = 0, 0
standings[1] = { currentStanding = 2500, reaction = 4, currentReactionThreshold = 0, nextReactionThreshold = 3000, name = "A" }
a.standing = ns.Reputation.Standing(standings[1], 0)
R.window.model.gates = { [1] = { value = 2500, at = { [3000] = true } } }
standings[1] = { currentStanding = 2600, reaction = 4, currentReactionThreshold = 0, nextReactionThreshold = 3000, name = "A" }
Fire("UPDATE_FACTION")
eq(a.standing.value, 2600, "a rep gain below every gate updates the standing in place")
eq(a.discovered, true)
eq(#timers, 1); RunAll(); eq(redraws, 1, "and redraws"); eq(renders, 0, "without a rebuild")
standings[1] = { currentStanding = 3100, reaction = 4, currentReactionThreshold = 0, nextReactionThreshold = 3000, name = "A" }
Fire("UPDATE_FACTION"); RunAll()
eq(renders, 1, "crossing a quest's reputation gate rebuilds")
renders = 0
R.window.model.gates = {}
standings[1] = { currentStanding = 3100, reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, name = "A" }
Fire("UPDATE_FACTION"); RunAll()
eq(renders, 1, "a new standing tier rebuilds")
renders = 0
R.outdated = true
Fire("UPDATE_FACTION"); RunAll()
eq(renders, 1, "an outdated model rebuilds")
R.outdated = nil
