local _, ns = ...
ns.Data = ns.Data or {}

-- Corrections over QuestieDB Forever data; sources: Wowhead Timbermaw Hold guide and quest pages, Barkskin guides (RestedXP csdworks/atis-hyjal-56-60-guide, Bald), in-game observation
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

minRep(576, 0, {
    86814, 86798, 87346, 86792, 86796, 86777, 86927, 86799, 86797, 86812, 86813, 86752, 86791, 86804, 86926, 86925,
    92066, 92065, 8470, 8471,
})
minRep(2747, -3000, { 93925, 92111, 93831, 91697, 93825, 93826, 93827, 91698, 91696, 96830 })
minRep(2747, 0, { 94504, 93833, 93828, 93830, 93834, 96666 })
minRep(2747, 3000, { 93832, 95107, 95108, 95273 })
repeatable({ 86747, 96246, 93925 })
fixes[98918] = { rep = { { 2799, 200 } }, quest = { name = "Conquering the Isles", npc = 275273, level = 50 } }
fixes[98919] = { rep = { { 2798, 200 } }, quest = { name = "Conquering the Island", npc = 275276, level = 50 } }

ns.Data.RepQuestFixes = fixes
