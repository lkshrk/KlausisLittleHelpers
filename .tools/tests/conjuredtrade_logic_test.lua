addon("Features/ConjuredTrade/ConjuredTradeData.lua")
addon("Features/ConjuredTrade/ConjuredTradeLogic.lua")
local L = ns.ConjuredTradeLogic
local D = ns.ConjuredTradeData
ok(L ~= nil, "module loaded")

local water, food, hs = D.MAGE.water, D.MAGE.food, D.WARLOCK.healthstone

local function Known(...)
    local set = {}
    for _, id in ipairs({ ... }) do set[id] = true end
    return function(id) return set[id] == true end
end

local function AllKnown() return true end

eq(L.Rank(water, Known(water.ranks[1].spell, water.ranks[2].spell)), water.ranks[2], "rank highest known")
eq(L.Rank(water, Known()), nil, "rank none known")

do
    local wants = L.Wants("WARLOCK", {}, AllKnown)
    eq(#wants, 1); eq(wants[1].stacks, 1); eq(wants[1].rank, hs.ranks[#hs.ranks])
    wants = L.Wants("MAGE", { water = 2, food = 0 }, AllKnown)
    eq(#wants, 1); eq(wants[1].stacks, 2); eq(wants[1].rank, water.ranks[#water.ranks])
    wants = L.Wants("MAGE", { water = 3, food = 9 }, AllKnown)
    eq(#wants, 2); eq(wants[1].stacks, 3); eq(wants[2].stacks, 3); eq(wants[2].rank, food.ranks[#food.ranks])
    local w, why = L.Wants("PRIEST", {}, AllKnown)
    eq(w, nil); eq(why, "class")
    w, why = L.Wants("MAGE", { water = 2, food = 2 }, Known())
    eq(w, nil); eq(why, "spell")
    w, why = L.Wants("WARLOCK", {}, Known())
    eq(w, nil); eq(why, "spell")
    w, why = L.Wants("MAGE", { water = 0, food = 0 }, AllKnown)
    eq(w, nil); eq(why, "empty")
    local missing
    w, why, missing = L.Wants("MAGE", { water = 1, food = 1 }, Known(water.ranks[1].spell))
    eq(#w, 1); eq(why, nil); eq(missing, "food", "a kind without its spell is named")
    missing = select(3, L.Wants("MAGE", { water = 1, food = 0 }, Known(water.ranks[1].spell)))
    eq(missing, nil, "a kind set to 0 is not missing")
end

do
    local a, b = L.Clamp(7, 0); eq(a, 6); eq(b, 0)
    a, b = L.Clamp(4, 4); eq(a, 4); eq(b, 2)
    a, b = L.Clamp(-1, 2.6); eq(a, 0); eq(b, 2)
    a, b = L.Clamp(nil, nil); eq(a, 0); eq(b, 0)
    a, b = L.Clamp(9, 9); eq(a, 6); eq(b, 0)
end

local top = water.ranks[#water.ranks]
local prev = water.ranks[#water.ranks - 1]
local function Stack(bag, slot, rank, count, max) return { bag = bag, slot = slot, itemID = rank.items[1], count = count, max = max or 20 } end
local want1 = { { rank = top, stacks = 1 } }
local want2 = { { rank = top, stacks = 2 } }

do
    local bag = { Stack(0, 1, prev, 20) }
    eq(L.Short(want1, bag), top, "lower rank ignored")
    eq(#L.Placements(want1, bag, {}), 0, "lower rank never placed")
end

do
    local bag = { Stack(0, 1, top, 20), Stack(0, 2, top, 7) }
    eq(L.Short(want2, bag), top, "partial stack is not a stack")
    eq(L.Short(want1, bag), nil, "one full stack meets one")
    local hsTop = hs.ranks[#hs.ranks]
    local hsBag = { { bag = 0, slot = 1, itemID = hsTop.items[1], count = 1, max = 1 } }
    eq(L.Short({ { rank = hsTop, stacks = 1 } }, hsBag), nil, "healthstone single")
    eq(L.Short({ { rank = hsTop, stacks = 1 } }, {}), hsTop)
end

do
    local bag = { Stack(0, 1, top, 20), Stack(1, 3, top, 20) }
    local p = L.Placements(want2, bag, { [1] = 9999 })
    eq(#p, 2)
    eq(p[1].bag, 0); eq(p[1].slot, 1); eq(p[1].tradeSlot, 2)
    eq(p[2].bag, 1); eq(p[2].slot, 3); eq(p[2].tradeSlot, 3)
    eq(L.Placements(want2, bag, { 1, 2, 3, 4, 5 }), nil, "too few free slots")
    local one = L.Placements(want1, bag, { 1, 2, 3, 4, 5 })
    eq(#one, 1); eq(one[1].tradeSlot, 6)
end

do
    local bag = { Stack(0, 1, top, 20), Stack(0, 2, top, 20) }
    local trade = { [1] = top.items[1], [2] = top.items[1] }
    local p, done = L.Placements(want2, bag, trade)
    eq(#p, 0, "all in"); eq(done, true)
    eq(L.Step({ wants = want2, short = nil, tradeOpen = true, placements = p, complete = done }), "accept")
    local part = L.Placements(want2, bag, { [1] = top.items[1] })
    eq(#part, 1); eq(part[1].tradeSlot, 2)
    eq(L.Step({ wants = want2, tradeOpen = true, placements = part }), "fill")
end

do
    local mixed = { { rank = top, stacks = 1 }, { rank = food.ranks[#food.ranks], stacks = 1 } }
    local f = food.ranks[#food.ranks]
    local bag = { Stack(0, 1, f, 20), Stack(0, 2, top, 20) }
    local p = L.Placements(mixed, bag, {})
    eq(p[1].slot, 2); eq(p[1].tradeSlot, 1)
    eq(p[2].slot, 1); eq(p[2].tradeSlot, 2)
end

do
    eq(L.Step({ wants = want2, tradeOpen = true, placements = nil }), "nospace", "too few free slots")
    eq(L.Step({ wants = want2, tradeOpen = true, holding = true, placements = {}, complete = true }), "holding", "cursor item before accept")
    eq(L.Step({ wants = want2, tradeOpen = true, holding = true, placements = nil }), "holding", "cursor item before fill")
    eq(L.Step({ wants = want2, tradeOpen = true, short = top, holding = true }), "conjure", "short beats holding")
    local w = L.Wants("MAGE", { water = 2, food = 1 }, Known(food.ranks[1].spell))
    eq(#w, 1, "only learned kind"); eq(w[1].rank, food.ranks[1]); eq(w[1].stacks, 1)

    local bag = { Stack(0, 1, top, 20) }
    eq(L.Placements(want1, bag, { [1] = prev.items[1] })[1].tradeSlot, 2, "lower rank occupies a slot")
    eq(#L.Placements(want1, bag, { [1] = prev.items[1] }), 1, "lower rank does not count")
    local part = L.Placements(want2, bag, {})
    eq(#part, 1, "fewer stacks than wanted"); eq(part[1].slot, 1)

    local odd = { { bag = 0, slot = 1, itemID = top.items[1] } }
    eq(L.Short(want1, odd), top, "nil count is not full")
    eq(#L.Placements(want1, odd, {}), 0)
end

do
    eq(L.Step({ wants = nil }), "none")
    eq(L.Step({ wants = want1, short = top }), "conjure")
    eq(L.Step({ wants = want1, unit = "target" }), "trade")
    eq(L.Step({ wants = want1 }), "pick")
end

do
    eq(L.Unit(function() return true end), "mouseover")
    eq(L.Unit(function(u) return u == "target" end), "target")
    eq(L.Unit(function() return false end), nil)
end

do
    eq(L.Step({ wants = want1, tradeOpen = true, short = top, placements = {} }), "conjure", "short with a trade open conjures")
    eq(L.Step({ wants = want1, tradeOpen = true, short = top, placements = nil }), "conjure", "short beats fill")
    eq(L.Step({ wants = want1, tradeOpen = true, unit = "target", placements = {}, complete = true }), "accept", "trade open beats a unit")
    eq(L.Step({ wants = want1, tradeOpen = true, placements = {}, complete = false }), "wait", "never accept before the items are in")
end

do
    local inTrade = Stack(0, 1, top, 20); inTrade.locked = true
    local bag = { inTrade, Stack(0, 2, top, 20) }
    local p = L.Placements(want2, bag, { [1] = top.items[1] })
    eq(#p, 1, "stack in trade counts once")
    eq(p[1].slot, 2, "locked slot is skipped"); eq(p[1].tradeSlot, 2)
    local early, done = L.Placements(want1, bag, {})
    eq(#early, 0, "a locked stack not yet in the trade link places nothing more")
    eq(done, false, "a locked stack outside the trade does not complete it")
    local _, full = L.Placements(want1, bag, { [1] = top.items[1] })
    eq(full, true, "the wanted stack in the trade completes it")
    local two = L.Placements(want2, bag, {})
    eq(#two, 1); eq(two[1].slot, 2, "only the free stack")
end

do
    eq(L.Step({ wants = want1, far = true }), "far", "friendly player out of range")
    eq(L.Step({ wants = want1, unit = "target", far = true }), "trade")
    eq(L.Step({ wants = want1, short = top, far = true }), "conjure")
    local function Probe(map) return function(u) local r = map[u]; if r == true then return true end; return false, r end end
    local u, why = L.Unit(Probe({ mouseover = "range", target = true }))
    eq(u, "target", "in-range target after a far mouseover"); eq(why, false)
    u, why = L.Unit(Probe({ mouseover = "range" }))
    eq(u, nil); eq(why, true, "far mouseover")
    u, why = L.Unit(Probe({ target = "range" }))
    eq(u, nil); eq(why, true, "far target")
    u, why = L.Unit(Probe({}))
    eq(u, nil); eq(why, false, "nobody")
end

do
    local probes, trades = 0, 0
    local function Game(over)
        local g = {
            Class = function() return "WARLOCK" end,
            Known = function() return true end,
            TradeOpen = function() return false end,
            CursorHolds = function() return false end,
            Bag = function(set)
                local out = {}
                local id = hs.ranks[#hs.ranks].items[2]
                if set[id] then out[1] = { bag = 0, slot = 4, itemID = id, count = 1, max = 1 } end
                return out
            end,
            Trade = function() trades = trades + 1; return {} end,
            Tradable = function(u) probes = probes + 1; return u == "target" end,
        }
        for k, v in pairs(over or {}) do g[k] = v end
        return g
    end
    local s = L.Snapshot(Game(), {})
    eq(s.unit, "target", "snapshot finds the unit"); eq(s.far, false); eq(s.holding, false)
    eq(s.short, nil, "an Improved Healthstone counts"); eq(s.placements, nil)
    eq(L.Step(s), "trade")
    probes = 0
    s = L.Snapshot(Game({ TradeOpen = function() return true end, CursorHolds = function() return true end }), {})
    eq(probes, 0, "an open trade skips the unit probes"); eq(trades, 1)
    eq(#s.placements, 1); eq(s.placements[1].slot, 4); eq(s.holding, true)
    eq(L.Step(s), "holding")
    s = L.Snapshot(Game({ Bag = function() return {} end }), {})
    eq(probes, 0, "short skips the unit probes"); eq(L.Step(s), "conjure")
    s = L.Snapshot(Game({ Class = function() return "PRIEST" end }), {})
    eq(probes, 0); eq(s.reason, "class"); eq(L.Step(s), "none")
    s = L.Snapshot(Game({ Class = function() return "MAGE" end }), { water = 0, food = 0 })
    eq(s.reason, "empty")
end
