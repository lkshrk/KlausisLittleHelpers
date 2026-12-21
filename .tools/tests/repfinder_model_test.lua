local fx = assert(loadfile(".tools/tests/fixtures/repfinder_questie.lua"))()
local db = {
    [100] = { name = "Pouches", reputationReward = { { 576, 150 } } },
    [101] = { name = "More Pouches", reputationReward = { { 576, 100 } }, preQuestSingle = { 100 } },
    [104] = { name = "Gated", reputationReward = { { 576, 75 } }, requiredMinRep = { 576, 3000 } },
    [105] = { name = "Repeat", reputationReward = { { 576, 50 } }, specialFlags = 1 },
    [106] = { name = "Done", reputationReward = { { 576, 75 } } },
}
local states = { [101] = 7, [104] = 9, [106] = 1 }
local h = fx.Install(db, states); h.done[106] = true
local savedHandler = rawget(_G, "geterrorhandler")
addon("Core/Reputation.lua"); addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Features/RepFinder/Data/Factions.lua"); addon("Features/RepFinder/Data/QuestFixes.lua")
addon("Features/RepFinder/Data/Hints.lua")
for _, f in ipairs({ "Standing", "Requirements", "Chains", "Grouping", "PostRace" }) do addon("Features/RepFinder/Logic/" .. f .. ".lua") end
addon("Features/RepFinder/Givers.lua"); addon("Features/RepFinder/IndexCache.lua"); addon("Features/RepFinder/Questie.lua"); addon("Features/RepFinder/Professions.lua"); addon("Features/RepFinder/ChainNames.lua"); addon("Features/RepFinder/Currencies.lua"); addon("Features/RepFinder/Model.lua")
local R = ns.RepFinder
ns.Data.RepRewards = { [576] = { [5] = { 123 } } }
R.RewardItems = { Prefetch = function() end, Get = function() return "Verified reward" end }

R.notice = "Questie unavailable"
local fallback = R.BuildModel()
ok(fallback.byId and fallback.byId[576], "factions available without Questie")
ok(fallback.byId and fallback.byId[576] and fallback.byId[576].questsUnavailable, "quest availability is unknown without Questie")
R.notice = nil
R.Connect(_G.QuestieLoader)
ns.Data.RepQuestFixes = {}
eq(R.BuildModel().questsUnavailable, "Loading quests from Questie...", "loading before an index")
R.StartIndex(function() end)
eq(R.BuildModel().questsUnavailable, "Loading quests from Questie...", "loading while the index builds")
h.Flush()

local times, opts = 0, nil
ns.RoutePlanner = { TravelTimes = function(points, o)
    times, opts = times + 1, o
    local t = {}
    for i in ipairs(points) do t[i] = 60 * i end
    return t
end }
ns.GetSettings = function() return { useHearth = true, useTeleports = false } end
ns.Data.RepHints[8001] = { text = "By the tree." }
R.Retime(); local m = R.BuildModel()
eq(times, 1); R.BuildModel(); eq(times, 1, "travel reused until Retime")
eq(opts.hearth, true, "travel options follow the Turn-in Route settings"); eq(opts.teleports, false)
eq(m.loading, false); eq(m.notice, nil)
local tm = m.byId[576]
eq(tm.total, 5); eq(tm.done, 1); eq(tm.available, 1); eq(tm.open, 4); eq(tm.allDone, false); eq(tm.exalted, false, "Neutral is not Exalted")
eq(tm.inProgress, 0, "nothing in the log")
eq(tm.repNow, 250, "rep now: the Pouches chain still to earn (150 + 100), not the repeatable")
eq(tm.color, nil, "the model carries no faction colour"); eq(tm.standing.label, "Neutral"); eq(tm.standing.value, 2862); eq(tm.next.standing, "Friendly", "the next reward tier")
eq(tm.recs[100].canStart, true); eq(tm.recs[100].reason, nil); eq(tm.recs[100].inProgress, false)
eq(tm.recs[100].time, 60, "a rec carries its giver's travel time"); eq(R.TravelTime(tm.recs[100].giver), 60); eq(R.TravelTime(nil), math.huge)
eq(tm.recs[100].hint.text, "By the tree.", "the giver's hint attaches")
eq(tm.recs[101].canStart, false); eq(tm.recs[101].reason, "Complete Pouches")
eq(#tm.recs[101].chain, 2); eq(tm.recs[101].chain[1].name, "Pouches"); eq(tm.recs[101].chain[2].state, "current")
eq(tm.recs[104].requirements[1].text, "Friendly with Timbermaw Hold"); eq(tm.recs[104].canStart, false)
eq(tm.recs[104].reason, "Requires Friendly")
eq(tm.recs[105].canStart, true); eq(tm.repeatableNow, 1, "the repeatable that can start now is counted"); ok(m.repeatableNow >= 1, "and summed over the model")
eq(#tm.groups.repeatable, 1); eq(#tm.groups.later, 1, "the chain step after Pouches is not its own row"); eq(tm.groups.zones[1].quests[1].id, 100)
eq(#tm.groups.zones[1].quests, 1); eq(tm.memberOf[101], 100, "the step maps to its chain's entry"); eq(tm.recs[100].entry.key, 100)
eq(tm.recs[100].entry.chain[2].id, 101); eq(tm.recs[100].chainName, nil, "no chain name without BtWQuests"); eq(#tm.entries, 3, "Pouches chain, Gated, Repeat")
eq(m.factions[1].faction.id, 576, "factions with open quests first"); eq(m.available, 1)
local ad = m.byId[529]; eq(ad.discovered, false); eq(ad.standing.label, "Neutral"); eq(ad.standing.max, 3000)
eq(ad.total, 0); eq(ad.allDone, false, "a faction without quests is not all done")
eq(m.byId[2798], nil, "the other side's faction is left out")

ns.RoutePlanner.TravelTimes = function() error("boom") end
local caught; _G.geterrorhandler = function() return function(e) caught = e end end
R.Retime(); m = R.BuildModel(); ok(caught, "travel error reported"); eq(m.byId[576].recs[100].time, math.huge)
ns.RoutePlanner.TravelTimes = function(points) times = times + 1; local t = {} for i in ipairs(points) do t[i] = 30 * i end return t end

local fixes = ns.Data.RepQuestFixes
db[117] = { name = "Corrected gate", reputationReward = { { 576, 20 } } }
fixes[117] = { minRep = { 576, 3000 } }
db[118] = { name = "Corrected repeat", reputationReward = { { 576, 20 } } }
fixes[118] = { repeatable = true }
db[125] = { name = "In the log", reputationReward = { { 576, 20 } } }
fixes[125] = { minRep = { 576, 3000 } }
states[125] = 2
fixes[130] = { rep = { { 576, 60 } }, quest = { name = "Added quest", npc = 8001, level = 1 } }
fixes[131] = { rep = { { 576, 60 } }, quest = { name = "Added too high", npc = 8001, level = 70 } }
db[140] = { name = "Unfriendly batch", reputationReward = { { 2747, 20 } } }
fixes[140] = { minRep = { 2747, -3000 } }
R.index = { [576] = { 100, 117, 118, 125, 130, 131 }, [2747] = { 140 } }
R.Retime(); m = R.BuildModel(); tm = m.byId[576]
local gate = tm.recs[117]
eq(gate.state, "open"); eq(gate.requirements[1].text, "Friendly with Timbermaw Hold"); eq(gate.requirements[1].met, false)
eq(gate.canStart, false, "a corrected gate blocks a quest Questie calls available"); eq(gate.reason, "Requires Friendly")
eq(tm.groups.repeatable[1].id, 118, "a corrected repeatable is grouped as repeatable")
local log = tm.recs[125]
eq(log.inProgress, true); eq(tm.inProgress, 1, "a quest in the log counts as in progress")
eq(log.inProgress, true); eq(log.reason, nil, "a quest in the log is never blocked"); eq(log.canStart, false)
eq(tm.recs[130].state, "open"); eq(tm.recs[130].canStart, true, "a quest missing from Questie is open"); eq(tm.recs[130].time, 30)
eq(tm.recs[131].canStart, false); eq(tm.recs[131].reason, "Requires level 70", "an added quest's level is checked")
local bark = m.byId[2747]
eq(bark.discovered, false); eq(bark.standing.label, "Hostile")
eq(bark.recs[140].requirements[1].met, false); eq(bark.recs[140].reason, "Requires Unfriendly", "an undiscovered faction uses its start")

db[141] = { name = "Friendly batch", reputationReward = { { 2747, 20 } } }
fixes[141] = { minRep = { 2747, 3000 } }
h.standing[2747] = { reaction = 4, currentStanding = 500, currentReactionThreshold = 0, nextReactionThreshold = 3000 }
R.index[2747] = { 141 }
bark = R.BuildModel().byId[2747]
local friendly = bark.recs[141]
eq(friendly.state, "open", "Questie calls it open"); eq(friendly.canStart, false, "the corrected Friendly gate blocks it at Neutral")
eq(friendly.reason, "Requires Friendly"); eq(bark.available, 0); eq(#bark.groups.later, 1)

h.done[100], h.done[117], h.done[118], h.done[125], h.done[130], h.done[131] = true, true, true, true, true, true
tm = R.BuildModel().byId[576]
eq(tm.open, 0); eq(tm.allDone, true, "every quest done"); eq(tm.exalted, false, "all quests done is not Exalted")
h.standing[576] = { reaction = 8, currentStanding = 42999, currentReactionThreshold = 42000, nextReactionThreshold = 42999 }
eq(R.BuildModel().byId[576].exalted, true, "Exalted reaction")
h.standing[576] = { reaction = 7, currentStanding = 41000, currentReactionThreshold = 21000, nextReactionThreshold = 42000 }
eq(R.BuildModel().byId[576].exalted, false, "Revered still has rep to gain")
local revered = h.standing[576]
h.standing[576] = nil
eq(R.BuildModel().byId[576].discovered, false, "a faction without standing data is not discovered")
h.standing[576] = revered
eq(R.BuildModel().byId[576].faction.group, "classic")
h.standing[576] = { name = "Timbermaw Hold", reaction = 4, currentStanding = 2862, currentReactionThreshold = 0, nextReactionThreshold = 3000 }
eq(R.BuildModel().byId[576].discovered, true, "a named faction is discovered")
eq(R.BuildModel().byId[529].discovered, false, "no standing data is not discovered")
local savedUnitRace, secretRace = _G.UnitRace, {}
ns.Data.RepRewards[576][8] = { 124, 125 }
ns.Data.RepRewardRaces = { [576] = { [124] = { "Human" } } }
_G.UnitRace = function() return "Human", "Human" end
local raced = R.BuildModel().byId[576]
eq(raced.raceFree[124], true, "the player's race token frees the item"); eq(raced.raceFree[125], nil); eq(raced.raceName, "Human")
eq(raced.next.standing, "Friendly", "the next reward is unchanged below it")
_G.UnitRace = function() return "Zwerg", "Dwarf" end
raced = R.BuildModel().byId[576]
eq(raced.raceFree, nil, "another race is exempt from nothing"); eq(raced.raceName, nil)
local savedSecret = rawget(_G, "issecretvalue")
_G.issecretvalue = function(v) return v == secretRace end
_G.UnitRace = function() return secretRace, secretRace end
eq(R.BuildModel().byId[576].raceFree, nil, "a secret race token frees nothing")
_G.issecretvalue = savedSecret
_G.UnitRace = nil
eq(R.BuildModel().byId[576].raceFree, nil, "no UnitRace, no exemption")
_G.UnitRace, ns.Data.RepRewardRaces, ns.Data.RepRewards[576][8] = savedUnitRace, nil, nil
h.standing[576] = { reaction = 4, currentStanding = 2862, currentReactionThreshold = 0, nextReactionThreshold = 3000 }
db[119] = { name = "Exclusive sibling", reputationReward = { { 576, 20 } } }
states[119] = 14
db[120] = { name = "After the sibling", reputationReward = { { 576, 20 } }, preQuestSingle = { 119 } }
R.index[576] = { 100, 117, 118, 125, 130, 131, 119, 120 }
tm = R.BuildModel().byId[576]
eq(tm.allDone, true, "dropped quests do not hold a faction open")
eq(tm.total, 6, "dropped and unreachable quests count in neither total nor done"); eq(tm.done, tm.total, "All quests done means done equals total")

fixes[132] = { rep = { { 576, 60 } }, quest = { name = "No giver", level = 1 } }
db[133] = { name = "Escort running", reputationReward = { { 576, 20 } } }
states[133] = 5
R.index[576] = { 132, 133 }
tm = R.BuildModel().byId[576]
eq(tm.recs[132].state, "open"); eq(tm.recs[132].giver, nil); eq(tm.recs[132].canStart, false, "an open quest without a giver cannot start")
eq(tm.recs[132].reason, "Quest giver unknown")
eq(tm.recs[133].state, "progress"); eq(tm.recs[133].inProgress, true, "a parent-active quest is in progress")
eq(tm.recs[133].canStart, false); eq(tm.recs[133].reason, nil)

db[134] = { name = "Hail the Dragonslayer", reputationReward = { { 576, 150 } } }
fixes[134] = { startItem = 900, dropFrom = { npc = 8005, name = "Scaldaron" } }
local npcOf = h.modules.QuestieDB.GetNPC
local OWN_SPAWNS = { [8005] = { [16] = { { 31.5, 73.2 } } }, [8006] = { [16] = { { 12.0, 34.0 } } } }
h.modules.QuestieDB.GetNPC = function(self, id) if OWN_SPAWNS[id] then return { name = "Drop " .. id, spawns = OWN_SPAWNS[id] } end return npcOf(self, id) end
local questOf = h.modules.QuestieDB.GetQuest
h.modules.QuestieDB.GetQuest = function(id) if id == 134 then return { Starts = {} } end return questOf(id) end
local itemApi = _G.C_Item
local itemCount = itemApi.GetItemCount
itemApi.GetItemCount = function() return 0 end
R.index[576] = { 134 }
local hail = R.BuildModel().byId[576].recs[134]
eq(hail.startItem.id, 900, "a start item fix reaches the record"); eq(hail.giver, nil)
eq(hail.reason, "Starts from an item", "an item-started fix is not Quest giver unknown")
eq(hail.canStart, false); eq(hail.awaitsItem, true, "only the start item is missing")
eq(hail.dropFrom.name, "Scaldaron"); eq(hail.dropFrom.mapID, 1447, "the drop NPC's spawn from Questie")
ok(math.abs(hail.dropFrom.x - 0.315) < 1e-6, "the drop NPC has its own spawn, not a giver's")
ok(hail.dropTime < math.huge, "the drop NPC is timed with the givers"); eq(hail.dropTime, R.TravelTime(hail.dropFrom))
states[134] = 2
hail = R.BuildModel().byId[576].recs[134]
eq(hail.inProgress, true); eq(hail.awaitsItem, false, "a quest in the log awaits nothing"); eq(hail.dropTime, nil)
states[134] = nil
itemApi.GetItemCount = itemCount
hail = R.BuildModel().byId[576].recs[134]
eq(hail.canStart, true, "holding the item starts it"); eq(hail.reason, nil); eq(hail.awaitsItem, false)
h.modules.QuestieDB.GetQuest = questOf

R.index[576] = { 101 }
local function known() return R.BuildModel().byId[576].recs[101].giver end
local calls, asked = 0, nil
ns.RoutePlanner.TravelTimes = function(points) calls, asked = calls + 1, points; local t = {} for i in ipairs(points) do t[i] = 90 * i end return t end
R.Retime(); R.BuildModel(); eq(calls, 1, "the model times its givers after a Retime")
local outside = { mapID = 1447, x = 0.1, y = 0.2 }
R.UpdateTravel({ known(), outside })
eq(calls, 2, "a giver missing from the cache is timed without a Retime"); eq(#asked, 1, "only the missing giver is asked")
eq(R.TravelTime(outside), 90); eq(R.TravelTime(known()), 90, "the known giver keeps its time")
R.UpdateTravel({ outside }); R.BuildModel(); eq(calls, 2, "known givers are reused")
ns.RoutePlanner.TravelTimes = function() error("again") end
caught = nil
local failed = { mapID = 1447, x = 0.3, y = 0.4 }
R.UpdateTravel({ failed }); ok(caught, "a failed lookup is reported"); eq(R.TravelTime(failed), math.huge)
caught = nil; R.UpdateTravel({ failed }); eq(caught, nil, "a failed giver is not asked again until Retime")
R.Retime(); R.UpdateTravel({ failed }); ok(caught, "a Retime asks again")
ns.RoutePlanner.TravelTimes = function(points) calls = calls + 1; local t = {} for i in ipairs(points) do t[i] = 90 * i end return t end
R.Retime(); R.UpdateTravel({ outside }); eq(R.TravelTime(outside), 90)
ns.RoutePlanner.TravelTimes = function() calls = calls + 1; return nil end
caught = nil
local unseen = { mapID = 1447, x = 0.5, y = 0.6 }
R.Retime(); R.UpdateTravel({ outside, unseen })
eq(R.TravelTime(outside), 90, "without a player position the last known times stay"); eq(caught, nil, "an unknown position is no error")
eq(R.TravelTime(unseen), math.huge)
local asked0 = calls; R.UpdateTravel({ outside, unseen }); eq(calls, asked0 + 1, "times are asked again while the position is unknown")
ns.RoutePlanner.TravelTimes = function(points) calls = calls + 1; local t = {} for i in ipairs(points) do t[i] = 45 * i end return t end
R.UpdateTravel({ outside, unseen }); eq(R.TravelTime(outside), 45, "a known position recomputes them"); eq(R.TravelTime(unseen), 90)
local asked1 = calls; R.UpdateTravel({ outside, unseen }); eq(calls, asked1, "and caches them again")

db[150] = { name = "Sweetpaw Jam", reputationReward = { { 576, 30 } }, preQuestSingle = { 151 } }
db[151] = { name = "Of Friend and Fur" }
db[152] = { name = "Jam follow-up", reputationReward = { { 576, 30 } }, preQuestSingle = { 150 } }
R.index[576] = { 150, 152 }
local function JamLine() return R.BuildModel().byId[576].recs[150].requirements[1] end
local jam = JamLine()
eq(jam.text, "Complete Of Friend and Fur", "an outside prerequisite is named through R.QuestName"); eq(jam.outside, "available")
eq(jam.questId, 151); eq(jam.mappable, true); eq(jam.giver.name, "Ekkal"); eq(jam.giver.mapID, 1447)
eq(R.BuildModel().byId[576].recs[150].reason, "Complete Of Friend and Fur")
states[151] = 2; jam = JamLine(); eq(jam.outside, "progress"); eq(jam.mappable, false)
states[151] = 26; jam = JamLine(); eq(jam.outside, "unavailable"); eq(jam.mappable, false)
states[151] = nil
local inside = R.BuildModel().byId[576].recs[152].requirements[1]
eq(inside.text, "Complete Sweetpaw Jam", "a prerequisite in the faction's set has no state"); eq(inside.outside, nil)

local QDB = h.modules.QuestieDB
local queries, lookups, query, getQuest = 0, 0, QDB.QueryQuest, QDB.GetQuest
QDB.QueryQuest = function(...) queries = queries + 1; return query(...) end
QDB.GetQuest = function(...) lookups = lookups + 1; return getQuest(...) end
db[153] = { name = "Fresh", reputationReward = { { 576, 30 } } }
R.index[576] = { 150, 152, 153 }
R.BuildModel()
local q1, l1 = queries, lookups
ok(q1 > 0 and l1 > 0, "a new quest is read once")
R.BuildModel()
eq(queries, q1, "quest data is read once per session"); eq(lookups, l1, "quest starts are read once per session")
QDB.QueryQuest, QDB.GetQuest = query, getQuest

eq(ns.RepFinderLogic.FactionById(2747).name, "Barkskin Burrow"); eq(ns.RepFinderLogic.FactionById(1), nil)

local plainGetQuest = QDB.GetQuest
QDB.GetQuest = function(id) if id == 160 then return { Starts = { Item = { 900 } } } end return plainGetQuest(id) end
db[160] = { name = "Totem", reputationReward = { { 576, 20 } } }
R.index[576] = { 160 }
tm = R.BuildModel().byId[576]
local totem = tm.recs[160]
eq(totem.giver, nil); eq(totem.requirements[1].text, "Have Pouch"); eq(totem.requirements[1].met, true)
eq(totem.canStart, true, "an item quest with the item in the bags can start"); eq(totem.reason, nil)
eq(tm.groups.zones[1] and tm.groups.zones[1].quests[1].id, 160, "it sits in the open group"); eq(#tm.groups.later, 0)
QDB.GetQuest = plainGetQuest

local faction = ns.Data.RepFactions[1]
local savedUpcoming = faction.upcoming
faction.upcoming = { text = "A future event.", date = { year = 2026, month = 12, day = 9 } }
local savedDate = rawget(_G, "C_DateAndTime")
_G.C_DateAndTime = { GetCurrentCalendarTime = function() return { year = 2026, month = 12, monthDay = 9, weekday = 4 } end }
eq(R.Today().day, 9, "the realm calendar day"); eq(R.Today().month, 12); eq(R.Today().year, 2026)
m = R.BuildModel(); eq(m.byId[2765].upcoming, "A future event.")
eq(m.byId[2819].upcoming, nil); eq(m.byId[576].upcoming, nil)
_G.C_DateAndTime.GetCurrentCalendarTime = function() return { year = 2026, month = 12, monthDay = 10 } end
eq(R.BuildModel().byId[2765].upcoming, nil, "hidden after the date")
_G.C_DateAndTime = nil
eq(R.Today(), nil, "no clock, no date"); eq(R.BuildModel().byId[2765].upcoming, nil)
local savedClock = rawget(_G, "date")
_G.date = function(fmt) eq(fmt, "*t"); return { year = 2026, month = 11, day = 30, hour = 1 } end
eq(R.Today().day, 30, "falls back to the client date"); eq(R.Today().month, 11); eq(R.Today().year, 2026)
ok(R.BuildModel().byId[2765].upcoming, "shown before the date")
_G.date, _G.C_DateAndTime = savedClock, savedDate
faction.upcoming = savedUpcoming
R.notice = "Rep Finder: Questie changed (x missing)."; eq(R.BuildModel().questsUnavailable, R.notice); ok(R.BuildModel().byId[576])
R.notice = nil
_G.geterrorhandler = savedHandler
db[170] = { name = "Costly", reputationReward = { { 93, 10 }, { 92, -100 }, { 99999, -5 } } }
states[170] = 0
R.index = { [93] = { 170 } }
local function Losses() return R.BuildModel().byId[93].recs[170].losses end
local losses = Losses()
eq(losses[1].name, "Gelkis Clan Centaur", "a catalog faction is named from Factions.lua")
eq(losses[2].name, "Faction 99999", "a faction neither the game nor the catalog knows falls back to its id")
h.standing[99999] = { name = "Unlisted" }
eq(Losses()[2].name, "Unlisted", "the game's faction name comes first")
h.standing[99999] = nil
db[180] = { name = "Brutal Politics", reputationReward = { { 93, 50 } }, nextQuestInChain = 181 }
db[181] = { name = "Assault on the Kolkar", reputationReward = { { 92, 75 } }, nextQuestInChain = 182 }
db[182] = { name = "Broken Tears", reputationReward = { { 93, 75 } }, nextQuestInChain = 183 }
db[183] = { name = "Old news", nextQuestInChain = 184 }
db[184] = { name = "Aftermath", nextQuestInChain = 185 }
h.done[183] = true
R.index = { [93] = { 180, 182 } }
local built, record = {}, R.Record
R.Record = function(id, ...) built[id] = (built[id] or 0) + 1; return record(id, ...) end
local magram = R.BuildModel().byId[93]
R.Record = record
eq(magram.recs[181], nil, "an outside step is not one of the faction's quests")
local step = magram.extra[181]
eq(step.name, "Assault on the Kolkar"); eq(step.outside, true); eq(step.rep, 0, "it gives no reputation with this faction")
eq(step.canStart, true, "an outside step is decorated like any quest"); eq(step.giver.name, "Ekkal")
eq(step.time, R.TravelTime(step.giver), "an outside chain step has giver travel time")
local ids, stepStates = {}, {}
for i, s in ipairs(step.chain) do ids[i], stepStates[i] = s.id, s.state end
eq(table.concat(ids, ","), "180,181,182,183,184,185", "an outside step shows its parent quest's chain")
eq(table.concat(stepStates, ","), "todo,current,todo,done,todo,todo", "with itself as the current step")
eq(magram.recs[180].chain[2].state, "todo", "the parent's own chain is left unchanged")
ok(step.chain ~= magram.recs[180].chain, "the chain is a copy")
local after = {}
for i, s in ipairs(magram.extra[184].chain) do after[i] = s.id .. ":" .. s.state end
eq(table.concat(after, ","), "180:todo,181:todo,182:todo,183:done,184:current,185:todo", "a step in two chains takes the longest")
eq(magram.extra[183], nil, "a completed step stays inert"); eq(magram.extra[185], nil, "a step Questie lacks stays inert")
local cr = magram.recs[180].chainRep
eq(cr.remaining, 125, "the chain sum is the rep of its not completed steps"); eq(cr.total, 125); eq(cr.done, 1); eq(cr.count, 6)
eq(cr.unknown, 1, "a step Questie lacks counts 0 and is named")
eq(magram.recs[180].chain[1].rep, 50, "steps carry their rep"); eq(magram.recs[180].chain[4].rep, 0, "a completed step without reward counts 0")
local xr = magram.extra[181].chainRep
eq(table.concat({ xr.remaining, xr.total, xr.done, xr.count, xr.unknown }, ","), "125,125,1,6,1", "an outside step's record has its row's sum")
eq(magram.extra[181].chain[2].rep, 0, "an outside step gives 0 to this faction")
eq(magram.total, 2, "outside steps are not counted"); eq(magram.available, 1, "one chain to pick up"); eq(magram.open, 2, "open stays per quest")
local listed = {}
for _, z in ipairs(magram.groups.zones) do for _, q in ipairs(z.quests) do listed[#listed + 1] = q.id end end
for _, q in ipairs(magram.groups.repeatable) do listed[#listed + 1] = q.id end
for _, q in ipairs(magram.groups.later) do listed[#listed + 1] = q.id end
table.sort(listed); eq(table.concat(listed, ","), "180", "one entry for the chain; outside steps are in no group")
eq(magram.memberOf[182], 180); eq(magram.memberOf[181], 180, "an outside step maps to its entry")
eq(built[181], 1, "an outside step is built once"); eq(built[184], 1); eq(built[185], 1); eq(built[183], 1)
local outsideBuilds = 0
for id, n in pairs(built) do if id ~= 180 and id ~= 182 then outsideBuilds = outsideBuilds + n end end
eq(outsideBuilds, 4, "only chain steps outside the set are built")
eq(R.BuildModel().byId[576].extra ~= nil, true, "every faction model has an extra table")
db[191] = { name = "Gelkis errand", reputationReward = { { 93, 20 } }, nextQuestInChain = 192 }
db[192] = { name = "Raid the Magram", reputationReward = { { 93, -500 }, { 92, 250 } } }
R.index = { [93] = { 191 } }
local raid = R.BuildModel().byId[93].extra[192]
eq(raid.rep, 0, "an outside step that lowers the faction shows no gain")
eq(#raid.losses, 1); eq(raid.losses[1].id, 93); eq(raid.losses[1].amount, 500)
eq(raid.losses[1].name, "Magram Clan Centaur", "the faction's own loss is named like any other")
eq(raid.chainRep.remaining, -480, "a step that lowers the faction subtracts from the sum")
eq(raid.chain[2].rep, -500); eq(raid.chain[2].losses, nil)
db[195] = { name = "Gelkis lead-in", nextQuestInChain = 196 }
db[196] = { name = "Gelkis task", reputationReward = { { 93, 20 } }, preQuestSingle = { 195 }, nextQuestInChain = 192 }
R.index = { [93] = { 196 } }
local lead = R.BuildModel().byId[93]
eq(lead.groups.zones[1] and lead.groups.zones[1].quests[1].id, 195, "an outside step that can start represents the chain")
eq(lead.groups.zones[1].quests[1].outside, true); eq(lead.available, 1); eq(#lead.groups.later, 0); eq(lead.open, 1)
eq(lead.extra[195].entry.key, 195); eq(lead.memberOf[196], 195)
eq(lead.extra[195].chainRep.remaining, -480, "the representative carries the chain sum")
ok(lead.extra[195].time ~= nil, "an outside representative has a travel time")
db[197] = { name = "Lead to the head", reputationReward = { { 93, 20 } }, nextQuestInChain = 198 }
db[198] = { name = "Outside head", reputationReward = { { 92, 20 } } }
fixes[198] = { startItem = 900, dropFrom = { npc = 8006, name = "Outside drop" } }
local questBefore = h.modules.QuestieDB.GetQuest
h.modules.QuestieDB.GetQuest = function(id) if id == 198 then return { Starts = {} } end return questBefore(id) end
itemApi.GetItemCount = function() return 0 end
R.index = { [93] = { 197 } }
local outsideHead = R.BuildModel().byId[93].extra[198]
eq(outsideHead.awaitsItem, true, "an outside step can await its start item")
ok(outsideHead.dropTime and outsideHead.dropTime < math.huge, "an outside step's drop NPC is timed")
itemApi.GetItemCount = itemCount
h.modules.QuestieDB.GetQuest, h.modules.QuestieDB.GetNPC = questBefore, npcOf
db[193] = { name = "Lonely", reputationReward = { { 93, 20 } } }
R.index = { [93] = { 193 } }
eq(R.BuildModel().byId[93].recs[193].chainRep, nil, "a quest outside any chain has no chain sum")
h.Restore()
