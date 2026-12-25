addon("Features/RepFinder/Data/Rewards.lua")
local rewards = ns.Data.RepRewards
local prices = ns.Data.RepRewardCosts
for id, amount in pairs({ [274415] = 5, [262801] = 15, [254134] = 10, [274424] = 10, [274417] = 10, [274418] = 10, [274419] = 20, [274420] = 20, [268873] = 25, [13517] = 10 }) do
    local component = prices and prices[2747] and prices[2747][id] and prices[2747][id][1]
    ok(component and component.kind == "item" and component.id == 263439 and component.amount == amount, "verified bead cost " .. id)
end
for id, amount in pairs({ [274379] = 100000, [274025] = 250000 }) do
    local cost = prices[2765] and prices[2765][id]
    ok(cost and #cost == 1 and cost[1].kind == "money" and cost[1].amount == amount and cost[1].base == nil, "Guardians ForeverDB price " .. id)
end
for id = 275586, 275597 do
    local cost = prices[609] and prices[609][id]
    ok(cost and #cost == 1 and cost[1].kind == "money" and cost[1].amount == 75000 and cost[1].base == nil, "ForeverDB vendor price " .. id)
end
ok(prices[609][275580][1].base == nil, "an observed price is not a base price")
local signet = prices[2819] and prices[2819][275968]
ok(signet and #signet == 2 and signet[1].kind == "item" and signet[1].id == 12655 and signet[1].amount == 8 and signet[2].id == 12800, "signet item cost from ForeverDB")
for _, key in ipairs({ { 576, 21326 }, { 529, 12698 }, { 2586, 280449 } }) do
    ok(not (prices[key[1]] and prices[key[1]][key[2]]), "no vendor evidence, no price " .. key[2])
end
for id, amount in pairs({ [13724] = 6000, [13482] = 15000, [19216] = 22000, [19328] = 22000, [19442] = 100000, [19205] = 40000, [19217] = 40000, [19329] = 40000, [13810] = 6000, [13813] = 6000 }) do
    local components = prices and prices[529] and prices[529][id]
    local component = components and components[1]
    ok(component and component.kind == "money" and component.amount == amount, "Classic price " .. id)
    eq(components and components.quantity, (id == 13724 or id == 13810 or id == 13813) and 5 or nil, "purchase quantity " .. id)
end
for faction, expectedCosts in pairs({
    [576] = { [22392] = 25000, [20253] = 16000, [20254] = 20000, [13484] = 15000, [19445] = 30000, [19202] = 22000, [19326] = 22000, [19215] = 22000, [19204] = 40000, [19218] = 40000, [19327] = 40000, [251470] = 100000, [251469] = 100000 },
    [529] = { [19203] = 22000, [19446] = 30000, [19447] = 60000 },
}) do
    for id, amount in pairs(expectedCosts) do
        local cost = prices[faction] and prices[faction][id]
        ok(cost and cost[1].kind == "money" and cost[1].amount == amount, "Forever vendor price " .. id)
    end
end
ok(type(rewards) == "table", "bundled reputation rewards exist")
if not rewards then return end

for faction, cases in pairs({
    [2799] = { { 271903, 5, 69357 }, { 271908, 6, 120578 }, { 271940, 8, 151569 } },
    [2798] = { { 272061, 5, 70578 }, { 272064, 6, 113345 }, { 272095, 8, 141647 } },
}) do
    for _, case in ipairs(cases) do
        local found = false
        for _, id in ipairs(rewards[faction][case[2]]) do if id == case[1] then found = true end end
        ok(found, "vendor variant " .. case[1])
        local cost = prices[faction] and prices[faction][case[1]]
        ok(cost and cost[1].kind == "money" and cost[1].amount == case[3], "vendor base price " .. case[1])
    end
    ok(not (prices[faction] and prices[faction][faction == 2799 and 276504 or 276502]), "quest tabard has no vendor price")
end
local expected = {
    [2765] = { [5] = { 274389, 274390, 274391, 274392, 274395, 274400 }, [7] = { 274379 }, [8] = { 274025 } },
    [2747] = { [5] = { 274415 }, [6] = { 262801, 254134, 274424 }, [7] = { 274417, 274418, 274419, 274420 }, [8] = { 268873, 13517 } },
    [2819] = { [5] = { 275968, 275969, 275970, 275971 }, [6] = { 275972, 275973, 275974, 275975, 277153, 277519 }, [7] = { 275976, 275977, 275979, 275980 }, [8] = { 275981, 275982, 275983, 275984 } },
    [2799] = { [5] = { 271905, 271904 }, [6] = { 271916, 271920, 271911 }, [8] = { 271941, 271946, 271955, 276504 } },
    [2798] = { [5] = { 272059, 272062 }, [6] = { 272071, 272075, 272067 }, [8] = { 272096, 272098, 272105, 276502 } },
    [576] = { [5] = { 22392, 20253, 20254, 13484 }, [6] = { 19445, 19202, 19326, 19215 }, [7] = { 19204, 19218, 19327, 251470, 251469 }, [8] = { 21326 } },
    [529] = { [5] = { 13724 }, [6] = { 19446, 19216, 19442, 19328, 19203, 13482, 22014 }, [7] = { 19447, 19217, 13810, 13813, 19329, 12698, 19205 } },
}
for faction, standings in pairs(expected) do
    for standing, items in pairs(standings) do
        for _, item in ipairs(items) do
            local found = false
            for _, actual in ipairs((rewards[faction] or {})[standing] or {}) do
                if actual == item then found = true end
            end
            ok(found, "expected reward " .. item .. " for faction " .. faction .. " standing " .. standing)
        end
    end
end
for faction, standings in pairs(rewards) do
    ok(type(faction) == "number" and faction > 0, "numeric faction ID")
    local seen = {}
    for standing, items in pairs(standings) do
        ok(type(standing) == "number" and standing >= 1 and standing <= 8 and standing % 1 == 0, "valid standing")
        ok(#items > 0, "standing has rewards")
        for _, item in ipairs(items) do
            ok(type(item) == "number" and item > 0 and item % 1 == 0, "valid item ID")
            ok(not seen[item], "item appears only once per faction")
            seen[item] = true
        end
    end
end
local brazier = prices[529] and prices[529][22014]
ok(brazier and brazier[1].kind == "money" and brazier[1].amount == 1333333 and brazier.quantity == 1,
    "Hallowed Brazier has its undiscounted Forever vendor price")
local function HasReward(faction, standing, item)
    for _, id in ipairs((rewards[faction] or {})[standing] or {}) do
        if id == item then return true end
    end
    return false
end
for _, case in ipairs({
    { 2827, 276200, 5, "money", nil, 27439 }, { 2827, 276199, 7, "money", nil, 100000 },
    { 2787, 276976, 5, "money", nil, 100000 },
    { 2740, 276984, 5, "money", nil, 100000 }, { 2740, 285327, 8, "money", nil, 250000 },
    { 2758, 276929, 5, "money", nil, 950 }, { 2758, 276928, 6, "money", nil, 1250 },
    { 2758, 280347, 7, "money", nil, 5000 }, { 2758, 280363, 8, "money", nil, 2846 },
    { 2586, 262902, 5, "currency", 3402, 15 }, { 2586, 270888, 6, "currency", 3402, 1200 },
    { 2586, 250364, 6, "currency", 3402, 180 }, { 2586, 284664, 7, "currency", 3402, 1500 },
    { 2586, 262765, 8, "currency", 3402, 200 }, { 2586, 262766, 8, "currency", 3402, 6000 },
    { 2587, 262896, 6, "currency", 3402, 15 }, { 2587, 270887, 6, "currency", 3402, 1200 },
    { 2587, 264221, 6, "currency", 3402, 270 }, { 2587, 262764, 8, "currency", 3402, 200 },
}) do
    local faction, item, standing, kind, id, amount = case[1], case[2], case[3], case[4], case[5], case[6]
    ok(HasReward(faction, standing, item), "wave 1 reward " .. item .. " for faction " .. faction .. " standing " .. standing)
    local cost = prices[faction] and prices[faction][item]
    local part = cost and cost[1]
    ok(part and #cost == 1 and part.kind == kind and part.id == id and part.amount == amount, "wave 1 cost " .. item)
end
ok(HasReward(2586, 8, 280449) and not (prices[2586] and prices[2586][280449]), "Skyborne Tabard has no known seller or price")
ok(not HasReward(2587, 8, 280449), "Skyborne Tabard is an Azeroth Commerce Authority reward only")
eq(#rewards[2586][6], 100, "Azeroth Commerce Authority Honored rewards")
eq(#rewards[2587][6], 100, "Durotar Supply and Logistics Honored rewards")
eq(#rewards[2758][5] + #rewards[2758][6], 48, "Nightclaw Druids recipes")
for _, faction in ipairs({ 2778, 2779, 2826, 2782, 2641, 630 }) do
    ok(rewards[faction] == nil and prices[faction] == nil, "no sourced rewards for faction " .. faction)
end
for _, case in ipairs({
    { 609, 275580, 5, 75000 }, { 609, 275599, 6, 75000 }, { 609, 275586, 5, 75000 }, { 609, 275597, 6, 75000 },
    { 609, 20733, 6, 100000 },
}) do
    local faction, item, standing, amount = case[1], case[2], case[3], case[4]
    ok(HasReward(faction, standing, item), "wave 2 reward " .. item .. " for faction " .. faction .. " standing " .. standing)
    local cost = prices[faction] and prices[faction][item]
    if amount then
        ok(cost and #cost == 1 and cost[1].kind == "money" and cost[1].amount == amount, "wave 2 cost " .. item)
    else
        ok(cost == nil, "wave 2 unknown cost stays absent " .. item)
    end
end
for _, item in ipairs({ 20382, 20506, 22209, 22766 }) do
    for standing = 1, 8 do ok(not HasReward(609, standing, item), "Cenarion Circle item not in Forever " .. item) end
end
for _, key in ipairs({ { 609, 22310 }, { 609, 22772 }, { 609, 22773 }, { 609, 22312 }, { 609, 22683 }, { 609, 22774 }, { 529, 22704 }, { 529, 22703 }, { 576, 228982 } }) do
    for standing = 1, 8 do ok(not HasReward(key[1], standing, key[2]), "reward not obtainable in Forever left out " .. key[2]) end
    ok(not (prices[key[1]] and prices[key[1]][key[2]]), "and has no cost " .. key[2])
end
ok(rewards[529][8] == nil, "Argent Dawn has no Exalted reward left")
local sources = ns.Data.RepRewardSources
ok(type(sources) == "table", "reward acquisition table exists")
for _, case in ipairs({
    { 2819, 275968, 97235, "A Ring of Gems" }, { 2819, 275969, 97235, "A Ring of Gems" }, { 2819, 275970, 97235, "A Ring of Gems" },
    { 2819, 275971, 97235, "A Ring of Gems" }, { 2819, 277519, 97266, "First One's Free" }, { 2798, 276502, 98916, "Take Full Control" },
    { 2799, 276504, 98917, "Darkspear Island Domination" }, { 576, 21326, 8481, "The Root of All Evil" },
}) do
    local source = sources[case[1]] and sources[case[1]][case[2]]
    ok(source and source.kind == "quest" and source.quest == case[3] and source.name == case[4], "quest reward " .. case[2])
end
for item, quest in pairs({ [274389] = 96414, [274390] = 96414, [274391] = 96422, [274392] = 96422, [274395] = 96422, [274400] = 96422 }) do
    local source = sources[2765][item]
    eq(source.kind, "quest"); eq(source.quest, quest); eq(source.name, quest == 96414 and "Choice Ammunition" or "Dust to Dust")
    eq(source.profession.id, quest == 96414 and 202 or 333); eq(source.profession.name, quest == 96414 and "Engineering" or "Enchanting")
    eq(source.giver.npc, 264797); eq(source.giver.name, "Aisarra Nightmeadow"); eq(source.giver.mapID, 2482)
    eq(source.giver.x, 0.710); eq(source.giver.y, 0.512); eq(source.giver.zone, "Mount Hyjal")
end
local drop = sources[529] and sources[529][12698]
ok(drop and drop.kind == "drop" and drop.quest == nil, "Dawnbringer Shoulders is a world drop")
for faction, items in pairs(sources) do
    for item in pairs(items) do
        local listed = false
        for _, ids in pairs(rewards[faction] or {}) do
            for _, id in ipairs(ids) do if id == item then listed = true end end
        end
        ok(listed, "acquisition entry " .. item .. " is a catalog reward")
    end
end
for _, item in ipairs({ 22219, 22221, 229897 }) do
    for standing = 1, 8 do ok(not HasReward(609, standing, item), "Cenarion Circle item without a live seller left out " .. item) end
end
for _, faction in ipairs({ 910, 270, 59, 471, 93, 92, 349, 87, 589, 749, 909 }) do
    ok(next(rewards[faction] or {}) == nil and next(prices[faction] or {}) == nil, "no known rewards for faction " .. faction)
end

local MOUNTS = {
    [72] = { "Human", { 2414, 5655, 5656 }, { 18776, 18777, 18778 } },
    [47] = { "Dwarf", { 5864, 5872, 5873 }, { 18785, 18786, 18787 } },
    [54] = { "Gnome", { 8563, 8595, 13321, 13322 }, { 18772, 18773, 18774 } },
    [69] = { "NightElf", { 8629, 8631, 8632, 274706 }, { 18766, 18767, 18902 } },
    [76] = { "Orc", { 1041, 1132, 5665, 5668 }, { 18796, 18797, 18798 } },
    [81] = { "Tauren", { 15277, 15290, 275993 }, { 18793, 18794, 18795 } },
    [68] = { "Scourge", { 13331, 13332, 13333, 276063 }, { 13334, 18791, 274799 } },
    [530] = { "Troll", { 8588, 8591, 8592 }, { 18788, 18789, 18790 } },
}
local races = ns.Data.RepRewardRaces
ok(type(races) == "table", "the catalog carries race exemptions")
local raceItems = 0
for faction, byItem in pairs(races) do
    ok(MOUNTS[faction] ~= nil, "race exemptions only on the city mount factions: " .. faction)
    for item, list in pairs(byItem) do
        raceItems = raceItems + 1
        local inCatalog = false
        for _, items in pairs(rewards[faction] or {}) do
            for _, id in ipairs(items) do if id == item then inCatalog = true end end
        end
        ok(inCatalog, "race item " .. item .. " is a catalog reward of " .. faction)
        eq(#list, 1); eq(list[1], MOUNTS[faction][1], "race of " .. item)
    end
end
eq(raceItems, 52, "every city mount has its race")
for faction, case in pairs(MOUNTS) do
    local exalted, set = rewards[faction] and rewards[faction][8] or {}, {}
    for _, id in ipairs(exalted) do set[id] = true end
    eq(#exalted, #case[2] + #case[3], "only the mounts at Exalted for " .. faction)
    for tier, amount in pairs({ [2] = 200000, [3] = 2000000 }) do
        for _, id in ipairs(case[tier]) do
            ok(set[id], "mount " .. id .. " at Exalted with " .. faction)
            local cost = prices[faction] and prices[faction][id]
            ok(cost and #cost == 1 and cost[1].kind == "money" and cost[1].amount == amount and cost[1].base == nil and cost.quantity == 1, "mount price " .. id)
        end
    end
    for standing = 1, 7 do ok(not (rewards[faction] and rewards[faction][standing]), "no other standing for " .. faction) end
end
ok(not (races[72] and races[72][2411]), "Black Stallion 2411 is left out: no seller seen in Forever")
