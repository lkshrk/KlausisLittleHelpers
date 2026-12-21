local fx = assert(loadfile(".tools/tests/fixtures/repfinder_questie.lua"))()
local GZ, BB, SW, IF = 9101, 9102, 9103, 9104
local db = {
    [300] = { name = "Gadget run", reputationReward = { { GZ, 250 }, { BB, 62 } } },
    [301] = { name = "Even split", reputationReward = { { GZ, 100 }, { BB, 100 } } },
    [302] = { name = "Bay errand", reputationReward = { { BB, 75 } } },
    [303] = { name = "Old gadget run", reputationReward = { { GZ, 250 }, { BB, 62 } } },
    [305] = { name = "Timber and bay", reputationReward = { { BB, 50 }, { 576, 500 } } },
    [306] = { name = "Stormwind job", reputationReward = { { SW, 250 }, { IF, 62 } } },
    [307] = { name = "Gadget daily", reputationReward = { { GZ, 250 }, { BB, 62 } }, specialFlags = 1 },
}
local states = {}
local h = fx.Install(db, states); h.done[303] = true
addon("Core/Reputation.lua"); addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Features/RepFinder/Data/Factions.lua"); addon("Features/RepFinder/Data/QuestFixes.lua")
addon("Features/RepFinder/Data/Hints.lua")
for _, f in ipairs({ "Standing", "Requirements", "Chains", "Grouping", "PostRace" }) do addon("Features/RepFinder/Logic/" .. f .. ".lua") end
for _, f in ipairs({ "Givers", "IndexCache", "Questie", "Professions", "ChainNames", "Currencies", "Model", "RepQuests" }) do addon("Features/RepFinder/" .. f .. ".lua") end
local R, L = ns.RepFinder, ns.RepFinderLogic
local list = ns.Data.RepFactions
list[#list + 1] = { id = GZ, name = "Gadgetzan", group = "classic", start = 3000, kin = "steamwheedle" }
list[#list + 1] = { id = BB, name = "Booty Bay", group = "classic", start = 3000, kin = "steamwheedle" }
list[#list + 1] = { id = SW, name = "Stormwind", group = "cities", start = 3000, kin = "alliance-cities" }
list[#list + 1] = { id = IF, name = "Ironforge", group = "cities", start = 3000, kin = "alliance-cities" }

eq(L.SharedFrom(BB, { { GZ, 250 }, { BB, 62 } }), GZ, "a sibling that gets more makes the quest shared")
eq(L.SharedFrom(GZ, { { GZ, 250 }, { BB, 62 } }), nil, "the faction that gets most keeps it")
eq(L.SharedFrom(BB, { { GZ, 100 }, { BB, 100 } }), nil, "a tie is not shared")
eq(L.SharedFrom(BB, { { 576, 500 }, { BB, 50 } }), nil, "a faction of no kin never takes a quest")
eq(L.SharedFrom(576, { { GZ, 500 }, { 576, 50 } }), nil, "a faction without kin is never shared")
eq(L.SharedFrom(BB, { { SW, 500 }, { BB, 50 } }), nil, "another kin does not count")
eq(L.SharedFrom(BB, { { GZ, 200 }, { BB, 62 }, { GZ, 100 } }), GZ, "rewards of one faction add up")
eq(L.SharedFrom(BB, nil), nil); eq(L.SharedFrom(BB, { "junk", { GZ } }), nil, "malformed rewards share nothing")
eq(L.SharedTitle("steamwheedle"), "Shared from other towns"); eq(L.SharedTitle("alliance-cities"), "Shared from other cities")
eq(L.SharedTitle("horde-cities"), "Shared from other cities")
do
    local real = ns.Data.RepFactions
    ns.Data.RepFactions = { { id = GZ, kin = "steamwheedle" }, { id = BB } }
    eq(L.SharedFrom(BB, { { GZ, 250 }, { BB, 62 } }), nil, "a new faction list is read again")
    ns.Data.RepFactions = real
    eq(L.SharedFrom(BB, { { GZ, 250 }, { BB, 62 } }), GZ)
end

local function Rec(id, extra)
    local r = { id = id, time = id, prereqs = {}, entry = { members = { [id] = true } } }
    for k, v in pairs(extra or {}) do r[k] = v end
    return r
end
local groups = L.Group({ Rec(1, { canStart = true, giver = { zone = "Tanaris" } }), Rec(2, { canStart = true, shared = true, sharedFrom = GZ, giver = { zone = "Tanaris" } }),
    Rec(3, { canStart = true, repeatable = true, shared = true, sharedFrom = GZ }), Rec(4, { shared = true, sharedFrom = GZ, profession = { name = "Alchemy", missing = true } }) })
eq(#groups.shared, 3, "shared quests have one group of their own"); eq(groups.shared[1].id, 2)
eq(groups.available, 1, "a shared quest is not one to pick up"); eq(groups.repeatableNow, 0); eq(#groups.repeatable, 0); eq(#groups.professions, 0)
eq(#groups.zones, 1); eq(groups.open, 1)
eq(L.FirstQuest({ zones = {}, repeatable = {}, later = {}, professions = {}, shared = groups.shared }), 2, "a shared quest is the last fallback selection")

ns.RoutePlanner = { TravelTimes = function(points) local t = {}; for i in ipairs(points) do t[i] = 60 end; return t end }
ns.GetSettings = function() return {} end
R.RewardItems = { Prefetch = function() end, Get = function() return "Reward" end }
R.Connect(_G.QuestieLoader)
R.StartIndex(function() end); h.Flush()
R.index = { [GZ] = { 300, 301, 303, 307 }, [BB] = { 300, 301, 302, 303, 305, 307 }, [576] = { 305 }, [SW] = { 306 }, [IF] = { 306 } }
local model = R.BuildModel()
local bb, gz, ifm = model.byId[BB], model.byId[GZ], model.byId[IF]
eq(bb.recs[300].sharedFrom, GZ); eq(bb.recs[301].sharedFrom, nil); eq(gz.recs[300].sharedFrom, nil)
eq(bb.total, 3, "shared quests are not counted"); eq(bb.done, 0, "nor a completed shared quest"); eq(bb.open, 3)
eq(bb.available, 3); eq(bb.repeatableNow, 0, "a shared repeatable is not one to pick up now")
eq(#bb.groups.shared, 2); eq(bb.groups.shared[1].id, 300); eq(bb.groups.shared[2].id, 307)
for _, row in ipairs(bb.completedRows) do ok(row.id ~= 303, "a completed shared quest is not listed as completed") end
eq(gz.total, 4); eq(gz.done, 1); eq(gz.available, 2); eq(gz.repeatableNow, 1); eq(#gz.groups.shared, 0)
eq(ifm.total, 0); eq(ifm.open, 0); eq(ifm.available, 0); eq(ifm.allDone, false, "only shared quests is not all done"); eq(#ifm.groups.shared, 1)
eq(model.available, 5, "a quest of several factions counts once in the total")
eq(model.repeatableNow, 1)
h.done[302], h.done[301], h.done[305] = true, true, true
model = R.BuildModel(); bb = model.byId[BB]
eq(bb.total, 3); eq(bb.done, 3); eq(bb.open, 0); eq(bb.allDone, true, "shared quests do not hold a faction open")
states[306] = 2
model = R.BuildModel()
eq(model.byId[SW].inProgress, 1); eq(model.byId[IF].inProgress, 0, "a shared quest in the log is not in progress for the sibling")
states[306] = nil
local function Ids(quests) local t = {}; for _, q in ipairs(quests) do t[#t + 1] = q.id end; return table.concat(t, ",") end
eq(Ids(ns.RepQuests.Repeatables(GZ)), "307"); eq(Ids(ns.RepQuests.Repeatables(BB)), "", "the Rep Tracker skips a shared repeatable")
h.Restore()
