addon("Features/CraftDemand/Data/Recipes.lua")
local R = ns.Data.Recipes

local PROFESSIONS = { [171] = "Alchemy", [164] = "Blacksmithing", [185] = "Cooking", [333] = "Enchanting", [202] = "Engineering",
    [129] = "First Aid", [165] = "Leatherworking", [186] = "Mining", [197] = "Tailoring" }
local count = 0
for id, name in pairs(R.professions) do
    count = count + 1
    eq(name, PROFESSIONS[id], "profession " .. id)
end
eq(count, 9)

local function Whole(v)
    return type(v) == "number" and v > 0 and v == math.floor(v)
end

ok(#R.list > 1500, "the client's recipe table")
local seen, bySpell, perProfession, bad = {}, {}, {}, {}
local last, taught = 0, 0
for i, row in ipairs(R.list) do
    local spell, profession, item, quantity, name, reagents, cooldown = row[1], row[2], row[3], row[4], row[5], row[6], row[7]
    local teach = row.teach
    local fine = Whole(spell) and R.professions[profession] ~= nil and Whole(item) and Whole(quantity) and type(name) == "string"
        and name ~= "" and type(reagents) == "table" and #reagents >= 2 and #reagents % 2 == 0 and (cooldown == nil or (Whole(cooldown) and cooldown >= 3600))
        and #row <= 7 and (teach == nil or (type(teach) == "table" and #teach >= 1))
    for k, v in ipairs(fine and teach or {}) do fine = fine and Whole(v) and (k == 1 or v > teach[k - 1]) end
    if teach then taught = taught + 1 end
    for _, v in ipairs(fine and reagents or {}) do fine = fine and Whole(v) end
    if not fine or seen[spell] or spell <= last then bad[#bad + 1] = i end
    seen[spell], bySpell[spell], last = true, row, spell or last
    perProfession[profession] = (perProfession[profession] or 0) + 1
end
eq(#bad, 0, "malformed, duplicate or unsorted rows: " .. table.concat(bad, ", ", 1, math.min(#bad, 10)))
for id, name in pairs(PROFESSIONS) do ok((perProfession[id] or 0) > 0, name .. " has recipes") end

local moon = bySpell[18560]
eq(moon[2], 197); eq(moon[3], 14342); eq(moon[4], 1); eq(moon[5], "Mooncloth"); eq(table.concat(moon[6], ","), "14256,2", "2 Felcloth")
eq(moon[7], 342000, "a 95 hour cooldown, in seconds"); eq(table.concat(moon.teach, ","), "14526", "Pattern: Mooncloth")
local shells = bySpell[19800]
eq(shells[2], 202); eq(shells[3], 15997); eq(shells[4], 200, "one craft makes 200"); eq(table.concat(shells[6], ","), "12359,2,15992,1")
eq(shells[7], nil)
local potion = bySpell[2329]
eq(potion[2], 171); eq(potion[3], 2454, "Elixir of Lion's Strength"); eq(potion[7], nil); eq(potion.teach, nil, "taught by a trainer")
ok(taught > 1500 and taught < #R.list, "most recipes have a teaching item, trainer recipes have none")
eq(table.concat(shells.teach, ","), "16051", "a teaching item without a cooldown")
eq(table.concat(bySpell[12716].teach, ","), "221337", "an item whose use spell teaches the recipe")
eq(table.concat(bySpell[1225762].teach, ","), "238649,239021,250398", "several teaching items, lowest id first")
eq(bySpell[11479][7], 3600, "a transmute with an hour's cooldown")
eq(bySpell[17187].group, 310, "Transmute: Arcanite's cooldown category"); eq(bySpell[17560].group, bySpell[17187].group, "which the other transmutes share")
eq(moon.group, nil, "Mooncloth has a cooldown of its own")
for _, row in ipairs(R.list) do
    if row.group ~= nil then ok(Whole(row.group) and row.group > 0 and row[7] ~= nil, "a category only on a cooldown recipe: " .. row[5]) end
end

local indexed = 0
for item, list in pairs(R.byItem) do
    for _, index in ipairs(list) do
        indexed = indexed + 1
        if R.list[index][3] ~= item then bad[#bad + 1] = item end
    end
end
eq(indexed, #R.list, "every recipe is indexed by its output item once"); eq(#bad, 0)
eq(R.list[R.byItem[14342][1]][1], 18560)
local several = 0
for _, list in pairs(R.byItem) do
    if #list > 1 then several = several + 1 end
end
ok(several > 0, "an item with several recipes keeps all")

local rated, common = 0, 0
for _, row in ipairs(R.list) do
    local q = row.q
    if q == nil then
        common = common + 1
    else
        rated = rated + 1
        ok(q == math.floor(q) and q >= 0 and q <= 7 and q ~= 1, "quality of " .. row[1] .. ": " .. tostring(q))
    end
end
ok(rated > 1000 and common > 500, "common items and items without client data carry no quality")
eq(bySpell[22967].q, 5, "Smelt Elementium makes a legendary bar"); eq(bySpell[2329].q, nil, "a common elixir")

local bound = 0
for _, row in ipairs(R.list) do
    if row.bop ~= nil then
        bound = bound + 1
        eq(row.bop, true, "bop is only ever true: " .. row[1])
    end
end
eq(bound, 386, "bop rows")
eq(bySpell[8770].bop, true, "Robe of Power binds when picked up"); eq(bySpell[7421].bop, true, "and Runed Copper Rod")
local used = {}
for _, row in ipairs(R.list) do
    for i = 1, #row[6], 2 do used[row[6][i]] = true end
end
local farmed = 0
for item, flag in pairs(R.bound) do
    farmed = farmed + 1
    eq(flag, true); ok(used[item], "a bound material is a reagent: " .. item)
end
eq(farmed, 17, "bound materials"); eq(R.bound[12662], true, "Demonic Rune binds when picked up")
eq(R.bound[14256], nil, "Felcloth can be sold"); eq(R.bound[14341], nil, "and Rune Thread")
eq(moon.bop, nil, "Mooncloth does not bind"); eq(bySpell[18406].bop, nil, "Runecloth Robe binds when equipped")
