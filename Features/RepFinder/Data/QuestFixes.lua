local _, ns = ...
ns.Data = ns.Data or {}

-- Corrections over QuestieDB Forever data; each value and its source is in docs/rep-finder-gates.md.
local fixes = {}

local function minRep(faction, value, ids)
    for _, id in ipairs(ids) do
        fixes[id] = fixes[id] or {}
        fixes[id].minRep = { faction, value }
    end
end

local function repeatable(ids)
    for _, id in ipairs(ids) do
        fixes[id] = fixes[id] or {}
        fixes[id].repeatable = true
    end
end

-- scripts/rep-quests.py reads literal side, notRaces and maxRep calls with inline id lists
local function side(sideName, ids)
    for _, id in ipairs(ids) do
        fixes[id] = fixes[id] or {}
        fixes[id].side = sideName
    end
end

local function notRaces(races, ids)
    for _, id in ipairs(ids) do
        fixes[id] = fixes[id] or {}
        fixes[id].notRaces = races
    end
end

local function maxRep(faction, value, ids)
    for _, id in ipairs(ids) do
        fixes[id] = fixes[id] or {}
        fixes[id].maxRep = { faction, value }
    end
end

local function startItem(item, ids, dropFrom)
    for _, id in ipairs(ids) do
        fixes[id] = fixes[id] or {}
        fixes[id].startItem = item
        fixes[id].dropFrom = dropFrom
    end
end

local function starter(npc, ids)
    for _, id in ipairs(ids) do
        fixes[id] = fixes[id] or {}
        fixes[id].quest = fixes[id].quest or {}
        fixes[id].quest.npc = npc
    end
end

minRep(576, 0, {
    86814, 86798, 87346, 86792, 86796, 86777, 86927, 86799, 86797, 86812, 86813, 86752, 86791, 86804, 86926, 86925,
    92066, 92065, 8470, 8471,
})
minRep(2747, -3000, { 93925, 92111, 93831, 91697, 93825, 93826, 93827, 91698, 91696, 96830 })
minRep(2747, 0, { 94504, 93833, 93828, 93830, 93834, 96666 })
minRep(2747, 3000, { 93832, 95107, 95108, 95273 })
repeatable({ 86747, 96246, 93925 })
repeatable({ 94399, 96602, 98476, 93862 })
notRaces({ "Tauren" }, { 96241, 96259, 96260, 96294 })
maxRep(2740, 9000, { 96602 })
maxRep(2787, 9000, { 98476 })
maxRep(909, 5001, { 7885, 7893, 7898, 7903, 8222 })
side("Horde", { 99199, 99200 })
side("both", { 92646, 92700, 93735, 92551 })
minRep(609, 3000, { 8548 })
minRep(609, 9000, { 9248, 8572 })
minRep(609, 21000, { 8574 })
minRep(609, 42000, { 8573 })
minRep(93, 9000, { 92841, 92844, 92846, 92847, 92873, 92893, 92894, 93066, 93072, 93129, 93188, 93196 })
minRep(92, 9000, { 93034, 93035, 93037, 93041, 93044, 93045, 93058, 93062, 93122, 93125, 93128 })
side("both", { 92841, 92844, 92846, 92847, 92873, 92893, 92894, 93066, 93196, 93035, 93037, 93044, 93045, 93062, 93122, 93125, 96782 })
startItem(271612, { 95935 }, { npc = 263141, name = "Scaldaron" })
starter(5396, { 93226 })
starter(14566, { 97183 })
startItem(277661, { 97281 })
fixes[98918] = { rep = { { 2799, 200 } }, quest = { name = "Conquering the Isles", npc = 275273, level = 50 } }
fixes[98919] = { rep = { { 2798, 200 } }, quest = { name = "Conquering the Island", npc = 275276, level = 50 } }
fixes[93314] = { rep = { { 2765, 200 }, { 609, 200 } }, quest = { name = "The Gods of the Summit", npc = 278025, level = 60 } }
fixes[99600] = { rep = { { 2765, 200 } }, quest = { name = "The Darkness Below", npc = 278025, level = 60 } }
fixes[99602] = { rep = { { 2765, 200 } }, quest = { name = "The Wild King Must Die", npc = 278025, level = 60 } }
fixes[97267] = { rep = { { 2819, 1500 } }, quest = { name = "Unsullied Owl Statuette", level = 60 } }
startItem(275985, { 97267 }, { place = { name = "Barrow Deeps", zone = "Winterspring", mapID = 1452, x = 0.529, y = 0.404,
    entrance = "Barrow Deeps entrance", instanceID = 3052 } })

ns.Data.RepQuestFixes = fixes
