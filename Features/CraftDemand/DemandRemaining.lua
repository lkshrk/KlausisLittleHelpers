local _, ns = ...

local D = ns.CraftDemand
local R = {}
D.Remaining = R

R.MIN = 60
R.NAMED = 3
local WRAP = 2 ^ 32 / 1000

local function Info(spell)
    local api = _G.C_Spell
    if type(api) ~= "table" or type(api.GetSpellCooldown) ~= "function" then return nil end
    local ok, info = pcall(api.GetSpellCooldown, spell)
    info = ok and ns.Plain.Value(info) or nil
    return type(info) == "table" and info or nil
end

local function Known(spell)
    local api = _G.C_SpellBook
    if type(api) ~= "table" or type(api.IsSpellKnown) ~= "function" then return false end
    local ok, known = pcall(api.IsSpellKnown, spell)
    return ok and ns.Plain.Flag(known)
end

function R.Read(spell, now)
    local info = type(spell) == "number" and type(now) == "number" and Info(spell)
    if not info then return nil end
    local start, length = ns.Plain.Number(info.startTime), ns.Plain.Number(info.duration)
    if not (start and length) then return nil end
    if start > 0 and length >= R.MIN then
        local left = start + length - now
        -- a cooldown begun before the client's clock wrapped reports a start in the future
        if left > length then left = left - WRAP end
        if left > 0 and left <= length then return "running", left end
    end
    return Known(spell) and "ready" or "unknown"
end

function R.Spell(recipes, seconds)
    for _, recipe in ipairs(type(recipes) == "table" and recipes or {}) do
        if type(recipe) == "table" and recipe[7] == seconds then return recipe[1] end
    end
    return nil
end

function R.Note(spell, now)
    local state, left = R.Read(spell, now)
    if state == "running" then return "ready in " .. D.Format.Left(left) end
    if state == "ready" then return "ready now" end
    return nil
end

function R.Lines(name, seconds, spell, learned, now, others)
    local lines = { { left = name .. " cooldown", gold = true }, { left = "Cooldown: " .. D.Format.Duration(seconds) } }
    local state, left = R.Read(spell, now)
    if state == "running" then
        lines[3] = { left = "Ready in " .. D.Format.Left(left) }
    elseif state == "ready" then
        lines[3] = { left = "Ready now", green = true }
    elseif state == "unknown" and learned == false then
        lines[3] = { left = "Not learned.", grey = true }
    end
    local count = type(others) == "table" and #others or 0
    if count > 0 then
        local names = {}
        for i = 1, math.min(count, R.NAMED) do names[i] = others[i] end
        local list = table.concat(names, ", ")
        if count > R.NAMED then list = list .. (" and %d more"):format(count - R.NAMED) end
        lines[#lines + 1] = { left = count == 1 and "Shares its cooldown with 1 other recipe." or
            ("Shares its cooldown with %d other recipes."):format(count), grey = true }
        lines[#lines + 1] = { left = list, grey = true }
    end
    return lines
end
