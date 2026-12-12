local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local POST_RACE = { "requiredClasses", "exclusiveTo", "disabledByQuest", "availableUntilCompleted", "requiredSkill",
    "requiredRanks", "requiredSpecialization", "requiredSpell", "requiredMaxLevel" }
local NEEDS = { "requiredSkill", "requiredRanks", "requiredSpecialization" }

local function Module(name)
    local module = R.modules and R.modules[name]
    return type(module) == "table" and module or nil
end

local function Env()
    local env = {}
    local QP = Module("QuestieProfessions")
    if not QP then return env end
    if type(QP.HasProfessionAndSkillLevel) == "function" then
        env.hasSkill = function(id, value) return QP:HasProfessionAndSkillLevel({ id, value }) end
    end
    if type(QP.HasProfessionAndRankLevel) == "function" then
        env.hasRanks = function(ranks) return QP:HasProfessionAndRankLevel(ranks) end
    end
    if type(QP.HasSpecialization) == "function" then
        env.hasSpec = function(spec) return QP.HasSpecialization(spec) end
    end
    return env
end

function R.AfterRace(id)
    local f = Module("QuestieDB").QueryQuest(id, POST_RACE)
    if not f then return "open" end
    local q = {}
    for i, name in ipairs(POST_RACE) do q[name] = f[i] end
    local env = Env()
    env.completed, env.inLog, env.level = R.Completed, C_QuestLog.IsOnQuest, UnitLevel("player")
    env.classId = select(3, _G.UnitClass("player"))
    env.spellKnown = function(spell) return C_SpellBook and C_SpellBook.IsSpellKnown(spell) or false end
    return ns.RepFinderLogic.PostRace(q, env)
end

local function FromState(DB, id, q)
    local states = DB.DoableStates
    if type(DB.IsDoableVerbose) ~= "function" or type(states) ~= "table" then return nil end
    local _, _, state = DB.IsDoableVerbose(id, false, true, true)
    if type(state) ~= "number" then return nil end
    local skill = type(q.requiredSkill) == "table" and q.requiredSkill or {}
    local rank = type(q.requiredRanks) == "table" and type(q.requiredRanks[1]) == "table" and q.requiredRanks[1] or {}
    if state == states.PROFESSION_MISSING then return { id = skill[1] or rank[1], missing = true } end
    if state == states.PROFESSION_SPECIALIZATION then return { spec = q.requiredSpecialization, missing = true } end
    if state == states.PROFESSION_SKILL then return { id = skill[1], skill = skill[2] } end
    if state == states.PROFESSION_RANK then return { id = rank[1], rank = rank[2] } end
end

local function Name(QP, method, id)
    if not (QP and id and type(QP[method]) == "function") then return nil end
    local good, name = pcall(QP[method], QP, id)
    return good and type(name) == "string" and name ~= "" and name or nil
end

function R.QuestProfession(id)
    local DB = Module("QuestieDB")
    if not (DB and type(DB.QueryQuest) == "function") then return nil end
    local f = DB.QueryQuest(id, NEEDS)
    if not (f and (f[1] or f[2] or (tonumber(f[3]) or 0) > 0)) then return nil end
    local q = { requiredSkill = f[1], requiredRanks = f[2], requiredSpecialization = f[3] }
    local need, unchecked = ns.RepFinderLogic.Profession(q, Env())
    if unchecked == "unknown" then need = FromState(DB, id, q) end
    if not need then return nil end
    local QP = Module("QuestieProfessions")
    need.name = Name(QP, "GetProfessionName", need.id) or Name(QP, "GetSpecializationName", need.spec) or Name(QP, "GetProfessionName", need.spec)
    need.rankName = Name(QP, "GetRankName", need.rank)
    return need
end

function R.SourceProfession(p)
    if type(p) ~= "table" or type(p.id) ~= "number" then return nil end
    local need = ns.RepFinderLogic.Profession({ requiredSkill = { p.id, 1 } }, Env())
    if not need then return nil end
    need.name = Name(Module("QuestieProfessions"), "GetProfessionName", p.id) or p.name
    return need
end
