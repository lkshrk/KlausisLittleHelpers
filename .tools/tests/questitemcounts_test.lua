local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()

local db = { global = {} }
ns.GetDB = function() return db end
local objectives = {}
local objectiveCalls, notInLog = 0, {}
_G.C_QuestLog = {
    GetLogIndexForQuestID = function(id) if notInLog[id] then return nil end return objectives[id] and 1 or nil end,
    GetQuestObjectives = function(id) objectiveCalls = objectiveCalls + 1; return objectives[id] end,
}
local secret = {}
_G.issecretvalue = function(v) return v == secret end
addon("Core/QuestItemCounts.lua")
local Q = ns.QuestItemCounts
ok(Q ~= nil, "ns.QuestItemCounts exists")

eq(Q.Need(1, 10, "Feather"), nil, "nothing known gives nil")

ns.Data.RepTurnInCounts = { [1] = { [10] = 5, items = true, rep = 50 } }
eq(Q.Need(1, 10, "Feather"), 5, "the turn-in table is read lazily at call time")
eq(Q.Need(1, "items", "x"), nil, "non-number keys are never counts")
ns.Data.RepTurnInCounts[2] = { [10] = "5", [11] = 0 }
eq(Q.Need(2, 10), nil, "a non-number table count is ignored"); eq(Q.Need(2, 11), nil, "and a zero one")

eq(Q.Learn(1, 10, 6), true, "learning a new count reports a change")
eq(db.global.RepTracker.counts[1][10], 6, "learned counts keep their saved place")
eq(Q.Learn(1, 10, 6), false, "the same count again changes nothing")
eq(Q.Learn(1, 10, 0), false, "a zero count is not learned"); eq(Q.Learn(1, 10, secret), false, "nor a secret one")
eq(Q.Need(1, 10, "Feather"), 6, "learned beats the table")
eq(Q.Pick({ [10] = 4 }, { [10] = 5 }, 10), 4, "Pick: learned first"); eq(Q.Pick(nil, { [10] = 5 }, 10), 5, "then the table")
eq(Q.Pick({ [10] = 0 }, { [10] = 5 }, 10), 5, "an invalid learned count falls through")

objectives[1] = { { type = "monster", text = "Wolf slain: 0/3", numRequired = 3 },
    { type = "item", text = "Feather: 2/7", numRequired = 7 }, { type = "item", text = "Pelt: 0/2", numRequired = 2 } }
eq(Q.Need(1, 10, "Feather", 2), 7, "the log's numRequired beats learned, matched by name")
eq(Q.Need(1, 11, "Pelt", 2), 2)
eq(Q.Need(1, 12, "Bone", 2), nil, "no name match with several items gives no log count")
eq(Q.Need(1, 10, nil, 2), 6, "no name and several items falls back to learned")
objectives[3] = { { type = "item", text = "Something: 1/4", numRequired = 4 } }
eq(Q.Need(3, 30, "Item 30", 1), 4, "one item objective and one requested item match without a name")
eq(Q.Need(3, 30, "Item 30", 2), nil, "but not when the quest asks for two items")
eq(Q.Need(3, 30, "Item 30"), nil, "nor when the requested count is unknown")
objectives[4] = {}
ns.Data.RepTurnInCounts[4] = { [40] = 3 }
eq(Q.Need(4, 40, "Gem", 1), 3, "an empty objective list falls through")
objectives[5] = { { type = "item", text = secret, numRequired = 9 } }
eq(Q.Need(5, 50, "Gem", 2), nil, "a secret objective text never matches")
objectives[6] = { { type = "item", text = "Gem: 0/9", numRequired = secret } }
eq(Q.Need(6, 60, "Gem", 1), nil, "a secret numRequired is no count")
objectives[7] = secret
eq(Q.Need(7, 70, "Gem", 1), nil, "a secret objective list is ignored")
notInLog[1] = true; objectiveCalls = 0
eq(Q.Need(1, 10, "Feather", 2), 6, "a quest not in the log reads no objectives")
eq(objectiveCalls, 0, "and never calls GetQuestObjectives"); notInLog[1] = nil
local logIndex = _G.C_QuestLog.GetLogIndexForQuestID
_G.C_QuestLog.GetLogIndexForQuestID = function() return secret end
eq(#Q.Objectives(1), 0, "a secret log index counts as not in the log"); eq(objectiveCalls, 0)
_G.C_QuestLog.GetLogIndexForQuestID = logIndex
local list = Q.Objectives(1)
eq(objectiveCalls, 1); eq(#list, 2, "Objectives keeps the item objectives only")
eq(Q.Need(1, 10, "Feather", 2, list), 7); eq(Q.Need(1, 11, "Pelt", 2, list), 2)
eq(objectiveCalls, 1, "passed objectives are not read again")
_G.C_QuestLog = nil
eq(Q.Need(1, 10, "Feather", 2), 6, "no quest log API falls back to learned")

local quest = { id = 900, items = { { 5, 21377 }, { 2, 21383 } } }
_G.GetQuestID = function() return quest.id end
_G.GetNumQuestItems = function() return #quest.items end
_G.GetQuestItemInfo = function(kind, i)
    local item = quest.items[i]
    if kind == "required" and item then return "Item", 1, item[1], 1, true, item[2] end
end
local heard = {}
Q.OnProgress(function(questID, items, changed) heard[#heard + 1] = { questID, items, changed } end)
env.FireEvent("QUEST_PROGRESS")
eq(db.global.RepTracker.counts[900][21377], 5, "QUEST_PROGRESS learns any quest's counts")
eq(db.global.RepTracker.counts[900][21383], 2)
eq(#heard, 1, "listeners hear the dialog"); eq(heard[1][1], 900); eq(heard[1][3], true, "with a change")
eq(heard[1][2][1][1], 21377); eq(heard[1][2][1][2], 5, "and the items read")
env.FireEvent("QUEST_PROGRESS")
eq(heard[2][3], false, "the same dialog again changes nothing")
quest.id = secret
env.FireEvent("QUEST_PROGRESS")
eq(#heard, 2, "a secret quest id is skipped")
Q.OnProgress(function() end)
local frames = 0
for _, f in ipairs(env.frames) do if f.events.QUEST_PROGRESS then frames = frames + 1 end end
eq(frames, 1, "one event frame for every listener")

ns.Data.RepTurnInCounts[8385] = { [20558] = 3, extra = { [274895] = 3, [9] = 0, x = 2 } }
local extra = Q.Extra(8385)
eq(#extra, 1, "only valid extra items"); eq(extra[1].id, 274895); eq(extra[1].count, 3)
eq(#Q.Extra(1), 0, "no extra field gives none"); eq(#Q.Extra(secret), 0, "a secret quest id gives none")
eq(Q.Need(8385, 274895, "Darkspear Islands Mark of Honor", 2), 3, "an extra item has its count")
eq(Q.Need(8385, 20558, "Warsong Gulch Mark of Honor", 2), 3, "the objective items keep theirs")
eq(Q.Pick({ [274895] = 5 }, ns.Data.RepTurnInCounts[8385], 274895), 5, "a learned count beats the extra")
local logged = { { type = "item", text = "Darkspear Islands Mark of Honor: 1/4", numRequired = 4 } }
eq(Q.Need(8385, 274895, "Darkspear Islands Mark of Honor", 2, logged), 4, "the quest log beats the extra")
