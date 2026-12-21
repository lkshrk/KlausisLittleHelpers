local fx = assert(loadfile(".tools/tests/fixtures/repfinder_questie.lua"))()
local SW, IF = 9103, 9104
local db = {
    [400] = { name = "Zone lead-in", nextQuestInChain = 401 },
    [401] = { name = "City job", reputationReward = { { SW, 250 }, { IF, 62 } }, preQuestSingle = { 400 } },
    [410] = { name = "Own lead-in", nextQuestInChain = 411 },
    [411] = { name = "Own job", reputationReward = { { IF, 100 } }, preQuestSingle = { 410 } },
}
local h = fx.Install(db, {})
addon("Core/Reputation.lua"); addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Core/Waypoints.lua"); addon("Features/RepFinder/Data/Factions.lua"); addon("Features/RepFinder/Data/QuestFixes.lua")
addon("Features/RepFinder/Data/Hints.lua")
for _, f in ipairs({ "Standing", "Requirements", "Chains", "Grouping", "PostRace" }) do addon("Features/RepFinder/Logic/" .. f .. ".lua") end
for _, f in ipairs({ "Givers", "IndexCache", "Questie", "Professions", "ChainNames", "Currencies", "Model", "RepQuests", "MapMarks" }) do addon("Features/RepFinder/" .. f .. ".lua") end
local R = ns.RepFinder
local list = ns.Data.RepFactions
list[#list + 1] = { id = SW, name = "Stormwind", group = "cities", start = 3000, kin = "alliance-cities" }
list[#list + 1] = { id = IF, name = "Ironforge", group = "cities", start = 3000, kin = "alliance-cities" }
ns.RoutePlanner = { TravelTimes = function(points) local t = {}; for i in ipairs(points) do t[i] = 60 end; return t end }
ns.GetSettings = function() return {} end
R.RewardItems = { Prefetch = function() end, Get = function() return "Reward" end }
R.Connect(_G.QuestieLoader)
R.StartIndex(function() end); h.Flush()
R.index = { [SW] = { 401 }, [IF] = { 401, 411 } }
local model = R.BuildModel()
local ifm = model.byId[IF]
eq(ifm.recs[401].sharedFrom, SW)
local function Ids(quests) local t = {}; for _, q in ipairs(quests) do t[#t + 1] = q.id end; table.sort(t); return table.concat(t, ",") end
local zoned = {}
for _, z in ipairs(ifm.groups.zones) do for _, q in ipairs(z.quests) do zoned[#zoned + 1] = q end end
eq(Ids(zoned), "410", "a chain led in from outside whose steps are all shared is not one to pick up")
eq(#ifm.groups.shared, 1, "it goes to the shared group"); eq(ifm.groups.shared[1].id, 400)
eq(ifm.available, 1, "only the own chain is available")
local spot = 0
R.MapPoint = function() spot = spot + 1; return { mapID = 1, x = spot / 10, y = 0.5 }, "Giver" end
local marked = {}
for _, stop in ipairs((R.GiverStops(ifm))) do
    for _, id in ipairs(stop.questIds) do marked[#marked + 1] = { id = id } end
end
eq(Ids(marked), "410", "a shared chain is not marked or routed")
local sw = model.byId[SW]
eq(#sw.groups.shared, 0, "the faction that gets most keeps the chain")
h.Restore()
