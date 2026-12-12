local _, ns = ...

local L = ns.RepFinderLogic or {}
ns.RepFinderLogic = L

local function Has(value)
    return value ~= nil and value ~= 0
end

local function HasClass(mask, classId)
    return not classId or math.floor(mask / 2 ^ (classId - 1)) % 2 == 1
end

function L.Profession(q, env)
    local skill, ranks, spec = q.requiredSkill, q.requiredRanks, tonumber(q.requiredSpecialization) or 0
    if skill then
        if type(skill) ~= "table" or not env.hasSkill then return nil, "unknown" end
        local has, enough = env.hasSkill(skill[1], skill[2])
        if not has then return { id = skill[1], missing = true } end
        if not enough then return { id = skill[1], skill = skill[2] } end
    end
    if ranks then
        if type(ranks) ~= "table" or not env.hasRanks then return nil, "unknown" end
        local has, enough, negative = env.hasRanks(ranks)
        local first = type(ranks[1]) == "table" and ranks[1] or {}
        if negative then
            if has and not enough then return nil, "other" end
        elseif not has then
            return { id = first[1], missing = true }
        elseif not enough then
            return { id = first[1], rank = first[2] }
        end
    end
    if spec > 0 then
        if not env.hasSpec then return nil, "unknown" end
        if not env.hasSpec(spec) then return { spec = spec, missing = true } end
    end
end

function L.PostRace(q, env)
    if Has(q.requiredClasses) and not HasClass(q.requiredClasses, env.classId) then return "excluded" end
    local inLog
    for _, other in pairs(q.exclusiveTo or {}) do
        if env.completed(other) then return "dropped" end
        if env.inLog(other) then inLog = true end
    end
    if inLog or (Has(q.disabledByQuest) and env.inLog(q.disabledByQuest)) then return "blocked" end
    if Has(q.availableUntilCompleted) and env.completed(q.availableUntilCompleted) then return "dropped" end
    local need, unchecked = L.Profession(q, env)
    if need or unchecked then return "blocked" end
    if Has(q.requiredSpell) then
        local known = env.spellKnown(math.abs(q.requiredSpell))
        if (q.requiredSpell > 0 and not known) or (q.requiredSpell < 0 and known) then return "blocked" end
    end
    if Has(q.requiredMaxLevel) and env.level > q.requiredMaxLevel then return "dropped" end
    return "open"
end
