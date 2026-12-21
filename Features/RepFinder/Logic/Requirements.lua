local _, ns = ...

local L = ns.RepFinderLogic or {}
ns.RepFinderLogic = L

local OUTSIDE = { available = "To pick up now", progress = "In progress", unavailable = "Not available yet" }

function L.ProfessionText(p)
    local name = (p.rankName and (p.rankName .. " ") or "") .. (p.name or "a profession")
    return "Requires " .. name .. (not p.missing and p.skill and (" " .. p.skill) or "")
end

function L.Requirements(rec, ctx)
    local out = {}
    if rec.profession then out[1] = { kind = "profession", text = L.ProfessionText(rec.profession), met = false } end
    if type(rec.level) == "number" then
        out[#out + 1] = { kind = "level", text = "Requires level " .. rec.level, met = ctx.level >= rec.level, need = rec.level }
    end
    if rec.minRep then
        local id, value = rec.minRep[1], rec.minRep[2]
        local label = L.StandingLabel(value)
        out[#out + 1] = { kind = "reputation", text = label .. " with " .. (ctx.factionName(id) or ("Faction " .. id)),
            met = ctx.standing(id) >= value, need = label }
    end
    for _, id in ipairs(rec.prereqs or {}) do
        local name = ctx.questName(id) or ("Quest " .. id)
        local info = ctx.outside and ctx.outside(id)
        local state = info and info.state
        out[#out + 1] = { kind = "quest", text = "Complete " .. name, stateText = state and OUTSIDE[state], met = false, need = name, questId = id,
            outside = state, giver = info and info.giver, mappable = state == "available" and info.giver ~= nil }
    end
    if rec.startItem then
        out[#out + 1] = { kind = "item", text = "Have " .. tostring(rec.startItem.name), met = (rec.startItem.have or 0) > 0 }
    end
    if rec.state == "blocked" and (not L.HasUnmet(out) or L.OnlyItemUnmet(out)) then
        local text = (rec.blockedText or ""):gsub("^Unavailable: ", "")
        out[#out + 1] = { kind = "other", text = text ~= "" and text or "Not available yet", met = false }
    end
    return out
end

function L.HasUnmet(reqs)
    for _, req in ipairs(reqs) do
        if not req.met then return true end
    end
    return false
end

function L.OnlyItemUnmet(reqs)
    local any = false
    for _, req in ipairs(reqs) do
        if not req.met then
            if req.kind ~= "item" then return false end
            any = true
        end
    end
    return any
end

local REASONS = {
    level = function(req) return "Requires level " .. req.need end,
    reputation = function(req) return "Requires " .. req.need end,
    quest = function(req) return "Complete " .. req.need end,
    item = function() return "Starts from an item" end,
    other = function(req) return req.text end,
    profession = function(req) return req.text end,
}

function L.Reason(reqs, rec)
    for _, req in ipairs(reqs) do
        if not req.met then return REASONS[req.kind](req) end
    end
    if not rec.giver and not rec.startItem then return "Quest giver unknown" end
    return nil
end

function L.FixGate(fix, env)
    if not fix then return nil end
    for _, race in ipairs(fix.notRaces or {}) do
        if race == env.race then return "excluded" end
    end
    if fix.maxRep and not env.inLog and env.standing(fix.maxRep[1]) >= fix.maxRep[2] then return "dropped" end
    return nil
end

function L.Prereqs(single, group, completed, dropped, inSet)
    dropped, inSet = dropped or function() return false end, inSet or {}
    local out = {}
    for _, id in ipairs(group or {}) do
        if not completed(id) then out[#out + 1] = id end
    end
    if single and single[1] then
        for _, id in ipairs(single) do
            if completed(id) then return out end
        end
        local first, inside
        for _, id in ipairs(single) do
            if not dropped(id) then
                first = first or id
                if inSet[id] then inside = id; break end
            end
        end
        if not first then return nil end
        out[#out + 1] = inside or first
    end
    return out
end
