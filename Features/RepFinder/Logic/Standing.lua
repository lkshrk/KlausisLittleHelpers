local _, ns = ...

local L = ns.RepFinderLogic or {}
ns.RepFinderLogic = L

L.STANDINGS = {
    { -42000, 1, "Hated" }, { -6000, 2, "Hostile" }, { -3000, 3, "Unfriendly" }, { 0, 4, "Neutral" },
    { 3000, 5, "Friendly" }, { 9000, 6, "Honored" }, { 21000, 7, "Revered" }, { 42000, 8, "Exalted" },
}

local function tierIndex(value)
    value = tonumber(value) or 0
    local index = 1
    for i, standing in ipairs(L.STANDINGS) do
        if value >= standing[1] then index = i end
    end
    return index
end

local function tierLabel(index)
    local standing = L.STANDINGS[index]
    return _G["FACTION_STANDING_LABEL" .. standing[2]] or standing[3]
end

function L.StandingLabel(value)
    return tierLabel(tierIndex(value))
end

function L.Standing(data, start)
    if not data then
        local value = math.max(tonumber(start) or 0, L.STANDINGS[1][1])
        local index = tierIndex(value)
        local floor = L.STANDINGS[index][1]
        local ceil = L.STANDINGS[index + 1] and L.STANDINGS[index + 1][1] or floor
        local out = { label = tierLabel(index), reaction = L.STANDINGS[index][2], value = value, cur = value - floor, max = ceil - floor, start = true, capped = false }
        if out.max <= 0 then out.cur, out.max, out.capped = 1, 1, true end
        return out
    end
    local floor = data.currentReactionThreshold or 0
    local max = (data.nextReactionThreshold or 0) - floor
    local index = data.reaction and L.STANDINGS[data.reaction] and data.reaction or tierIndex(data.currentStanding or 0)
    local out = { label = tierLabel(index), reaction = L.STANDINGS[index][2], value = data.currentStanding, cur = (data.currentStanding or 0) - floor, max = max, start = false, capped = false }
    if max <= 0 then out.capped, out.cur, out.max = true, 1, 1 end
    return out
end

function L.Reaction(st)
    if st and st.reaction then return st.reaction end
    for _, standing in ipairs(L.STANDINGS) do
        if st and (st.label == standing[3] or st.label == _G["FACTION_STANDING_LABEL" .. standing[2]]) then return standing[2] end
    end
    return 4
end

function L.RewardGroups(catalog)
    local groups = {}
    for i = 1, #L.STANDINGS do
        local items = catalog and catalog[i]
        if items and #items > 0 then
            groups[#groups + 1] = { reaction = i, standing = tierLabel(i), items = items }
        end
    end
    return groups
end

function L.NextCatalogReward(catalog, reaction)
    for _, group in ipairs(L.RewardGroups(catalog)) do
        if group.reaction > (reaction or 0) then return group end
    end
end

function L.NextReward(faction, value)
    for i = tierIndex(value) + 1, #L.STANDINGS do
        local name = L.STANDINGS[i][3]
        local items = faction.rewards and faction.rewards[name]
        if items and #items > 0 then return { standing = name, items = items } end
    end
    return nil
end

function L.RewardText(entry)
    if type(entry) == "table" then return entry[1] end
    return entry
end

local function DayKey(d)
    return d.year * 10000 + d.month * 100 + d.day
end

function L.Upcoming(faction, today)
    local up = faction and faction.upcoming
    if not (up and today) or DayKey(today) > DayKey(up.date) then return nil end
    return up.text
end
