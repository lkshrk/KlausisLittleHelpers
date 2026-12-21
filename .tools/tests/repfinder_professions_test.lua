local fx = assert(loadfile(".tools/tests/fixtures/repfinder_questie.lua"))()
local db = {
    [200] = { name = "Gem Cutting", reputationReward = { { 576, 150 } }, requiredSkill = { 755, 1 } },
    [201] = { name = "More Gems", reputationReward = { { 576, 100 } }, preQuestSingle = { 200 } },
    [202] = { name = "Fine Herbs", reputationReward = { { 576, 75 } }, requiredSkill = { 182, 150 } },
    [203] = { name = "Plain", reputationReward = { { 576, 50 } } },
    [204] = { name = "Done", reputationReward = { { 576, 75 } } },
    [205] = { name = "Elixirs", reputationReward = { { 576, 75 } }, requiredSpecialization = 28677 },
    [206] = { name = "Armour", reputationReward = { { 576, 75 } }, requiredRanks = { { 164, 4 } } },
}
local states = { [200] = 29, [201] = 7, [202] = 10, [204] = 1, [205] = 17, [206] = 30 }
local h = fx.Install(db, states); h.done[204] = true
addon("Core/Reputation.lua"); addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Features/RepFinder/Data/Factions.lua"); addon("Features/RepFinder/Data/QuestFixes.lua")
addon("Features/RepFinder/Data/Hints.lua")
for _, f in ipairs({ "Standing", "Requirements", "Chains", "Grouping", "PostRace" }) do addon("Features/RepFinder/Logic/" .. f .. ".lua") end
for _, f in ipairs({ "Givers", "IndexCache", "Questie", "Professions", "ChainNames", "Currencies", "Model" }) do addon("Features/RepFinder/" .. f .. ".lua") end
local R, L = ns.RepFinder, ns.RepFinderLogic

local known = { [182] = 100, [164] = true }
local env = {
    hasSkill = function(id, value) return known[id] ~= nil, type(known[id]) == "number" and known[id] >= value end,
    hasRanks = function(ranks) return known[ranks[1][1]] ~= nil, ranks[1][2] > 0 and ranks[1][2] <= 3, ranks[1][2] < 0 end,
    hasSpec = function(spec) return spec == 1 end,
    completed = function() return false end, inLog = function() return false end, level = 60,
}
eq(L.Profession({}, env), nil, "no profession requirement")
local need, unchecked = L.Profession({ requiredSkill = { 755, 1 } }, env)
eq(need.id, 755); eq(need.missing, true, "a profession the player lacks"); eq(unchecked, nil)
need = L.Profession({ requiredSkill = { 182, 150 } }, env)
eq(need.id, 182); eq(need.skill, 150); eq(need.missing, nil, "a profession below the needed skill")
eq(L.Profession({ requiredSkill = { 182, 100 } }, env), nil, "enough skill")
need = L.Profession({ requiredRanks = { { 164, 4 } } }, env)
eq(need.id, 164); eq(need.rank, 4); eq(need.missing, nil, "a rank too low")
eq(L.Profession({ requiredRanks = { { 164, 2 } } }, env), nil)
eq(L.Profession({ requiredRanks = { { 755, 2 } } }, env).missing, true, "a rank of a profession the player lacks")
need, unchecked = L.Profession({ requiredRanks = { { 164, -4 } } }, env)
eq(need, nil); eq(unchecked, "other", "a rank the player must not have is neither missing nor low")
need = L.Profession({ requiredSpecialization = 28677 }, env)
eq(need.spec, 28677); eq(need.missing, true, "a specialisation the player lacks")
eq(L.Profession({ requiredSpecialization = 1 }, env), nil); eq(L.Profession({ requiredSpecialization = 0 }, env), nil)
need, unchecked = L.Profession({ requiredSkill = 171 }, env)
eq(need, nil); eq(unchecked, "unknown", "a malformed requirement cannot be checked")
need, unchecked = L.Profession({ requiredSkill = { 755, 1 } }, {})
eq(need, nil); eq(unchecked, "unknown", "no profession reader, no verdict")
eq(L.PostRace({ requiredSkill = { 755, 1 } }, env), "blocked"); eq(L.PostRace({ requiredSkill = { 182, 150 } }, env), "blocked")
eq(L.PostRace({ requiredSkill = { 182, 100 } }, env), "open", "a met profession requirement no longer blocks")
eq(L.PostRace({ requiredSkill = { 182, 100 } }, { completed = env.completed, inLog = env.inLog, level = 60 }), "blocked", "unchecked stays blocked")
eq(L.PostRace({ requiredRanks = { { 164, -4 } } }, env), "blocked"); eq(L.PostRace({ requiredSpecialization = 28677 }, env), "blocked")

eq(L.ProfessionText({ name = "Jewelcrafting", missing = true }), "Requires Jewelcrafting")
eq(L.ProfessionText({ name = "Jewelcrafting", missing = true, skill = 50 }), "Requires Jewelcrafting", "no skill value for a profession the player lacks")
eq(L.ProfessionText({ name = "Herbalism", skill = 150 }), "Requires Herbalism 150")
eq(L.ProfessionText({ name = "Blacksmithing", rankName = "Artisan" }), "Requires Artisan Blacksmithing")
eq(L.ProfessionText({ missing = true }), "Requires a profession", "an unnamed profession")
local ctx = { level = 60, standing = function() return 0 end, factionName = function() end, questName = function() end }
local reqs = L.Requirements({ level = 70, state = "blocked", blockedText = "Unavailable: Profession missing", profession = { name = "Jewelcrafting", missing = true } }, ctx)
eq(reqs[1].kind, "profession"); eq(reqs[1].text, "Requires Jewelcrafting"); eq(reqs[1].met, false); eq(reqs[2].kind, "level")
eq(#reqs, 2, "Questie's generic text is not added"); eq(L.Reason(reqs, {}), "Requires Jewelcrafting", "the profession is the row's reason")

local function Rec(id, extra)
    local r = { id = id, time = id, prereqs = {} }
    for k, v in pairs(extra or {}) do r[k] = v end
    return r
end
local jc, herb = { name = "Jewelcrafting", missing = true }, { name = "Herbalism", skill = 150 }
local recs = { [1] = Rec(1, { profession = jc }), [2] = Rec(2, { prereqs = { 1 } }), [3] = Rec(3, { prereqs = { 2 } }), [4] = Rec(4, { profession = herb }),
    [5] = Rec(5, { prereqs = { 4 } }), [6] = Rec(6, { prereqs = { 1 }, state = "log", inProgress = true }), [7] = Rec(7, { canStart = true, giver = { zone = "Felwood" } }) }
eq(L.InheritProfessions(recs), 3, "a lacking profession reaches the quests behind it")
eq(recs[2].profession, jc); eq(recs[3].profession, jc); eq(recs[5].profession, nil, "a profession the player has is not inherited"); eq(recs[6].profession, nil, "nor by a quest in the log")
local list = {}
for i = 1, 7 do list[i] = recs[i] end
list[8] = Rec(8, { profession = { name = "Alchemy", missing = true } }); list[9] = Rec(9, { profession = { missing = true } })
local groups = L.Group(list)
eq(#groups.professions, 3); eq(groups.professions[1].name, "Alchemy", "profession groups sort by name"); eq(groups.professions[2].name, "Jewelcrafting")
eq(groups.professions[3].name, "Other professions", "an unnamed profession has its own group")
eq(#groups.professions[2].quests, 3); eq(groups.professions[2].quests[1].id, 1)
eq(#groups.later, 2, "a low skill stays with the locked quests"); eq(groups.later[1].id, 4); eq(#groups.zones, 2); eq(groups.available, 1); eq(groups.open, 4)
eq(L.FirstQuest({ zones = {}, repeatable = {}, later = {}, professions = groups.professions }), 8, "a profession quest is the last fallback selection")
eq(L.FirstQuest({ zones = {}, repeatable = {}, later = {} }), nil)

local QP = { GetProfessionName = function(_, id) return ({ [755] = "Jewelcrafting", [182] = "Herbalism", [164] = "Blacksmithing" })[id] end,
    GetSpecializationName = function(_, id) return id == 28677 and "Elixir Master" or nil end,
    GetRankName = function(_, rank) return rank == 4 and "Artisan" or nil end,
    HasProfessionAndSkillLevel = function(_, req) return env.hasSkill(req[1], req[2]) end,
    HasProfessionAndRankLevel = function(_, ranks) return env.hasRanks(ranks) end,
    HasSpecialization = function(spec) return env.hasSpec(spec) end }
h.modules.QuestieProfessions = QP
eq(R.QuestProfession(200), nil, "nothing before Questie is connected")
R.Connect(_G.QuestieLoader)
ns.Data.RepQuestFixes = {}
local p = R.QuestProfession(200)
eq(p.name, "Jewelcrafting"); eq(p.missing, true)
p = R.QuestProfession(202); eq(p.name, "Herbalism"); eq(p.skill, 150); eq(p.missing, nil)
p = R.QuestProfession(205); eq(p.name, "Elixir Master"); eq(p.missing, true)
p = R.QuestProfession(206); eq(p.name, "Blacksmithing"); eq(p.rankName, "Artisan"); eq(p.missing, nil)
eq(R.QuestProfession(203), nil); eq(R.QuestProfession(999), nil, "a quest Questie lacks")
QP.GetProfessionName = function() error("renamed") end
eq(R.QuestProfession(200).name, nil, "a failing name lookup leaves the profession unnamed"); eq(R.QuestProfession(200).missing, true)
QP.GetProfessionName = function(_, id) return ({ [755] = "Jewelcrafting", [182] = "Herbalism", [164] = "Blacksmithing" })[id] end
local hasSkill = QP.HasProfessionAndSkillLevel
QP.HasProfessionAndSkillLevel = nil
eq(R.QuestProfession(200), nil, "without the reader and without a profession state there is no verdict")
local DS = h.modules.QuestieDB.DoableStates
DS.PROFESSION_SKILL, DS.PROFESSION_SPECIALIZATION, DS.PROFESSION_MISSING, DS.PROFESSION_RANK = 10, 17, 29, 30
p = R.QuestProfession(200); eq(p.missing, true, "Questie's own verdict stands in for the reader"); eq(p.name, "Jewelcrafting")
p = R.QuestProfession(202); eq(p.missing, nil); eq(p.skill, 150)
QP.HasProfessionAndSkillLevel = hasSkill

ns.RoutePlanner = { TravelTimes = function(points) local t = {}; for i in ipairs(points) do t[i] = 60 end; return t end }
ns.GetSettings = function() return {} end
R.RewardItems = { Prefetch = function() end, Get = function() return "Reward" end }
R.StartIndex(function() end); h.Flush()
R.index = { [576] = { 200, 201, 202, 203, 204 } }
local tm = R.BuildModel().byId[576]
eq(tm.recs[200].profession.missing, true); eq(tm.recs[200].requirements[1].text, "Requires Jewelcrafting"); eq(tm.recs[200].reason, "Requires Jewelcrafting")
eq(tm.recs[200].canStart, false); eq(tm.recs[201].profession, tm.recs[200].profession, "the next step inherits the lacking profession")
eq(tm.recs[202].requirements[1].text, "Requires Herbalism 150", "a low skill names the real need"); eq(tm.recs[202].reason, "Requires Herbalism 150")
eq(#tm.recs[202].requirements, 1, "instead of Questie's generic text")
eq(tm.total, 3, "quests behind a lacking profession are not counted"); eq(tm.done, 1); eq(tm.open, 2); eq(tm.available, 1); eq(tm.allDone, false)
eq(#tm.groups.professions, 1); eq(tm.groups.professions[1].name, "Jewelcrafting"); eq(#tm.groups.professions[1].quests, 1, "the chain is one entry")
eq(tm.groups.professions[1].quests[1].id, 200); eq(#tm.groups.later, 1); eq(tm.groups.later[1].id, 202)
h.done[203] = true; states[203] = 1
R.index = { [576] = { 200, 201, 203, 204 } }
tm = R.BuildModel().byId[576]
eq(tm.total, 2); eq(tm.done, 2); eq(tm.open, 0); eq(tm.allDone, true, "profession quests do not hold a faction open"); eq(#tm.groups.professions, 1)
R.index = { [576] = { 200, 201 } }
tm = R.BuildModel().byId[576]
eq(tm.total, 0); eq(tm.open, 0); eq(tm.allDone, false, "nothing counted is not all done"); eq(tm.available, 0)

states[200] = 6
ns.Data.RepQuestFixes = { [200] = { side = "both" } }
_G.UnitClass = function() return "Warrior", "WARRIOR", 1 end
local kind = R.State(200)
eq(kind, "blocked", "a side fix still blocks on the profession")
eq(R.BuildModel().byId[576].recs[200].profession.name, "Jewelcrafting", "and names it")
known[755] = 300
eq(R.State(200), "open", "with the profession the side fix opens the quest")
h.Restore()
