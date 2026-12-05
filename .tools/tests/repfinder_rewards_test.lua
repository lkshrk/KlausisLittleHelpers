addon("Features/RepFinder/Data/Rewards.lua")
local rewards = ns.Data.RepRewards
local prices = ns.Data.RepRewardCosts
for id, amount in pairs({ [274415] = 5, [262801] = 15, [254134] = 10, [274424] = 10, [274417] = 10, [274418] = 10, [274419] = 20, [274420] = 20, [268873] = 25, [13517] = 10 }) do
    local component = prices and prices[2747] and prices[2747][id] and prices[2747][id][1]
    ok(component and component.kind == "item" and component.id == 263439 and component.amount == amount, "verified bead cost " .. id)
end
ok(not (prices and prices[2765] and prices[2765][274379]), "unknown price remains absent")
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
    [2799] = { { 271903, 5, 69357 }, { 271928, 7, 301416 }, { 271940, 8, 151569 } },
    [2798] = { { 272061, 5, 70578 }, { 272089, 7, 33420 }, { 272095, 8, 141647 } },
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
    [2765] = { [7] = { 274379 }, [8] = { 274025 } },
    [2747] = { [5] = { 274415 }, [6] = { 262801, 254134, 274424 }, [7] = { 274417, 274418, 274419, 274420 }, [8] = { 268873, 13517 } },
    [2819] = { [5] = { 275968, 275969, 275970, 275971 }, [6] = { 275972, 275973, 275974, 275975, 277153, 277519 }, [7] = { 275976, 275977, 275979, 275980 }, [8] = { 275981, 275982, 275983, 275984 } },
    [2799] = { [5] = { 271905, 271904 }, [6] = { 271916, 271920, 271911, 271922 }, [7] = { 271930, 271938, 271934, 271926 }, [8] = { 271941, 271949, 271951, 271946, 271954, 271956, 271957, 271955, 272957, 271953, 271959, 276504 } },
    [2798] = { [5] = { 272059, 272062 }, [6] = { 272078, 272071, 272075, 272067 }, [7] = { 272086, 272082, 272094, 272090 }, [8] = { 272096, 272100, 272102, 272098, 272106, 272107, 272105, 272958, 272103, 272104, 272108, 276502 } },
    [576] = { [5] = { 22392, 20253, 20254, 13484 }, [6] = { 19445, 19202, 19326, 19215 }, [7] = { 228982, 19204, 19218, 19327, 251470, 251469 }, [8] = { 21326 } },
    [529] = { [5] = { 13724 }, [6] = { 19446, 19216, 19442, 19328, 19203, 13482, 22014, 227813 }, [7] = { 19447, 19217, 13810, 13813, 19329, 12698, 19205, 22704 }, [8] = { 22703 } },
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
