addon("Features/Books/Data/Books.lua")
local B = ns.Data.Books
eq(#B.list, 40, "book count")

local zoneCount = 0
for id, z in pairs(B.zones) do
    zoneCount = zoneCount + 1
    ok(z.continent == 1414 or z.continent == 1415, "zone continent " .. id)
    ok(B.continents[z.continent], "continent named " .. id)
end
eq(zoneCount, 31, "zone count")

local seen = { quest = {}, item = {}, object = {} }
local notLive = {}
local noHint = { [81956] = "no independent placement source" }
local usedNoHint = {}
for _, b in ipairs(B.list) do
    for _, key in ipairs({ "quest", "item", "object" }) do
        ok(type(b[key]) == "number", key .. " number " .. b.name)
        ok(not seen[key][b[key]], key .. " unique " .. tostring(b[key]))
        seen[key][b[key]] = true
    end
    ok(#b.spots >= 1, "spot " .. b.name)
    for _, s in ipairs(b.spots) do
        ok(B.zones[s.mapID], "spot map " .. b.name)
        ok(s.x > 0 and s.x < 1 and s.y > 0 and s.y < 1, "spot range " .. b.name)
    end
    if b.path then
        ok(B.zones[b.path.mapID], "path map " .. b.name)
        ok(b.path.x > 0 and b.path.x < 1 and b.path.y > 0 and b.path.y < 1, "path range " .. b.name)
        ok(b.path.name and b.path.name ~= "", "path name " .. b.name)
    end
    if b.notLive then
        notLive[#notLive + 1] = b.quest
    elseif noHint[b.quest] then
        ok(not b.hint, "stale hint allowlist " .. b.quest)
        usedNoHint[b.quest] = true
    else
        ok(b.hint and b.hint ~= "", "hint " .. b.name)
    end
    for _, key in ipairs({ "handIn", "finisher", "npc", "turnIn" }) do
        eq(b[key], nil, "no hand-in field " .. key)
    end
    for _, text in ipairs({ b.name, b.hint or "", b.path and b.path.name or "" }) do
        ok(not text:find("[\128-\255]"), "ascii " .. b.name)
    end
end
for quest in pairs(noHint) do ok(usedNoHint[quest], "allowlist entry used " .. quest) end
table.sort(notLive)
eq(#notLive, 2, "notLive count")
eq(notLive[1], 79953); eq(notLive[2], 81951)

for _, key in ipairs({ "handIn", "finisher", "npc", "turnIn" }) do
    eq(B[key], nil, "no hand-in table " .. key)
end

local expected = {
    { 10, 78150, nil, "Friend of the Library" },
    { 20, 79536, 20, "Greater Friend of the Library" },
    { 25, 82208, 35, "Greater Friend of the Library" },
    { 35, 84394, nil, "Greater Friend of the Library" },
}
eq(#B.milestones, 4, "milestone count")
for i, m in ipairs(B.milestones) do
    eq(m.books, expected[i][1]); eq(m.quest, expected[i][2]); eq(m.level, expected[i][3]); eq(m.name, expected[i][4])
    if i > 1 then ok(m.books > B.milestones[i - 1].books, "milestones ascending") end
end

local rumi = find(B.list, "quest", 79093)
eq(#rumi.spots, 2, "Rumi spots")
eq(rumi.spots[1].mapID, 1432); eq(rumi.spots[1].maybe, nil)
eq(rumi.spots[2].mapID, 1436); eq(rumi.spots[2].maybe, true)

local dreamers = find(B.list, "quest", 78143)
eq(dreamers.path.name, "Cave mouth: Cavern of Mists")
eq(dreamers.path.x, 0.460); eq(dreamers.path.y, 0.365)
eq(find(B.list, "quest", 84396).path.name, "Entrance: Blackrock Mountain")
eq(find(B.list, "quest", 81953).path.x, 0.311)
eq(find(B.list, "quest", 79535).path.name, "Path start")
eq(find(B.list, "quest", 79947).path.y, 0.385)
eq(find(B.list, "quest", 79951).path.x, 0.560)
