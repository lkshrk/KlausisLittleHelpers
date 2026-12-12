addon("Data/Writs.lua"); addon("Data/WaylaidCrates.lua"); addon("Features/WritCrate/WritCrateSearch.lua"); addon("Features/WritCrate/WritCrateState.lua")
local base = { data = ns.Data, prices = { [264089] = 2000, [10498] = 2398 }, owned = {}, done = {}, faction = "A" }
local c = ns.WritState.BuildCandidates(base)
local g = find(c.writs, "ref", nil, function(x) return x.ref.questID == 94289 end)
eq(g.cost, 4398); eq(g.zone, "Tanaris")
ok(#c.unpriced > 0, "unpriced writs listed, not priced at 0")
base.done[94289] = true; c = ns.WritState.BuildCandidates(base)
ok(not has(c.writs, "ref", nil, function(x) return x.ref.questID == 94289 end), "a done writ is not offered again"); eq(c.done, 1)
base.done = {}; base.owned[10498] = 1; c = ns.WritState.BuildCandidates(base)
eq(find(c.writs, "ref", nil, function(x) return x.ref.questID == 94289 end).cost, 4398, "an owned item still costs its AH price")
local hordeOnly; for _, row in ipairs(ns.Data.Writs) do if row.friendly == "H" then hordeOnly = row break end end
if hordeOnly then
    base.prices[hordeOnly.writID] = 100; base.prices[hordeOnly.itemID] = 100
    c = ns.WritState.BuildCandidates(base)
    ok(not has(c.writs, "ref", nil, function(x) return x.ref.questID == hordeOnly.questID end), "hostile turn-in dropped")
end

local crate = ns.Data.WaylaidCrates[1]
local b1, b2 = crate.bundles[1], crate.bundles[2]
local cp = { data = ns.Data, prices = { [b1.itemID] = 10, [b2.itemID] = 5 }, owned = {}, done = {}, faction = "A" }
c = ns.WritState.BuildCandidates(cp)
ok(not has(c.crates, "ref", nil, function(x) return x.ref == crate end), "crate without owned or buy price skipped")
cp.prices[crate.itemID] = 700
c = ns.WritState.BuildCandidates(cp)
local cc = find(c.crates, "ref", nil, function(x) return x.ref == crate end)
eq(cc.fillBundle, b2); eq(cc.fillCost, 5 * b2.count); eq(cc.buyCost, 700); eq(cc.owned, 0)
eq(cc.favor, crate.favor); eq(cc.confirmed, crate.confirmed)
cp.prices[crate.itemID] = nil; cp.owned[crate.itemID] = 3
c = ns.WritState.BuildCandidates(cp)
cc = find(c.crates, "ref", nil, function(x) return x.ref == crate end)
eq(cc.owned, 3); eq(cc.buyCost, nil)
cp.prices = {}
c = ns.WritState.BuildCandidates(cp)
ok(not has(c.crates, "ref", nil, function(x) return x.ref == crate end), "crate with no priced bundle dropped")
ok(has(c.unpriced, nil, nil, function(n) return n == crate.name end), "unpriced crate listed")

base.owned = {}; base.onQuest = { [94289] = true }; c = ns.WritState.BuildCandidates(base)
eq(find(c.writs, "ref", nil, function(x) return x.ref.questID == 94289 end).cost, 2398, "accepted writ costs nothing")
base.prices[264089] = nil; c = ns.WritState.BuildCandidates(base)
ok(has(c.writs, "ref", nil, function(x) return x.ref.questID == 94289 end), "accepted writ needs no writ price")
base.onQuest = nil; base.prices[264089] = 2000

local multi = { Writs = { { questID = 1, writID = 10, itemID = 11, name = "X", item = "X", qty = 3, rep = 125 } }, WaylaidCrates = {} }
local mb = { data = multi, prices = { [10] = 5, [11] = 100 }, owned = { [11] = 2 }, done = {} }
eq(ns.WritState.BuildCandidates(mb).writs[1].cost, 305, "partly owned items count at full value")
mb.owned[11] = 3; eq(ns.WritState.BuildCandidates(mb).writs[1].cost, 305, "fully owned items too")
mb.prices[11] = nil; eq(ns.WritState.BuildCandidates(mb).writs[1].cost, 5, "owned but unpriced item is free, not unplannable")
mb.owned[11] = 2; ok(not ns.WritState.BuildCandidates(mb).writs[1], "short and unpriced is unpriced")
mb.prices[11] = 100
mb.owned[11] = 0; eq(ns.WritState.BuildCandidates(mb).writs[1].cost, 305)

local W = ns.WritState
local bags, bank = W.ContainerIDs({ Enum = { BagIndex = { Backpack = 0, ReagentBag = 5, CharacterBankTab_1 = 6,
    CharacterBankTab_2 = 7, CharacterBankTab_3 = 8, AccountBankTab_1 = 15 } }, NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5, NUM_BAG_SLOTS = 4 })
eq(#bags, 6); eq(bags[1], 0); eq(bags[6], 5)
eq(#bank, 3); eq(bank[1], 6); eq(bank[3], 8)
bags, bank = W.ContainerIDs({})
eq(#bags, 5); eq(bags[5], 4); eq(#bank, 0)
bags, bank = W.ContainerIDs({ Enum = { BagIndex = { Backpack = 0, Bank = -1, CharacterBankTab_1 = 6 } } })
eq(#bags, 5); eq(#bank, 2); eq(bank[1], -1); eq(bank[2], 6)

base.level = 9; c = ns.WritState.BuildCandidates(base)
eq(#c.writs, 0, "below level 10 no writs"); eq(c.lowLevel, true)
base.level = 10; c = ns.WritState.BuildCandidates(base)
ok(not has(c.writs, "ref", nil, function(x) return x.ref.questID == 94289 end), "an expert writ needs level 20")
eq(c.lowLevel, nil); eq(c.needLevel, 20)
base.level = 20; c = ns.WritState.BuildCandidates(base)
ok(has(c.writs, "ref", nil, function(x) return x.ref.questID == 94289 end), "level 20 gets expert writs"); eq(c.needLevel, 35)
base.level = nil; c = ns.WritState.BuildCandidates(base)
ok(#c.writs > 0, "unknown level does not block writs")

local tiers = { WaylaidCrates = {}, Writs = {
    { questID = 1, writID = 10, itemID = 11, name = "J", tier = "journeyman", rep = 175 },
    { questID = 2, writID = 20, itemID = 21, name = "E", tier = "expert", rep = 225 },
    { questID = 3, writID = 30, itemID = 31, name = "A", tier = "artisan", rep = 300 },
    { questID = 4, writID = 40, itemID = 41, name = "A unpriced", tier = "artisan", rep = 300 },
} }
local function AtLevel(level, done)
    local out = ns.WritState.BuildCandidates({ data = tiers, level = level, done = done or {}, owned = {},
        prices = { [10] = 1, [11] = 1, [20] = 1, [21] = 1, [30] = 1, [31] = 1 } })
    local ids = {}
    for _, w in ipairs(out.writs) do ids[#ids + 1] = w.ref.questID end
    return table.concat(ids, ","), out
end
local ids, lc = AtLevel(19)
eq(ids, "1", "level 19: journeyman only"); eq(lc.needLevel, 20); eq(#lc.unpriced, 0, "a level-gated writ is not listed as unpriced")
ids, lc = AtLevel(20); eq(ids, "1,2", "level 20 adds expert"); eq(lc.needLevel, 35)
ids, lc = AtLevel(34); eq(ids, "1,2", "level 34: no artisan"); eq(lc.needLevel, 35)
ids, lc = AtLevel(35); eq(ids, "1,2,3", "level 35 adds artisan"); eq(lc.needLevel, nil); eq(lc.unpriced[1], "A unpriced")
ids = AtLevel(nil); eq(ids, "1,2,3", "an unknown level gates nothing")
ids, lc = AtLevel(25, { [1] = true, [2] = true, [3] = true })
eq(ids, "", "done writs stay out"); eq(lc.done, 3); eq(lc.needLevel, 35, "a done writ above the level asks for no level")
ids, lc = AtLevel(60, { [1] = true, [2] = true, [3] = true, [4] = true }); eq(ids, ""); eq(lc.done, 4); eq(lc.needLevel, nil)
