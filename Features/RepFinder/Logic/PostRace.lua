local _, ns = ...

local L = ns.RepFinderLogic or {}
ns.RepFinderLogic = L

local function Has(value)
    return value ~= nil and value ~= 0
end

local function HasClass(mask, classId)
    return not classId or math.floor(mask / 2 ^ (classId - 1)) % 2 == 1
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
    if q.requiredSkill or q.requiredRanks or (q.requiredSpecialization or 0) > 0 then return "blocked" end
    if Has(q.requiredSpell) then
        local known = env.spellKnown(math.abs(q.requiredSpell))
        if (q.requiredSpell > 0 and not known) or (q.requiredSpell < 0 and known) then return "blocked" end
    end
    if Has(q.requiredMaxLevel) and env.level > q.requiredMaxLevel then return "dropped" end
    return "open"
end
