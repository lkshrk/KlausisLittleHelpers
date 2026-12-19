local _, ns = ...

local Rep = ns.Reputation or {}
ns.Reputation = Rep

Rep.EXALTED = 42000
Rep.CAP = 42999

Rep.STANDINGS = {
    { -42000, 1, "Hated" }, { -6000, 2, "Hostile" }, { -3000, 3, "Unfriendly" }, { 0, 4, "Neutral" },
    { 3000, 5, "Friendly" }, { 9000, 6, "Honored" }, { 21000, 7, "Revered" }, { 42000, 8, "Exalted" },
}

local STANDING_FALLBACK = {
    { 0.8, 0.3, 0.22 }, { 0.8, 0.3, 0.22 }, { 0.75, 0.27, 0 }, { 0.9, 0.7, 0 },
    { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 },
}

local function unpack3(c)
    if type(c) ~= "table" then return nil end
    if c.r then return c.r, c.g, c.b end
    return c[1], c[2], c[3]
end

function Rep.FactionName(id)
    local api = _G.C_Reputation
    local data = api and api.GetFactionDataByID and api.GetFactionDataByID(id)
    local name = type(data) == "table" and ns.Plain.Text(data.name)
    if name and name ~= "" then return name end
    for _, faction in ipairs(ns.Data and ns.Data.RepFactions or {}) do
        if faction.id == id then return faction.name end
    end
end

function Rep.TierIndex(value)
    value = tonumber(value) or 0
    local index = 1
    for i, standing in ipairs(Rep.STANDINGS) do
        if value >= standing[1] then index = i end
    end
    return index
end

function Rep.TierLabel(index)
    local standing = Rep.STANDINGS[index]
    return _G["FACTION_STANDING_LABEL" .. standing[2]] or standing[3]
end

function Rep.StandingLabel(value)
    return Rep.TierLabel(Rep.TierIndex(value))
end

local function Build(index, value, cur, max)
    local out = { label = Rep.TierLabel(index), reaction = Rep.STANDINGS[index][2], value = value, cur = cur, max = max, capped = false }
    if max <= 0 then out.cur, out.max, out.capped = 1, 1, true end
    return out
end

function Rep.Standing(data, start)
    if not data then
        local value = math.max(tonumber(start) or 0, Rep.STANDINGS[1][1])
        local index = Rep.TierIndex(value)
        local floor = Rep.STANDINGS[index][1]
        local ceil = Rep.STANDINGS[index + 1] and Rep.STANDINGS[index + 1][1] or floor
        return Build(index, value, value - floor, ceil - floor)
    end
    local floor = data.currentReactionThreshold or 0
    local index = data.reaction and Rep.STANDINGS[data.reaction] and data.reaction or Rep.TierIndex(data.currentStanding or 0)
    return Build(index, data.currentStanding, (data.currentStanding or 0) - floor, (data.nextReactionThreshold or 0) - floor)
end

function Rep.Reaction(st)
    return st and st.reaction or 4
end

function Rep.PlayerRace()
    if type(_G.UnitRace) ~= "function" then return nil end
    local name, file = _G.UnitRace("player")
    return ns.Plain.Text(file), ns.Plain.Text(name)
end

function Rep.RaceFree(races, race)
    if type(races) ~= "table" or type(race) ~= "string" then return nil end
    local free
    for item, list in pairs(races) do
        for _, token in ipairs(type(list) == "table" and list or {}) do
            if token == race then
                free = free or {}
                free[item] = true
            end
        end
    end
    return free
end

function Rep.Color(reaction)
    local bar = _G.FACTION_BAR_COLORS
    local r, g, b = unpack3(type(bar) == "table" and bar[reaction])
    if r then return r, g, b end
    local c = STANDING_FALLBACK[reaction] or STANDING_FALLBACK[4]
    return c[1], c[2], c[3]
end
