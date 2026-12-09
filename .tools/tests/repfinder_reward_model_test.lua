addon("Core/Reputation.lua"); addon("Features/RepFinder/Logic/Standing.lua")
local L = ns.RepFinderLogic
local catalog = { [8] = { 12 }, [5] = { 10 }, [7] = { 11 } }
local groups = L.RewardGroups(catalog)
eq(#groups, 3, "all populated standing groups")
eq(groups[1].reaction, 5, "groups sorted by numeric standing")
eq(groups[3].reaction, 8, "highest standing last")
eq(L.NextCatalogReward(catalog, 5).reaction, 7, "next reward skips current standing")
eq(L.NextCatalogReward(catalog, 8), nil, "no next reward at exalted")
eq(#L.RewardGroups(nil), 0, "missing catalog is empty")
