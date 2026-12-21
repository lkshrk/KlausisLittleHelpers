local fx = assert(loadfile(".tools/tests/fixtures/repfinder_questie.lua"))()
local db = { [100] = { name = "Pouches", reputationReward = { { 576, 150 } } } }
local h = fx.Install(db, {})
local savedHandler, savedCurrency, savedSecret = rawget(_G, "geterrorhandler"), rawget(_G, "C_CurrencyInfo"), rawget(_G, "issecretvalue")
addon("Core/Reputation.lua"); addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Core/Waypoints.lua")
for _, f in ipairs({ "Factions", "Currencies", "QuestFixes", "Hints" }) do addon("Features/RepFinder/Data/" .. f .. ".lua") end
for _, f in ipairs({ "Standing", "Requirements", "Chains", "Grouping", "PostRace" }) do addon("Features/RepFinder/Logic/" .. f .. ".lua") end
for _, f in ipairs({ "Givers", "IndexCache", "Questie", "Professions", "ChainNames", "Currencies", "Model", "Map", "Vendors" }) do addon("Features/RepFinder/" .. f .. ".lua") end
local R, L = ns.RepFinder, ns.RepFinderLogic
R.RewardItems = { Prefetch = function() end, Get = function() return "Reward" end }

local reputationIds = {}
local realRep = _G.C_Reputation.GetFactionDataByID
_G.C_Reputation.GetFactionDataByID = function(id)
    reputationIds[#reputationIds + 1] = id
    return realRep(id)
end
local info = { quantity = 42, maxQuantity = 0, discovered = true, name = "Tarnished Undermine Real", iconFileID = 1 }
local asked = {}
_G.C_CurrencyInfo = { GetCurrencyInfo = function(id) asked[#asked + 1] = id; return info end }

local function NoNegativeReputation(where)
    for _, id in ipairs(reputationIds) do ok(id > 0, where .. ": no C_Reputation call with a negative id (" .. tostring(id) .. ")") end
end

R.notice = "Questie unavailable"
local fallback = R.BuildModel()
local real = fallback.byId[-3469]
ok(real ~= nil, "the currency entry is in the model without Questie")
ok(real and real.currency ~= nil, "fm.currency flags it")
eq(real and real.currency.held, 42); eq(real and real.currency.max, nil, "a zero max is no cap")
eq(real and real.discovered, true)
eq(asked[1], 3469, "the currency id is asked, not the entry id")
NoNegativeReputation("fallback")
R.notice = nil

local questieIds = {}
local questieDB = _G.QuestieLoader:ImportModule("QuestieDB")
for _, name in ipairs({ "QueryQuest", "GetQuest", "IsDoableVerbose" }) do
    local original = questieDB[name]
    questieDB[name] = function(id, ...)
        questieIds[#questieIds + 1] = id
        return original(id, ...)
    end
end
local function NegativeQuestie(ids)
    local bad = {}
    for _, id in ipairs(ids) do if type(id) ~= "number" or id <= 0 then bad[#bad + 1] = tostring(id) end end
    return bad
end
R.Connect(_G.QuestieLoader)
ns.Data.RepQuestFixes = {}
R.StartIndex(function() end)
h.Flush()
ns.RoutePlanner = { TravelTimes = function(points) local t = {} for i in ipairs(points) do t[i] = 60 end return t end }
ns.GetSettings = function() return {} end
info.maxQuantity = 250
R.Retime(); local m = R.BuildModel()
local fm = m.byId[-3469]
ok(fm ~= nil, "the currency entry is in the full model")
eq(fm.currency.held, 42); eq(fm.currency.max, 250, "max from the client")
eq(fm.available, 0); eq(fm.repeatableNow, 0); eq(fm.open, 0); eq(fm.allDone, false); eq(fm.exalted, false)
eq(m.available, m.byId[576].available, "the currency adds nothing to the quest totals")
NoNegativeReputation("full model")
ok(#questieIds > 0, "the spy sees the Questie lookups of the index and the model")
eq(table.concat(NegativeQuestie(questieIds), ", "), "", "no Questie lookup with a negative id")
local seeded = {}
for i, id in ipairs(questieIds) do seeded[i] = id end
local before = #questieIds
questieDB.QueryQuest(-3469, {})
for i = before + 1, #questieIds do seeded[#seeded + 1] = questieIds[i] end
eq(table.concat(NegativeQuestie(seeded), ", "), "-3469", "seeded: a lookup with the entry id is caught")

eq(#fm.currency.groups, 5, "five reward groups")
eq(fm.currency.groups[1].standing, "Trinkets"); eq(fm.currency.groups[5].standing, "Other")
local items = 0
for _, g in ipairs(L.RewardGroupsOf(fm)) do items = items + #g.items end
eq(items, 36, "every item is a reward row")
local cost = fm.currency.costs[272437][1]
eq(cost.kind, "currency"); eq(cost.id, 3469); eq(cost.amount, 125)
eq(L.RewardCostsOf(fm)[272151][1].amount, 5)
do
    local ids = L.RewardItemIds({ currency = { groups = { { items = { 1, 2 } } },
        costs = { [2] = { { kind = "item", id = 3 }, { kind = "money", amount = 5 }, { kind = "currency", id = 4 } } } } })
    ok(ids[1] and ids[2] and ids[3], "reward items and item costs are listed")
    ok(not ids[4] and not ids[5], "money and currency costs are not items")
    local into = { [9] = true }
    eq(L.RewardItemIds({ currency = { groups = {}, costs = {} } }, into), into, "ids add into a given set")
end
eq(#L.RewardGroupsOf(m.byId[576]), #L.RewardGroups(m.byId[576].rewards), "a faction keeps its standing groups")

local kinds = L.OVERVIEW_KINDS
eq(kinds[#kinds].key, "currencies", "Currencies is the last overview group"); eq(kinds[#kinds].name, "Currencies")
local function Group(layout, key)
    for _, g in ipairs(layout.groups) do if g.key == key then return g end end
end
local function Has(layout, id)
    local g = Group(layout, "currencies")
    for _, f in ipairs(g and g.factions or {}) do if f.faction.id == id then return true end end
    return false
end
eq(Has(L.OverviewLayout(m.factions, { filter = "all" }), -3469), true, "All shows it in Currencies")
eq(Has(L.OverviewLayout(m.factions, { filter = "discovered" }), -3469), true, "Discovered shows a discovered currency")
eq(Has(L.OverviewLayout(m.factions, { filter = "quests" }), -3469), false, "To pick up now never shows it")
eq(Has(L.OverviewLayout(m.factions, { filter = "all", hideCompleted = true }), -3469), true, "Hide completed never hides it")
eq(Has(L.OverviewLayout(m.factions, { search = "undermine" }), -3469), true, "search matches its name")

info.discovered = false
m = R.BuildModel()
eq(m.byId[-3469].discovered, true, "held Reals count as discovered")
info.quantity = 0
m = R.BuildModel()
eq(m.byId[-3469].discovered, false)
eq(Has(L.OverviewLayout(m.factions, { filter = "discovered" }), -3469), false, "Discovered hides an undiscovered, empty currency")

local secret = {}
_G.issecretvalue = function(v) return v == secret end
info.quantity, info.maxQuantity, info.discovered = secret, secret, secret
m = R.BuildModel()
eq(m.byId[-3469].currency.held, nil, "a secret amount shows nothing"); eq(m.byId[-3469].currency.max, nil)
eq(m.byId[-3469].discovered, false)
_G.C_CurrencyInfo.GetCurrencyInfo = function() return secret end
m = R.BuildModel()
eq(m.byId[-3469].currency.held, nil, "a secret info table shows nothing")
_G.C_CurrencyInfo = nil
m = R.BuildModel()
eq(m.byId[-3469].currency.held, nil, "no currency API shows nothing")

ns.QuestieReady = function() return false end
local vendors = R.RewardVendors(fm.faction.id, fm.faction.vendors)
eq(#vendors, 1); eq(vendors[1].name, "Pix Xizzix"); eq(vendors[1].npcId, 227853)
eq(vendors[1].npc.mapID, 1434, "the data point stands in while QuestieDB has none"); eq(vendors[1].npc.x, 0.285); eq(vendors[1].npc.zone, "Stranglethorn Vale")
eq(vendors[1].npc.name, "Pix Xizzix")
R.LocateNpc = function(id, name) return { name = name, npcId = id, mapID = 1434, x = 0.27, y = 0.77, zone = "Stranglethorn Vale" } end
R.ForgetVendorLocations()
eq(R.RewardVendors(fm.faction.id, fm.faction.vendors)[1].npc.x, 0.27, "a QuestieDB spawn wins")
R.LocateNpc = function(id, name) return { name = name, npcId = id } end
R.ForgetVendorLocations()
eq(R.RewardVendors(fm.faction.id, fm.faction.vendors)[1].npc.x, 0.285, "a spawn without a map point falls back to the data point")
eq(#R.RewardVendors(-3469), 0, "no generated vendor list for the entry id")

_G.geterrorhandler, _G.C_CurrencyInfo, _G.issecretvalue = savedHandler, savedCurrency, savedSecret
_G.C_Reputation.GetFactionDataByID = realRep
