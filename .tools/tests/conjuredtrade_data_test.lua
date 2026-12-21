addon("Core/Core.lua")
addon("Features/ConjuredTrade/ConjuredTradeData.lua")
local D = ns.ConjuredTradeData
ok(D ~= nil, "data loaded")

eq(#D.WARLOCK.healthstone.ranks, 5)
eq(#D.MAGE.water.ranks, 7)
eq(#D.MAGE.food.ranks, 7)

local function Id(n) return type(n) == "number" and n > 0 and n == math.floor(n) end

local ORDER = {
    { "WARLOCK", "healthstone" },
    { "MAGE", "water" },
    { "MAGE", "food" },
}

local seenItem, seenSpell = {}, {}
for _, key in ipairs(ORDER) do
    local class, kind = key[1], key[2]
    for i, rank in ipairs(D[class][kind].ranks) do
        local where = class .. "." .. kind .. "." .. i
        ok(Id(rank.spell), where .. " spell id")
        ok(not seenSpell[rank.spell], where .. " spell " .. tostring(rank.spell) .. " is unique")
        seenSpell[rank.spell] = true
        ok(#rank.items >= 1, where .. " has items")
        for _, item in ipairs(rank.items) do
            ok(Id(item), where .. " item id")
            ok(not seenItem[item], where .. " item " .. tostring(item) .. " is unique")
            seenItem[item] = true
        end
    end
end

local function Top(class, kind)
    local r = D[class][kind].ranks
    return r[#r]
end

local hs = Top("WARLOCK", "healthstone")
eq(hs.spell, 11730)
local has = false
for _, item in ipairs(hs.items) do if item == 9421 then has = true end end
ok(has, "top healthstone rank includes 9421")
eq(Top("MAGE", "water").spell, 10140); eq(Top("MAGE", "water").items[1], 8079)
eq(Top("MAGE", "food").spell, 28612); eq(Top("MAGE", "food").items[1], 22895)
