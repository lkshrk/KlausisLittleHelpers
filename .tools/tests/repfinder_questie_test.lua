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
addon("Core/Reputation.lua"); addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Features/RepFinder/Data/Factions.lua"); addon("Features/RepFinder/Data/QuestFixes.lua")
for _, f in ipairs({ "Standing", "Requirements", "Chains", "Grouping", "PostRace" }) do addon("Features/RepFinder/Logic/" .. f .. ".lua") end
addon("Features/RepFinder/Givers.lua"); addon("Core/QuestItemCounts.lua"); addon("Features/RepFinder/IndexCache.lua"); addon("Features/RepFinder/Questie.lua"); addon("Features/RepFinder/Professions.lua"); addon("Features/RepFinder/Model.lua")
local countsDB = { global = { RepTracker = { counts = { [100] = { [900] = 10 } } } } }
ns.GetDB = function() return countsDB end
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
local GUARD = "is a confirmed no-gate quest (docs/rep-finder-gates.md); guards against a wrong fix"
for _, id in ipairs({ 92596, 94369, 92640, 92598, 94613, 95986 }) do eq(fixes[id], nil, id .. " " .. GUARD) end
for _, id in ipairs({ 95118, 95063, 96774, 92432, 94484, 94491 }) do eq(fixes[id], nil, id .. " " .. GUARD) end
eq(fixes[94399].repeatable, true, "Ravasaur Provisions repeats to Exalted"); eq(fixes[94399].minRep, nil)
eq(fixes[96602].repeatable, true, "More Unstable Magic (Kirin Tor) repeats"); eq(fixes[98476].repeatable, true, "More Unstable Magic (Earthen Ring) repeats")
eq(fixes[96603], nil, "Unstable Magic is done once"); eq(fixes[93862].repeatable, true, "Crate Return repeats")
eq(fixes[95935].startItem, 271612, "Hail the Dragonslayer starts from the Head of Scaldaron")
eq(fixes[95935].dropFrom.npc, 263141); eq(fixes[95935].dropFrom.name, "Scaldaron")
eq(fixes[93226].quest.npc, 5396, "Captain Pentigast offers Buying Friendship: Magram")
eq(fixes[97267].startItem, 275985, "the Unsullied Owl Statuette starts its own quest")
local deeps = fixes[97267].dropFrom.place
eq(deeps.name, "Barrow Deeps"); eq(deeps.mapID, 1452, "the entrance is in Winterspring"); eq(deeps.x, 0.529); eq(deeps.y, 0.404)
eq(deeps.entrance, "Barrow Deeps entrance"); eq(deeps.instanceID, 3052); eq(fixes[97267].dropFrom.npc, nil)
local placed = R.DropOf(fixes[97267].dropFrom, function() error("not used") end, function() error("not used") end, function() error("not used") end)
eq(placed.place, "Barrow Deeps"); eq(placed.name, "Barrow Deeps"); eq(placed.via, "Barrow Deeps entrance"); eq(placed.mapID, 1452); eq(placed.zone, "Winterspring")
eq(placed.npcId, nil, "a place is no NPC")
local unplaced = R.DropOf({ place = { name = "Somewhere", mapID = 1452 } })
eq(unplaced.place, "Somewhere"); eq(unplaced.mapID, nil, "a place without a full point has no map target")
eq(R.DropOf({ place = {} }), nil, "a place needs a name")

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
ns.Data.RepHints = { [278025] = { entrance = { mapID = 2482, x = 0.89, y = 0.32, name = "Hyjal Summit entrance" } } }
local raid = R.GiverOf({ Starts = { NPC = { 278025 } } }, function() return { name = "Jereman" } end, function() end, function() end)
eq(raid.npcId, 278025, "a giver without spawns stands at its hint's entrance"); eq(raid.mapID, 2482); eq(raid.x, 0.89); eq(raid.y, 0.32)
eq(raid.zone, "Hyjal Summit entrance"); eq(raid.via, "Hyjal Summit entrance"); eq(raid.name, "Jereman")
ns.Data.RepHints = { [278025] = { text = "No entrance." } }
eq(R.GiverOf({ Starts = { NPC = { 278025 } } }, function() return { name = "Jereman" } end, function() end, function() end), nil, "no spawn and no entrance, no giver")
ns.Data.RepHints = nil
_G.C_Map = savedMap

local savedQuestie = _G.Questie
_G.Questie = nil
eq(R.Connect(nil), "Rep Finder: install Questie to see which quests give reputation.", "without Questie")
_G.Questie = savedQuestie or {}
eq(R.Connect(nil), "Rep Finder: can't read Questie. Update Questie or KLH.")
eq(R.Connect({}), "Rep Finder: can't read Questie. Update Questie or KLH.")
_G.Questie = savedQuestie
eq(R.Connect(_G.QuestieLoader), nil)
ns.Data.RepQuestFixes = {}
local finished = 0
R.StartIndex(function() finished = finished + 1 end)
eq(R.building, true, "index builds in steps")
h.Flush()
eq(finished, 1, "onDone after the scan"); eq(R.building, false); eq(R.notice, nil); eq(R.index[576][1], 100)

eq(R.State(103), "excluded", "wrong race is excluded"); eq(R.State(104), "dropped"); eq(R.State(100), "open")
do
    local savedFaction, savedClass = _G.UnitFactionGroup, _G.UnitClass
    local DS = _G.QuestieLoader:ImportModule("QuestieDB").DoableStates
    _G.UnitClass = function() return "Warrior", "WARRIOR", 1 end
    db[190] = { name = "Masked", reputationReward = { { 576, 75 } } }
    states[190] = DS.WRONG_RACE
    ns.Data.RepQuestFixes[190] = { side = "Horde" }
    _G.UnitFactionGroup = function() return "Horde" end
    eq(R.State(190), "open", "a Horde side fix opens a wrong-race quest for a Horde player")
    _G.UnitFactionGroup = function() return "Alliance" end
    eq(R.State(190), "excluded", "a Horde side fix never opens it for an Alliance player")
    ns.Data.RepQuestFixes[190] = { side = "both" }
    eq(R.State(190), "open", "a both fix opens it for either side")
    ns.Data.RepQuestFixes[190] = {}
    eq(R.State(190), "excluded", "without a side fix it stays excluded")
    ns.Data.RepQuestFixes[190] = { side = "both" }
    states[190] = DS.WRONG_CLASS
    eq(R.State(190), "excluded", "a wrong class stays excluded despite a side fix")
    states[190] = DS.WRONG_RACE
    db[190].requiredClasses = 2
    eq(R.State(190), "excluded", "a class mask the player lacks keeps a wrong-race quest excluded")
    db[190].requiredClasses = 1
    eq(R.State(190), "open", "a class mask the player has leaves it open")
    local savedRace = _G.UnitRace
    states[190] = nil
    ns.Data.RepQuestFixes[190] = { notRaces = { "Tauren" } }
    _G.UnitRace = function() return "Tauren", "Tauren" end
    eq(R.State(190), "excluded", "a Tauren is excluded by a notRaces fix whatever Questie says")
    _G.UnitRace = function() return "Orc", "Orc" end
    eq(R.State(190), "open", "an Orc is not excluded by it")
    _G.UnitRace = savedRace
    ns.Data.RepQuestFixes[190] = { maxRep = { 576, 9000 } }
    local rep = _G.C_Reputation
    local savedGet = rep.GetFactionDataByID
    rep.GetFactionDataByID = function() return { currentStanding = 9000 } end
    eq(R.State(190), "dropped", "standing at the cap drops the quest")
    rep.GetFactionDataByID = function() return { currentStanding = 8999 } end
    eq(R.State(190), "open", "standing below the cap leaves it open")
    rep.GetFactionDataByID = function() return { currentStanding = 9000 } end
    h.log[190], states[190] = true, DS.QUEST_LOG
    eq(R.State(190), "log", "a capped quest still in the log stays listed")
    h.log[190], states[190] = nil, nil
    rep.GetFactionDataByID = savedGet
    ns.Data.RepQuestFixes[190] = { side = "both" }
    states[190] = DS.WRONG_RACE
    db[190].requiredClasses = nil
    db[190].exclusiveTo = { 191 }
    h.done[191] = true
    eq(R.State(190), "dropped", "a completed exclusive quest drops it")
    h.done[191] = nil
    h.log[191] = true
    eq(R.State(190), "blocked", "an exclusive quest in the log blocks it")
    h.log[191] = nil
    eq(R.State(190), "open", "an untouched exclusive quest leaves it open")
    db[190].exclusiveTo = nil
    db[190].disabledByQuest = 193
    h.log[193] = true
    eq(R.State(190), "blocked", "a disabling quest in the log blocks it")
    h.log[193] = nil
    db[190].disabledByQuest = nil
    db[190].availableUntilCompleted = 192
    h.done[192] = true
    eq(R.State(190), "dropped", "a completed disabling quest drops it")
    h.done[192] = nil
    db[190].availableUntilCompleted = nil
    db[190].requiredSkill = 171
    eq(R.State(190), "blocked", "a profession requirement blocks it")
    db[190].requiredSkill = nil
    local savedBook, known = _G.C_SpellBook, {}
    _G.C_SpellBook = { IsSpellKnown = function(spell) return known[spell] == true end }
    db[190].requiredSpell = 5
    eq(R.State(190), "blocked", "a spell the player lacks blocks it")
    known[5] = true
    eq(R.State(190), "open", "a known required spell does not block")
    db[190].requiredSpell = -5
    eq(R.State(190), "blocked", "a spell the player must not know blocks it")
    known[5] = nil
    eq(R.State(190), "open", "an unknown forbidden spell does not block")
    _G.C_SpellBook = nil
    db[190].requiredSpell = 5
    eq(R.State(190), "blocked", "without the spell API a required spell blocks")
    _G.C_SpellBook = savedBook
    db[190].requiredSpell = nil
    db[190].requiredMaxLevel = 40
    eq(R.State(190), "dropped", "a player above the max level is dropped")
    ns.Data.RepQuestFixes[190] = nil
    _G.UnitFactionGroup, _G.UnitClass = savedFaction, savedClass
end
eq(R.Completed(102), true); eq(R.Completed(100), false)
eq(R.Standing(576), 2862); eq(R.Standing(2747), -3400, "an undiscovered faction starts at its start"); eq(R.Standing(1), 0)
eq(R.Static(100).data[1], "Pouches"); eq(R.Static(999), nil)

local recs, total, done = R.FactionQuests(ns.Data.RepFactions[6])
eq(total, 3, "completed counts; wrong race and exclusive do not"); eq(done, 1)
local p = recs[100]
eq(p.level, 55); eq(p.questLevel, 58); eq(p.objective, "Bring 10 pouches to Ekkal."); eq(p.nextInChain, 101)
eq(p.giver.npcId, 8001); eq(p.items[1].id, 900); eq(p.items[1].icon, 134344); eq(p.state, "open")
eq(p.items[1].need, 10, "the record carries the learned count needed"); eq(R.Record(101, 576).items[1], nil)
countsDB.global.RepTracker.counts[100] = nil
eq(R.FactionQuests(ns.Data.RepFactions[6])[100].items[1].need, nil, "no known count leaves need unset")
countsDB.global.RepTracker.counts[100] = { [900] = 10 }
local questLog, objectiveCalls = _G.C_QuestLog, 0
_G.C_QuestLog = setmetatable({
    GetLogIndexForQuestID = function(qid) return qid == 100 and 3 or nil end,
    GetQuestObjectives = function() objectiveCalls = objectiveCalls + 1; return { { type = "item", text = "Pouch: 0/12", numRequired = 12 } } end,
}, { __index = questLog })
local inLogRecs = R.FactionQuests(ns.Data.RepFactions[6])
eq(inLogRecs[100].items[1].need, 12, "a quest in the log takes its objective count")
eq(objectiveCalls, 1, "objectives are read once, only for the quest in the log")
_G.C_QuestLog = questLog
ns.Data.RepTurnInCounts = { [100] = { [900] = 10, extra = { [274895] = 3, [900] = 4 } } }
local withExtra = R.FactionQuests(ns.Data.RepFactions[6])[100]
eq(#withExtra.items, 2, "an extra hand-in item joins the Required items once")
eq(withExtra.items[2].id, 274895); eq(withExtra.items[2].need, 3, "with its declared count"); eq(withExtra.items[1].need, 10)
ns.Data.RepTurnInCounts = nil
eq(#R.FactionQuests(ns.Data.RepFactions[6])[100].items, 1, "no extra, Questie's objectives only")
eq(p.items[1].name, "Pouch"); eq(p.items[1].have, 2); eq(p.rep, 150); eq(p.repeatable, false); eq(p.minRep, nil); eq(p.blockedText, nil)
eq(recs[101].prereqs[1], 100); eq(recs[104], nil, "exclusive has no record")
eq(recs[101].repeatable, true); eq(recs[101].nextInChain, nil); eq(recs[101].objective, nil)
local c = ns.RepFinderLogic.Chain(101, R.ChainContext(ns.Data.RepFactions[6]))
eq(#c, 2); eq(c[1].name, "Pouches"); eq(c[2].state, "current")
eq(#ns.RepFinderLogic.Chain(100, R.ChainContext(ns.Data.RepFactions[6])), 2, "next in chain is followed")
eq(c[1].rep, 150, "chain steps carry their rep to the faction"); eq(c[2].rep, 100)
eq(R.BaseRep(102, 576), 75, "a completed quest keeps its rep"); eq(R.BaseRep(999, 576), nil, "no Questie data, no rep")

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
eq(logged.complete, false, "objectives not done yet")
h.complete[109] = true; eq(R.Record(109, 576, {}).complete, true, "ready to turn in"); h.complete[109] = nil
states[109] = 0
eq(R.Record(109, 576, {}).finisher, nil, "an open quest is not routed to its finisher")
eq(R.Record(109, 576, {}).complete, nil, "an open quest has no completion state")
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
eq(extra.blockedText, "Unavailable: Requires level 70", "the block text names the level")
db[108] = { name = "Totem quest", reputationReward = { { 576, 20 } } }
local getQuest = h.modules.QuestieDB.GetQuest
h.modules.QuestieDB.GetQuest = function(id) if id == 108 then return { Starts = { Item = { 900 } } } end return getQuest() end
local totem = R.Record(108, 576, {})
eq(totem.startItem.id, 900); eq(totem.startItem.name, "Pouch"); eq(totem.startItem.have, 2); eq(totem.startItemName, nil); eq(totem.giver, nil)
eq(totem.dropFrom, nil, "no Questie item data, no drop")
local itemData = { [901] = { npcDrops = { 8003, 8001 } }, [902] = { objectDrops = { 700 } }, [903] = { itemDrops = { 5 } } }
h.modules.QuestieDB.QueryItemSingle = function(id, key) return itemData[id] and itemData[id][key] end
h.modules.QuestieDB.GetObject = function(_, id) return id == 700 and { name = "A Dusty Tome" } or nil end
db[136] = { name = "Questie head", reputationReward = { { 576, 20 } } }
db[137] = { name = "Questie tome", reputationReward = { { 576, 20 } } }
db[138] = { name = "Questie container", reputationReward = { { 576, 20 } } }
db[139] = { name = "Fixed drop wins", reputationReward = { { 576, 20 } } }
ns.Data.RepQuestFixes[139] = { dropFrom = { npc = 9999, name = "Fixed" } }
local itemOf = { [136] = 901, [137] = 902, [138] = 903, [139] = 901 }
h.modules.QuestieDB.GetQuest = function(id) if itemOf[id] then return { Starts = { Item = { itemOf[id] } } } end return getQuest() end
local qhead = R.Record(136, 576, {})
eq(qhead.dropFrom.npcId, 8001, "a Questie item start takes its drop from Questie's item data"); eq(qhead.dropFrom.mapID, 1447)
eq(qhead.dropFrom.name, "Ekkal"); eq(qhead.dropFrom.others, 0, "two ids of one name are one source")
local tome = R.Record(137, 576, {})
eq(tome.dropFrom.object, 700, "an object drop when no NPC drops it"); eq(tome.dropFrom.name, "A Dusty Tome"); eq(tome.dropFrom.mapID, nil)
eq(R.Record(138, 576, {}).dropFrom, nil, "an item from another item keeps no source")
eq(R.Record(139, 576, {}).dropFrom.name, "Fixed", "a fix's drop source comes before Questie's")
h.modules.QuestieDB.QueryItemSingle, h.modules.QuestieDB.GetObject = nil, nil
local spawnsOf = { [1] = { name = "One", spawns = { [16] = { { 1, 1 } } } }, [2] = { name = "Two", spawns = { [16] = { { 1, 1 }, { 2, 2 } }, [17] = { { 3, 3 } } } },
    [3] = { name = "Three", spawns = { [16] = { { 1, 1 }, { 2, 2 }, { 3, 3 } } } }, [4] = { name = "One" } }
local get = function(id) return spawnsOf[id] end
local most = R.PickDrop({ 1, 3, 2, 4 }, nil, get, get)
eq(most.npc, 2, "the drop NPC with the most spawns, then the lowest id"); eq(most.name, "Two"); eq(most.others, 2, "others counted by name")
eq(R.PickDrop({ 4, 1 }, nil, get, get).npc, 1, "a tie goes to the lowest id")
eq(R.PickDrop({}, { 3 }, get, get).object, 3, "objects when no NPC drops it"); eq(R.PickDrop(nil, nil, get, get), nil)
eq(R.PickDrop({ 99 }, { 3 }, get, get).object, 3, "NPC ids Questie has no data for fall back to objects")
eq(R.PickDrop({ 99, 1 }, nil, get, get).npc, 1, "an id without data is skipped"); eq(R.PickDrop({ 99 }, { 98 }, get, get), nil)
local noObjects = { QueryItemSingle = function(_, key) return key == "objectDrops" and { 700 } or nil end, GetNPC = function() return nil end }
eq(R.ItemDrop(902, noObjects), nil, "an object source without GetObject has no data")
db[160] = { name = "Has a giver", reputationReward = { { 576, 20 } } }
ns.Data.RepQuestFixes[160] = { startItem = 900 }
h.modules.QuestieDB.GetQuest = function(id) if id == 160 then return { Starts = { NPC = { 8001 } } } end return getQuest() end
local given = R.Record(160, 576, {})
eq(given.giver.npcId, 8001, "a Questie giver stays"); eq(given.startItem, nil, "a start item fix does not apply to a quest with a giver")
db[134] = { name = "Hail", reputationReward = { { 576, 20 } } }
db[135] = { name = "Hail elsewhere", reputationReward = { { 576, 20 } } }
ns.Data.RepQuestFixes[134] = { startItem = 900, dropFrom = { npc = 8001, name = "Scaldaron" } }
ns.Data.RepQuestFixes[135] = { startItem = 900, dropFrom = { npc = 9999, name = "Nowhere" } }
h.modules.QuestieDB.GetQuest = function(id) if id == 134 or id == 135 then return { Starts = {} } end return getQuest() end
local hail = R.Record(134, 576, {})
eq(hail.startItem.id, 900, "a start item fix sets the start item"); eq(hail.giver, nil)
eq(hail.dropFrom.name, "Scaldaron", "the fix names the drop"); eq(hail.dropFrom.npcId, 8001); eq(hail.dropFrom.mapID, 1447)
ok(math.abs(hail.dropFrom.x - 0.42) < 1e-6, "the drop NPC's spawn from Questie"); eq(hail.dropFrom.zone, "Azshara")
local lost = R.Record(135, 576, {})
eq(lost.dropFrom.name, "Nowhere"); eq(lost.dropFrom.npcId, 9999); eq(lost.dropFrom.mapID, nil, "no spawn, no location")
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
db[140] = { name = "Costly", reputationReward = { { 576, 25 }, { 92, -100 }, { 471, 0 } } }
db[141] = { name = "Self loss", reputationReward = { { 576, 25 }, { 576, -10 } } }
local costly = R.Record(140, 576, {})
eq(costly.rep, 25); eq(#costly.losses, 1); eq(costly.losses[1].id, 92); eq(costly.losses[1].amount, 100, "a loss is a positive amount")
eq(R.Record(141, 576, {}).rep, 15, "own-faction entries are summed"); eq(R.Record(141, 576, {}).losses, nil, "a loss in the faction itself is not listed"); eq(R.Record(100, 576, {}).losses, nil, "no negative reward, no losses")
db[144] = { name = "Net loss", reputationReward = { { 576, -500 }, { 576, 100 }, { 92, 250 } } }
local net = R.Record(144, 576, {})
eq(net.rep, 0, "a net loss in the faction itself never makes rep negative")
eq(#net.losses, 1); eq(net.losses[1].id, 576); eq(net.losses[1].amount, 400, "it is listed as a loss of the net amount")
local stepRep, stepLosses = R.BaseRep(140, 576)
eq(stepRep, 25); eq(stepLosses[1].id, 92); eq(stepLosses[1].amount, 100, "a step lists losses to other factions")
eq(R.BaseRep(141, 576), 15, "a step sums its own-faction entries")
local netRep, netLosses = R.BaseRep(144, 576)
eq(netRep, -400, "a step's net loss to the faction stays negative"); eq(netLosses, nil, "and is not listed as a loss")
eq(R.BaseRep(140, 92), -100, "the rep is to the faction asked for")
db[145] = { name = "Outside" }
eq(R.BaseRep(145, 576), 0, "a Questie quest without a reward gives 0")
ns.Data.RepQuestFixes[146] = { quest = { name = "Fix without reward", npc = 8001 } }
eq(R.BaseRep(146, 576), nil, "a fix-only quest without a reward has no data")
ns.Data.RepQuestFixes[147] = { rep = { { 576, 60 } }, quest = { name = "Fix with reward", npc = 8001 } }
eq(R.BaseRep(147, 576), 60, "a fix-only quest's reward counts")
ns.Data.RepFactions[6].notLive = { { 140, 141 } }
eq(R.BaseRep(140, 576), nil, "a notLive quest has no data"); eq(R.BaseRep(144, 576), -400)
local ctxRep = R.ChainContext(ns.Data.RepFactions[6]).rep
eq(ctxRep(140), nil, "the chain context's rep skips notLive quests like BaseRep")
ns.Data.RepFactions[6].notLive = nil
eq(ctxRep(140), nil, "a context answers each quest once per build")
ctxRep = R.ChainContext(ns.Data.RepFactions[6]).rep
for _, id in ipairs({ 102, 140, 144, 145, 146, 147, 999 }) do
    local a, al = ctxRep(id)
    local b, bl = R.BaseRep(id, 576)
    eq(a, b, "the chain context's rep matches BaseRep for " .. id); eq(al and al[1].amount, bl and bl[1].amount)
end
local percent = ns.Reputation.BonusPercent
ns.Reputation.BonusPercent = function() return 10 end
eq(R.Record(147, 576, {}).rep, 66, "a quest's rep counts Diplomat"); eq(R.BaseRep(147, 576), 60, "the base stays the base")
eq(R.ChainContext(ns.Data.RepFactions[6]).rep(147), 66, "a chain step's rep counts it too")
ns.Reputation.BonusPercent = percent
db[142] = { name = "Listed", reputationReward = { { 576, 10 } } }
db[143] = { name = "Listed done", reputationReward = { { 576, 10 } } }
h.done[143] = true
R.index = { [576] = { 142, 143 } }
local _, kept, keptDone = R.FactionQuests(timbermaw)
eq(kept, 2); eq(keptDone, 1, "a faction lists its quests by default")
timbermaw.noQuests = true
local noRecs, noTotal, noDone = R.FactionQuests(timbermaw)
timbermaw.noQuests = nil
eq(next(noRecs), nil, "a noQuests faction yields no records"); eq(noTotal, 0); eq(noDone, 0)
local cenarion
for _, f in ipairs(ns.Data.RepFactions) do if f.id == 609 then cenarion = f end end
db[150] = { name = "Brann Bronzebeard's Lost Letter", reputationReward = { { 609, 100 } } }
local beforeLetter = h.modules.QuestieDB.GetQuest
h.modules.QuestieDB.GetQuest = function(id) if id == 150 then return { Starts = { Item = { 900 } } } end return beforeLetter(id) end
R.index = { [609] = { 150 } }
local letters, letterTotal = R.FactionQuests(cenarion)
h.modules.QuestieDB.GetQuest = beforeLetter
eq(cenarion.noQuests, nil, "the Cenarion Circle lists its quests")
eq(letterTotal, 1); ok(letters[150], "an item-started Cenarion Circle quest stays listed")
eq(letters[150] and letters[150].startItem.id, 900, "and keeps its start item")
do
    local DS = _G.QuestieLoader:ImportModule("QuestieDB").DoableStates
    local savedFixes, savedClass = ns.Data.RepQuestFixes, _G.UnitClass
    ns.Data.RepQuestFixes = fixes
    _G.UnitClass = function() return "Warrior", "WARRIOR", 1 end
    db[96782] = { name = "Covert Extraction", reputationReward = { { 349, 100 } }, requiredClasses = 8 }
    eq(fixes[96782] and fixes[96782].side, "both", "Covert Extraction carries a side fix")
    states[96782] = DS.WRONG_CLASS
    eq(R.State(96782), "excluded", "a rogue quest with a side fix stays excluded for a warrior")
    states[96782] = DS.WRONG_RACE
    eq(R.State(96782), "excluded", "the side fix does not reopen it through the race check either")
    _G.UnitClass = function() return "Rogue", "ROGUE", 4 end
    eq(R.State(96782), "open", "a rogue of the masked-out side gets it through the side fix")
    ns.Data.RepQuestFixes, _G.UnitClass = savedFixes, savedClass
    db[96782], states[96782] = nil, nil
end
h.Restore()
