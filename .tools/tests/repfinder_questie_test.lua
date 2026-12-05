local fx = assert(loadfile(".tools/tests/fixtures/repfinder_questie.lua"))()
local db = {
    [100] = { name = "Pouches", reputationReward = { { 576, 150 } }, requiredLevel = 55, questLevel = 58,
        objectivesText = { "Bring 10 pouches", "to Ekkal." }, objectives = { nil, nil, { { 900 } } }, nextQuestInChain = 101 },
    [101] = { name = "More Pouches", reputationReward = { { 576, 100 } }, preQuestSingle = { 100 }, specialFlags = 1 },
    [102] = { name = "Done", reputationReward = { { 576, 75 } } },
    [103] = { name = "Wrong race", reputationReward = { { 576, 75 } } },
    [104] = { name = "Exclusive", reputationReward = { { 576, 75 } } },
}
local states = { [102] = 1, [103] = 6, [104] = 14, [101] = 7 }
local h = fx.Install(db, states)
h.done[102] = true
addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Features/RepFinder/Data/Factions.lua"); addon("Features/RepFinder/Data/QuestFixes.lua")
for _, f in ipairs({ "Standing", "Requirements", "Chains", "Grouping" }) do addon("Features/RepFinder/Logic/" .. f .. ".lua") end
addon("Features/RepFinder/Givers.lua"); addon("Features/RepFinder/Questie.lua")
local R = ns.RepFinder

local raw = { "Q", nil, nil, {}, 4, nil, nil }
eq(R.ApplyFix(raw, nil), raw, "no fix keeps Questie's data")
local fixed = R.ApplyFix(raw, { minRep = { 2747, 3000 }, repeatable = true })
eq(fixed[7][1], 2747); eq(fixed[7][2], 3000); eq(fixed[5], 5, "repeatable sets flag bit 1 and keeps the others"); eq(fixed[1], "Q")
eq(raw[7], nil, "Questie's data is not mutated"); eq(raw[5], 4)
eq(R.ApplyFix({ "Q", nil, nil, {}, 1 }, { repeatable = true })[5], 1, "already repeatable stays")
eq(R.ApplyFix({ "Q" }, { repeatable = true })[5], 1, "missing flags become repeatable")
eq(R.ApplyFix({ "Q", nil, nil, { { 1, 1 } } }, { rep = { { 2799, 200 } } })[4][1][2], 200, "a reward fix replaces Questie's")
local full = { "Q", nil, nil, {}, 0, nil, nil, 55, 58, { "x" }, 101 }
eq(R.ApplyFix(full, { repeatable = true })[11], 101, "detail fields survive a fix")
local fixes = ns.Data.RepQuestFixes
eq(fixes[96666].minRep[2], 0, "Burrow Bonding is offered at Neutral"); eq(fixes[93828].minRep[2], 0, "Neutral batch"); eq(fixes[91696].minRep[2], -3000, "Unfriendly batch"); eq(fixes[93832].minRep[2], 3000, "Friendly batch")
eq(fixes[93952], nil, "Balance Through Strength is offered while Hostile")
eq(fixes[86814].minRep[1], 576); eq(fixes[86814].minRep[2], 0, "Azshara quests need Neutral")
eq(fixes[86746], nil, "The Legashi Threat has no requirement"); eq(fixes[86747].repeatable, true, "Legashi Horns repeats")
eq(fixes[86747].minRep, nil)
eq(fixes[98918].rep[1][1], 2799); eq(fixes[98918].quest.npc, 275273, "Conquering the Isles is missing from Questie")
eq(fixes[98919].rep[1][1], 2798); eq(fixes[98919].quest.npc, 275276, "Questie has Conquering the Island without reward or giver")

local quest = { Starts = { NPC = { 235903 } } }
local near = R.GiverOf(quest, function() error("not used") end, function() return { 50, 25 }, 16, "Near" end, function() return 1447 end)
eq(near.npcId, 235903, "a single starter NPC is the nearest giver")
local two = R.GiverOf({ Starts = { NPC = { 1, 2 } } }, function(id) return { name = id == 2 and "Far" or "Other" } end,
    function() return { 50, 25 }, 16, "Far" end, function() return 1447 end)
eq(two.npcId, 2, "the nearest giver's NPC is found by name")
local unnamed = R.GiverOf({ Starts = { NPC = { 1, 2 } } }, function() return { name = "Other" } end,
    function() return { 50, 25 }, 16, "Nobody" end, function() return 1447 end)
eq(unnamed.npcId, 1, "no name match falls back to the first NPC")
local spawned = R.GiverOf(quest, function() return { name = "Ekkal", spawns = { [16] = { { 42.0, 38.9 } } } } end,
    function() return nil end, function() return 1447 end)
eq(spawned.npcId, 235903, "a giver from the NPC spawns")
eq(R.GiverOf({ Starts = { GameObject = { 5 } } }, function() end, function() return { 1, 1 }, 16, "Box" end, function() return 1447 end).npcId, nil,
    "an object starter has no NPC")
eq(near.zone, "Azshara", "a known map names the zone")
local ender = R.FinisherOf({ Starts = { NPC = { 1 } }, Finisher = { NPC = { 9 } } }, function() error("not used") end,
    function(points) return points.NPC[1] == 9 and { 10, 20 } or nil, 16, "Ender" end, function() return 1447 end)
eq(ender.npcId, 9, "the finisher comes from the Finisher NPCs"); eq(ender.name, "Ender"); eq(ender.x, 0.1); eq(ender.y, 0.2)
eq(R.FinisherOf({ Starts = { NPC = { 1 } } }, function() end, function() end, function() end), nil, "no finisher data, no finisher")
local savedMap = _G.C_Map
_G.C_Map = { GetMapInfo = savedMap.GetMapInfo, GetAreaInfo = function(id) return id == 2557 and "Dire Maul" or nil end }
local lydros = R.GiverOf({ Starts = { NPC = { 14368 } } }, function() error("not used") end, function() return { 50, 50 }, 2557, "Lydros" end, function() return 234 end)
eq(lydros.zone, "Dire Maul", "a map the client lacks is named by its area")
ns.Data.RepHints = { [14368] = { entrance = { name = "Dire Maul entrance" } } }
local hinted = R.GiverOf({ Starts = { NPC = { 14368 } } }, function() error("not used") end, function() return { 50, 50 }, 9999, "Lydros" end, function() return 234 end)
eq(hinted.zone, "Dire Maul entrance", "without an area name the hint's entrance names the zone")
ns.Data.RepHints = nil
_G.C_Map = savedMap

eq(R.Connect(nil), "Rep Finder: can't read Questie. Update Questie or KLH.")
eq(R.Connect({}), "Rep Finder: can't read Questie. Update Questie or KLH.")
eq(R.Connect(_G.QuestieLoader), nil)
ns.Data.RepQuestFixes = {}
local finished = 0
R.StartIndex(function() finished = finished + 1 end)
eq(R.building, true, "index builds in steps")
h.Flush()
eq(finished, 1, "onDone after the scan"); eq(R.building, false); eq(R.notice, nil); eq(R.index[576][1], 100)

eq(R.State(103), "excluded", "wrong race is excluded"); eq(R.State(104), "dropped"); eq(R.State(100), "open")
eq(R.Completed(102), true); eq(R.Completed(100), false)
eq(R.Standing(576), 2862); eq(R.Standing(2747), -3400, "an undiscovered faction starts at its start"); eq(R.Standing(1), 0)
eq(R.Static(100).data[1], "Pouches"); eq(R.Static(999), nil)

local recs, total, done = R.FactionQuests(ns.Data.RepFactions[6])
eq(total, 3, "completed counts; wrong race and exclusive do not"); eq(done, 1)
local p = recs[100]
eq(p.level, 55); eq(p.questLevel, 58); eq(p.objective, "Bring 10 pouches to Ekkal."); eq(p.nextInChain, 101)
eq(p.giver.npcId, 8001); eq(p.items[1].id, 900); eq(p.items[1].icon, 134344); eq(p.state, "open")
eq(p.items[1].name, "Pouch"); eq(p.items[1].have, 2); eq(p.rep, 150); eq(p.repeatable, false); eq(p.minRep, nil); eq(p.blockedText, nil)
eq(recs[101].prereqs[1], 100); eq(recs[104], nil, "exclusive has no record")
eq(recs[101].repeatable, true); eq(recs[101].nextInChain, nil); eq(recs[101].objective, nil)
local c = ns.RepFinderLogic.Chain(101, R.ChainContext(ns.Data.RepFactions[6]))
eq(#c, 2); eq(c[1].name, "Pouches"); eq(c[2].state, "current")
eq(#ns.RepFinderLogic.Chain(100, R.ChainContext(ns.Data.RepFactions[6])), 2, "next in chain is followed")

db[105] = { name = "Started", reputationReward = { { 576, 20 } }, requiredMinRep = { 576, 3000 } }
states[105] = 2
local started = R.Record(105, 576, {})
eq(started.state, "log"); eq(started.name, "Started", "the record name is the plain quest name"); eq(started.blockedText, nil)
eq(started.minRep[2], 3000); eq(started.finisher, nil, "no finisher in Questie, none on the record")
db[109] = { name = "Turn me in", reputationReward = { { 576, 20 } } }
states[109] = 2
local plainQuest = h.modules.QuestieDB.GetQuest
h.modules.QuestieDB.GetQuest = function(id)
    if id == 109 then return { Starts = { NPC = { 7000 } }, Finisher = { NPC = { 8001 } } } end
    return plainQuest(id)
end
local logged = R.Record(109, 576, {})
eq(logged.finisher.name, "Ekkal", "an in-progress quest knows its finisher"); eq(logged.finisher.npcId, 8001); eq(logged.finisher.mapID, 1447)
ok(math.abs(logged.finisher.x - 0.42) < 1e-6, "finisher spawn x")
states[109] = 0
eq(R.Record(109, 576, {}).finisher, nil, "an open quest is not routed to its finisher")
h.modules.QuestieDB.GetQuest = plainQuest
db[106] = { name = "Gated", reputationReward = { { 576, 20 } } }
states[106] = 9
local gated = R.Record(106, 576, {})
eq(gated.state, "blocked"); eq(gated.blockedText, "Unavailable: Reputation too low"); eq(gated.blocked, nil, "no version A block text")
db[107] = { name = "Corrected", reputationReward = { { 576, 20 } } }
ns.Data.RepQuestFixes[107] = { minRep = { 576, 3000 } }
local corrected = R.Record(107, 576, {})
eq(corrected.state, "open"); eq(corrected.minRep[2], 3000, "the corrected gate reaches the record")
ns.Data.RepQuestFixes[131] = { rep = { { 576, 60 } }, quest = { name = "Too low extra", npc = 8001, level = 70 } }
local extra = R.Record(131, 576, {})
eq(extra.name, "Too low extra"); eq(extra.level, 70, "an added quest keeps its level"); eq(extra.state, "blocked"); eq(extra.giver.npcId, 8001)
eq(extra.blockedText, "Unavailable: Needs level 70", "the block text names the level")
db[108] = { name = "Totem quest", reputationReward = { { 576, 20 } } }
local getQuest = h.modules.QuestieDB.GetQuest
h.modules.QuestieDB.GetQuest = function(id) if id == 108 then return { Starts = { Item = { 900 } } } end return getQuest() end
local totem = R.Record(108, 576, {})
eq(totem.startItem.id, 900); eq(totem.startItem.name, "Pouch"); eq(totem.startItem.have, 2); eq(totem.startItemName, nil); eq(totem.giver, nil)
local timbermaw = ns.Data.RepFactions[6]
local asked, isDoable = {}, h.modules.QuestieDB.IsDoableVerbose
h.modules.QuestieDB.IsDoableVerbose = function(id, ...)
    asked[id] = (asked[id] or 0) + 1
    return isDoable(id, ...)
end
ns.Data.RepQuestFixes[132] = { rep = { { 576, 60 } }, quest = { name = "Fix only", npc = 8001, level = 1 } }
states[132] = 6
R.index = { [576] = { 100, 132 } }
local fresh, freshTotal = R.FactionQuests(timbermaw)
eq(asked[132], nil, "a fix-only quest never asks Questie"); eq(fresh[132].state, "open", "a fix-only quest takes its own branch before the cache fills")
eq(freshTotal, 2); eq(asked[100], 1, "Questie is asked once per quest")
db[110] = { name = "After either", reputationReward = { { 576, 10 } }, preQuestSingle = { 111, 112 } }
db[111] = { name = "Barkskin side", reputationReward = { { 2747, 10 } } }
db[112] = { name = "Timbermaw side", reputationReward = { { 576, 10 } } }
R.index = { [576] = { 110, 112 }, [2747] = { 111 } }
local alt = ns.RepFinderLogic.Chain(110, R.ChainContext(timbermaw))
eq(alt[1].id, 112, "the previous step is the alternative in this faction's set")
eq(ns.RepFinderLogic.Chain(110, R.ChainContext(ns.Data.RepFactions[2]))[1].id, 111, "and in the other faction's set for that faction")
db[113] = { name = "Later done", reputationReward = { { 576, 20 } } }
db[114] = { name = "Too high", reputationReward = { { 576, 20 } } }
db[115] = { name = "Breadcrumb", reputationReward = { { 576, 20 } } }
db[116] = { name = "Unreachable", reputationReward = { { 576, 20 } }, preQuestSingle = { 122 } }
db[117] = { name = "Reachable", reputationReward = { { 576, 20 } }, preQuestSingle = { 122, 123 } }
db[122] = { name = "Gone alone" }
db[123] = { name = "Second start" }
states[113], states[114], states[115], states[122] = 13, 25, "unknown", 25
eq(R.State(113), "dropped", "a later quest in the chain done drops it"); eq(R.State(114), "dropped", "level too high is dropped")
eq(R.State(115), "dropped", "an unknown state Questie calls unavailable is dropped")
R.index = { [576] = { 113, 114, 115, 116, 117 } }
local filtered = R.FactionQuests(timbermaw)
eq(filtered[113], nil); eq(filtered[114], nil); eq(filtered[115], nil)
eq(filtered[116], nil, "a quest with no reachable prerequisite is left out")
eq(filtered[117].prereqs[1], 123, "a dropped alternative prerequisite is skipped"); eq(#filtered[117].prereqs, 1)
db[109] = { name = "No state", reputationReward = { { 576, 10 } } }
states[109] = false
eq(R.State(109), "open", "a quest without a numeric state is open")
h.Restore()
