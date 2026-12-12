addon("Data/Writs.lua"); addon("Data/WaylaidCrates.lua"); addon("Features/WritCrate/WritCrateSearch.lua"); addon("Features/WritCrate/WritCrateState.lua")
local W = ns.WritState

local char = {}
ns.CharData = function() return char end

local A, B = ns.Data.Writs[1], ns.Data.Writs[2]
local prices = { [A.writID] = 100, [A.itemID] = 200, [B.writID] = 300 }
local ages = { [A.writID] = 0, [A.itemID] = 0, [B.writID] = 3 }
local saved = { Auctionator = _G.Auctionator, UnitFactionGroup = _G.UnitFactionGroup, UnitLevel = _G.UnitLevel, C_QuestLog = _G.C_QuestLog }
_G.Auctionator = { API = { v1 = {
    GetAuctionPriceByItemID = function(_, id) return prices[id] end,
    GetAuctionAgeByItemID = function(_, id) return ages[id] end,
} } }
_G.UnitFactionGroup = function() return "Alliance" end
_G.UnitLevel = function() return 60 end
_G.C_QuestLog = nil

local input = W.Snapshot({})
eq(input.prices[A.writID], 100, "price from the newest scan kept")
eq(input.prices[A.itemID], 200, "second item of the newest scan kept")
eq(input.prices[B.writID], nil, "price older than the newest scan dropped")
eq(input.scanAge, nil, "no scan age in the snapshot")
eq(input.notInScan, nil, "no not-in-scan list in the snapshot")
eq(input.faction, "A")

ages = {}
input = W.Snapshot({})
eq(input.prices[B.writID], 300, "prices without an age are kept")
eq(input.level, 60); eq(next(input.done), nil, "no quest log: nothing is done")

_G.C_QuestLog = { IsQuestFlaggedCompleted = function(id) return id == A.questID end }
_G.UnitLevel = function() return "60" end
input = W.Snapshot({})
eq(input.done[A.questID], true, "a completed writ quest is done"); eq(input.done[B.questID], nil)
eq(input.level, nil, "a level that is no plain number is left out")

for k, v in pairs(saved) do _G[k] = v end
