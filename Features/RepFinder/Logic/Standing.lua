local _, ns = ...

local L = ns.RepFinderLogic or {}
ns.RepFinderLogic = L

local Rep = ns.Reputation
L.STANDINGS = Rep.STANDINGS
L.StandingLabel = Rep.StandingLabel
L.Standing = Rep.Standing
L.Reaction = Rep.Reaction

function L.RewardGroups(catalog)
    local groups = {}
    for i = 1, #L.STANDINGS do
        local items = catalog and catalog[i]
        if items and #items > 0 then
            groups[#groups + 1] = { reaction = i, standing = Rep.TierLabel(i), items = items }
        end
    end
    return groups
end

L.ANY_STANDING = "Any standing for your race"

function L.RaceGroups(groups, free)
    if not free then return groups end
    local own, from, out = {}, {}, {}
    for _, group in ipairs(groups) do
        local rest = {}
        for _, id in ipairs(group.items) do
            if free[id] then
                own[#own + 1] = id
                from[id] = group.standing
            else
                rest[#rest + 1] = id
            end
        end
        if #rest > 0 then out[#out + 1] = { reaction = group.reaction, standing = group.standing, items = rest } end
    end
    if #own == 0 then return groups end
    table.insert(out, 1, { reaction = 0, standing = L.ANY_STANDING, items = own, race = true, from = from })
    return out
end

function L.RaceLine(raceName, standing)
    return (raceName and (raceName .. " characters") or "Your race") .. " can buy this at any standing; other races need " .. (standing or "the standing") .. "."
end

function L.RewardGroupsOf(fm)
    if fm.currency then return fm.currency.groups end
    return L.RaceGroups(L.RewardGroups(fm.rewards), fm.raceFree)
end

function L.RewardCostsOf(fm)
    if fm.currency then return fm.currency.costs end
    return ns.Data.RepRewardCosts and ns.Data.RepRewardCosts[fm.faction.id]
end

function L.RewardItemIds(fm, into)
    local ids = into or {}
    local costs = L.RewardCostsOf(fm)
    for _, group in ipairs(L.RewardGroupsOf(fm) or {}) do
        for _, item in ipairs(group.items) do
            ids[item] = true
            for _, cost in ipairs(costs and costs[item] or {}) do
                if cost.kind == "item" then ids[cost.id] = true end
            end
        end
    end
    return ids
end

function L.NextCatalogReward(catalog, reaction, free)
    for _, group in ipairs(L.RaceGroups(L.RewardGroups(catalog), free)) do
        if group.reaction > (reaction or 0) then return group end
    end
end

local function DayKey(d)
    return d.year * 10000 + d.month * 100 + d.day
end

function L.Upcoming(faction, today)
    local up = faction and faction.upcoming
    if not (up and today) or DayKey(today) > DayKey(up.date) then return nil end
    return up.text
end
