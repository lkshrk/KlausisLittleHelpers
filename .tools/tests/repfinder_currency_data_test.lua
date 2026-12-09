addon("Features/RepFinder/Data/Factions.lua")
addon("Features/RepFinder/Data/Currencies.lua")
local C = ns.Data.RepCurrencies
ok(type(C) == "table", "currency entries exist")
eq(#C, 1, "one currency entry")
local real = C[1]
eq(real.id, -3469, "an id no faction can have")
eq(real.currency, 3469, "Tarnished Undermine Real")
eq(real.group, "currencies")
eq(real.noQuests, true)
eq(real.name, "Tarnished Undermine Real")
eq(real.home, "Booty Bay, Stranglethorn Vale")
ok(type(real.icon) == "string" and real.icon ~= "", "an icon")
ok(type(real.note) == "string" and real.note ~= "", "how it is earned")
for _, f in ipairs(ns.Data.RepFactions) do ok(f.id ~= real.id, "no faction shares the id") end

eq(#real.vendors, 1, "one vendor")
local v = real.vendors[1]
eq(v.npc, 227853); eq(v.name, "Pix Xizzix"); eq(v.mapID, 1434); eq(v.x, 0.285); eq(v.y, 0.758); eq(v.zone, "Stranglethorn Vale")
eq(v.side, nil, "both sides")

-- items.tsv: ForeverDB.net build 1.60.1.71309, vendor 227853
local expected = {
    [272151] = 5, [272393] = 100, [272394] = 100, [272395] = 100, [272396] = 100, [272397] = 100, [272398] = 100, [272399] = 100,
    [272401] = 100, [272402] = 100, [272403] = 100, [272404] = 100, [272405] = 100, [272406] = 75, [272407] = 75, [272408] = 75,
    [272409] = 75, [272410] = 100, [272411] = 75, [272413] = 75, [272414] = 75, [272415] = 75, [272427] = 50, [272428] = 50,
    [272429] = 50, [272430] = 50, [272431] = 50, [272432] = 50, [272433] = 50, [272434] = 50, [272435] = 50, [272436] = 50,
    [272437] = 125, [272438] = 125, [272439] = 125, [272440] = 125,
}
local groupOf = {}
for _, id in ipairs({ 272437, 272438, 272439, 272440 }) do groupOf[id] = "Trinkets" end
for _, id in ipairs({ 272393, 272394, 272395, 272396, 272397, 272398, 272399, 272401, 272402, 272403, 272404, 272405, 272410 }) do groupOf[id] = "Belts" end
for _, id in ipairs({ 272406, 272407, 272408, 272409, 272411, 272413, 272414, 272415 }) do groupOf[id] = "Rings and cloaks" end
for id = 272427, 272436 do groupOf[id] = "Relics" end
groupOf[272151] = "Other"
local groupNames = { "Trinkets", "Belts", "Rings and cloaks", "Relics", "Other" }
local groupSizes = { 4, 13, 8, 10, 1 }
eq(#real.rewards, #groupNames, "five reward groups")
local seen, count = {}, 0
for i, group in ipairs(real.rewards) do
    eq(group.name, groupNames[i], "group order " .. i)
    eq(#group.items, groupSizes[i], "group size " .. groupNames[i])
    for _, item in ipairs(group.items) do
        local id, amount = item[1], item[2]
        ok(expected[id] ~= nil, "item from the vendor list " .. tostring(id))
        ok(not seen[id], "item in exactly one group " .. tostring(id))
        seen[id] = true
        count = count + 1
        ok(type(amount) == "number" and amount > 0, "a positive Real amount " .. tostring(id))
        eq(amount, expected[id], "Real price of " .. tostring(id))
        eq(group.name, groupOf[id], "group of " .. tostring(id))
    end
end
eq(count, 36, "every vendor item listed")
