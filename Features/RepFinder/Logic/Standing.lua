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

function L.RewardGroupsOf(fm)
    return fm.currency and fm.currency.groups or L.RewardGroups(fm.rewards)
end

function L.RewardCostsOf(fm)
    if fm.currency then return fm.currency.costs end
    return ns.Data.RepRewardCosts and ns.Data.RepRewardCosts[fm.faction.id]
end

function L.NextCatalogReward(catalog, reaction)
    for _, group in ipairs(L.RewardGroups(catalog)) do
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
