addon("Core/Reputation.lua")
addon("Features/RepTracker/Data/TurnInCounts.lua")
addon("Core/QuestItemCounts.lua"); addon("Features/RepTracker/RepTrackerTurnIns.lua")
local T = ns.RepTrackerTurnIns

local repeatables = {
    { id = 8466, rep = 50, items = { 21377 } },
    { id = 8467, rep = 50, items = { 21377 } },
    { id = 8469, rep = 50, items = { 21383 } },
    { id = 86747, rep = 100, items = {} },
    { id = 96246, rep = 100, items = { 273050 } },
    { id = 7899, rep = 100, items = { 5134 }, maxRep = 500 },
    { id = 8364, rep = 150, items = { 20515 }, minRep = 21000 },
    { id = 4970, rep = 50, items = { 12622, 12623 } },
    { id = 93925, rep = 150, items = { 263439 }, minRep = -3000 },
}
local counts = {
    [8466] = { [21377] = 5 }, [8467] = { [21377] = 5 }, [8469] = { [21383] = 5 },
    [86747] = { [235256] = 5, items = true }, [96246] = { [273050] = 5 }, [7899] = { [5134] = 5 },
    [8364] = { [20515] = 3 }, [4970] = { [12622] = 5, [12623] = 5 }, [93925] = { [263439] = 8 },
}
local function only(...)
    local wanted, out = {}, {}
    for _, id in ipairs({ ... }) do wanted[id] = true end
    for _, r in ipairs(repeatables) do if wanted[r.id] then out[#out + 1] = r end end
    return T.Build(out, counts, {}, {})
end

local feathers = only(8466, 8467)
eq(#feathers, 1, "equal item sets and rep merge"); eq(#feathers[1].quests, 2); eq(feathers[1].quests[1], 8466); eq(feathers[1].quests[2], 8467)
eq(feathers[1].items[1][1], 21377); eq(feathers[1].items[1][2], 5); eq(feathers[1].rep, 50); eq(feathers[1].unknown, false)

local tim = only(8466, 8467, 8469)
local value, sAfter, left = T.Value(tim, { [21377] = 23, [21383] = 7 }, 21000, {})
eq(value, 250); eq(sAfter, 21250); eq(left[21377], 3); eq(left[21383], 2)

local horns = only(86747)
eq(#horns, 1, "items = true takes the table's items"); eq(horns[1].items[1][1], 235256); eq(horns[1].items[1][2], 5)

local mix = only(8466, 8467, 86747, 96246)
local perItem
local _
value, _, _, perItem = T.Value(mix, { [273050] = 10, [235256] = 10, [21377] = 10 }, 9000, {})
eq(value, 500, "best rep per item first"); eq(perItem[273050], 200); eq(perItem[235256], 200); eq(perItem[21377], 100)
eq(T.Value(mix, { [273050] = 10, [235256] = 10, [21377] = 10 }, 42999, {}), 0, "nothing at the cap")

local paws = only(7899)
value, sAfter, left = T.Value(paws, { [5134] = 25 }, 250, {})
eq(value, 300, "maxRep is exclusive"); eq(sAfter, 550); eq(left[5134], 10)
eq(T.Value(paws, { [5134] = 25 }, 500, {}), 0)

local scepters = only(8364)
eq(T.Value(scepters, { [20515] = 6 }, 9000, {}), 0, "minRep not reached"); eq(T.Value(scepters, { [20515] = 6 }, 21000, {}), 300)
eq(T.Value(scepters, { [20515] = 6 }, 42999, {}), 0)

local frost = only(4970)
value, _, left, perItem = T.Value(frost, { [12622] = 12, [12623] = 7 }, 0, {})
eq(value, 50, "multi-item set"); eq(left[12622], 7); eq(left[12623], 2); eq(perItem[12622], 25); eq(perItem[12623], 25)

local pouches = only(96246)
eq(T.Value(pouches, { [273050] = 10 }, 9000, { [96246] = { rep = 110 } }), 220, "observed rep per set")
eq(T.RepOf(pouches[1], { [96246] = { rep = 110 } }), 110); eq(T.RepOf(pouches[1], {}), 100)
local capped = { [8466] = { rep = 0, standing = 41500 } }
eq(T.CapOf(feathers[1], capped), 41500); eq(T.CapOf(feathers[1], {}), nil)
eq(T.Value(feathers, { [21377] = 10 }, 41500, capped), 0, "an observed zero caps the turn-in")
eq(T.Value(feathers, { [21377] = 15 }, 41400, capped), 100, "below the cap counts until it")
eq(T.Allowed(feathers[1], 41499, capped), true); eq(T.Allowed(feathers[1], 41500, capped), false)
eq(T.Allowed(feathers[1], 42998, {}), true); eq(T.Allowed(feathers[1], 42999, {}), false)

local beads = only(93925)
local options = T.Options(beads, 9000, {})
eq(#options, 1); eq(options[1].t, beads[1]); eq(options[1].rep, 150)
eq(T.Need(options[1], 12000, {}, 263439), 640, "80 hand-ins of 8")
value, sAfter, left = T.Value(beads, { [263439] = 44 }, 9000, {})
eq(value, 750); eq(sAfter, 9750); eq(left[263439], 4)
eq(T.Need(options[1], 12000 - value, left, 263439), 596, "75 hand-ins less the 4 left over")
eq(T.Need(options[1], 0, left, 263439), 0, "nothing short")
eq(T.Need(options[1], 100, {}, 12345), nil, "an item outside the hand-in")
eq(#T.Options(scepters, 9000, {}), 0, "no turn-in allowed")
local pawOption = T.Options(paws, 250, {})[1]
eq(pawOption.cap, 500); eq(pawOption.room, 250, "maxRep inside the standing leaves 250 rep")
eq(select(2, T.Gives(pawOption, 2750)), true); eq(T.Gives(pawOption, 2750), 250); eq(T.Gives(pawOption, 100), 100)
eq(T.Need(pawOption, 2750, {}, 5134), 15, "3 hand-ins up to the cap")
local observedCap = T.Options(feathers, 41000, { [8466] = { rep = 0, standing = 41500 } })[1]
eq(observedCap.cap, 41500, "an observed cap counts too"); eq(observedCap.room, 500)
eq(T.Options(feathers, 41000, {})[1].cap, nil, "no cap: the whole shortfall")
options = T.Options(mix, 9000, {})
eq(options[1].t.quests[1], 86747, "best rep per item first, ties by lowest id")

local learned = T.Build({ { id = 8466, rep = 50, items = { 21377 } } }, counts, { [8466] = { [21377] = 4 } }, {})
eq(learned[1].items[1][2], 4, "a learned count beats the table")
eq(T.Value(learned, { [21377] = 8 }, 0, {}), 100)

local unknown = T.Build({ { id = 7900, rep = 100, items = { 11407 } }, { id = 4970, rep = 50, items = { 12622, 12623 } } }, { [4970] = { [12622] = 5 } }, {}, {})
eq(#unknown, 2, "a quest without a count is kept"); eq(unknown[1].quests[1], 4970); eq(unknown[1].unknown, true); eq(unknown[2].unknown, true)
eq(unknown[2].items[1][2], nil)
eq(T.Value(unknown, { [11407] = 50, [12622] = 50, [12623] = 50 }, 0, {}), 0, "count unknown adds no value")
eq(#T.Options(unknown, 0, {}), 0, "an unknown count is no option")

eq(#T.Build({ { id = 9999, rep = 100, items = {} } }, {}, {}, {}), 0, "no items is no turn-in")
eq(#T.Build({ { id = 8496, rep = 100, items = { 20384 } } }, { [8496] = { [20384] = 1 } }, {}, { [8496] = true }), 0, "skip list")
eq(#T.Build({ { id = 8496, rep = 100, items = { 20384 } } }, { [8496] = { [20384] = 1 } }, {}, ns.Data.RepTurnInSkip), 0, "the data skip list")
local darkspear = T.Build({ { id = 98888, rep = 100, items = { 274895 } } }, ns.Data.RepTurnInCounts, nil, nil)
eq(darkspear[1].rep, 150, "a table rep beats Questie's"); eq(darkspear[1].items[1][2], 3)
eq(#T.Build({ { id = 1, rep = 100, items = { 5 } } }, { [1] = { [5] = 0 } }, {}, {})[1].items, 1)
eq(T.Build({ { id = 1, rep = 100, items = { 5 } } }, { [1] = { [5] = 0 } }, {}, {})[1].unknown, true, "a zero count is unknown")
eq(#T.Build(nil, nil, nil, nil), 0)

local split = T.Build({ { id = 7899, rep = 100, items = { 5134 }, maxRep = 500 }, { id = 7898, rep = 100, items = { 5134 } } }, { [7899] = { [5134] = 5 }, [7898] = { [5134] = 5 } }, {}, {})
eq(#split, 1); eq(split[1].quests[1], 7898); eq(split[1].maxRep, nil, "bounds come from the lowest id")

local ids = T.ItemIDs(mix)
eq(ids[21377], true); eq(ids[235256], true); eq(ids[273050], true); eq(ids[21383], nil)
eq(T.Value(mix, { [21377] = "x" }, 0, {}), 0, "non-numeric held counts are zero")
eq(T.Value(mix, {}, nil, {}), 0)

local v, s, rest, part = T.Value(feathers, { [21377] = 5 }, 42990, {})
eq(v, 9, "the value stops at the cap"); eq(s, 42999); eq(rest[21377], 0); eq(part[21377], 9)
v, s = T.Value(feathers, { [21377] = 10 }, 42940, {})
eq(v, 59); eq(s, 42999)
v, s = T.Value(feathers, { [21377] = 10 }, 42900, {})
eq(v, 99, "two sets, the second clamped"); eq(s, 42999)

eq(ns.Data.RepTurnInSkip[8499], true, "an id inside a Silithus range is skipped without being listed")
eq(ns.Data.RepTurnInSkip[8784], true); eq(ns.Data.RepTurnInSkip[8495], nil); eq(ns.Data.RepTurnInSkip[8542], nil)
eq(ns.Data.RepTurnInSkip["8499"], nil)
eq(#T.Build({ { id = 8499, rep = 100, items = { 20384 } } }, { [8499] = { [20384] = 1 } }, {}, ns.Data.RepTurnInSkip), 0)
local skipNoItems = T.Build({ { id = 8496, rep = 100, items = { 20384 } } }, setmetatable({}, { __index = function() error("counts read for a skipped quest") end }), {}, { [8496] = true })
eq(#skipNoItems, 0, "a skipped quest is never resolved")

local barkskin = T.Build({ { id = 93925, rep = 150, items = {}, minRep = -3000 } }, ns.Data.RepTurnInCounts, {}, ns.Data.RepTurnInSkip)
eq(#barkskin, 1, "Barkskin beads survive Build without Questie objectives"); eq(barkskin[1].quests[1], 93925)
eq(barkskin[1].items[1][1], 263439); eq(barkskin[1].items[1][2], 8); eq(barkskin[1].unknown, false); eq(barkskin[1].minRep, -3000)

local tied = {
    { quests = { 10 }, items = { { 1, 5 } }, rep = 50 },
    { quests = { 5 }, items = { { 1, 4 } }, rep = 40 },
}
eq(T.LootValue(tied, { [1] = 9 }), 80, "equal ratios rank by quest id, not list order")
eq(T.LootValue(tied, { [1] = 9 }), (T.Value(tied, { [1] = 9 }, 0)), "and agree with Value")
local mixed = T.Build(repeatables, counts, {})
local looted = { [21377] = 23, [21383] = 7, [273050] = 10, [12622] = 12, [12623] = 7 }
eq(T.LootValue(mixed, looted), (T.Value(mixed, looted, 0)), "LootValue agrees with Value below the cap")
eq(T.LootValue(mixed, looted), 4 * 50 + 1 * 50 + 2 * 100 + 1 * 50)
eq(T.LootValue(mixed, { [5134] = 25 }), 500, "no standing cap applies to looted items")
eq(T.LootValue(mixed, { [5134] = 25 }, { [7899] = { rep = 120 } }), 600, "an observed value replaces the base rep")
eq(T.LootValue(mixed, nil), 0)

eq(T.DropValue(mixed, { [21377] = 3 }, 9000, {}), 30, "a part bundle counts its share: 3 of 5 feathers")
eq(T.DropValue(mixed, { [12622] = 5, [12623] = 2 }, 9000, {}), 20, "a two-item bundle counts by its scarcest item")
eq(T.DropValue(mixed, { [5134] = 5 }, 9000, {}), 0, "an item of a turn-in capped below the standing gives nothing")
eq(T.DropValue(mixed, { [273050] = 5 }, 9000, { [96246] = { rep = 110 } }), 110, "an observed rep counts")
eq(T.DropValue(unknown, { [235256] = 50, [12622] = 5 }, 0, {}), 0, "an unknown count gives nothing")
eq(T.DropValue(mixed, nil, 9000, {}), 0); eq(T.DropValue(mixed, { [21377] = 5 }, nil, {}), 0)

local H = 3600
local capA = T.Build({ { id = 1, rep = 50, items = { 8 }, maxRep = 21000 }, { id = 2, rep = 50, items = { 9 } } },
    { [1] = { [8] = 5 }, [2] = { [9] = 5 } }, {})
eq(T.DropTime(capA, { [8] = 20 }, H, 12000, 21000, {}), 9000 / 200 * H, "200 rep per hour up to the cap")
local t, stop = T.DropTime(capA, { [8] = 20 }, H, 12000, 42000, {})
eq(t, nil, "the looted items' turn-in stops at Revered"); eq(stop, 21000, "a turn-in never looted does not carry on")
eq(T.DropTime(capA, { [8] = 20, [9] = 10 }, H, 12000, 42000, {}), 9000 / 300 * H + 21000 / 100 * H,
    "rep up to the cap at both rates, the rest at the uncapped one")
local shared = T.Build({ { id = 1, rep = 100, items = { 8 }, maxRep = 15000 }, { id = 2, rep = 50, items = { 8 } } },
    { [1] = { [8] = 5 }, [2] = { [8] = 5 } }, {})
eq(T.DropTime(shared, { [8] = 10 }, H, 12000, 21000, {}), (3000 / 200 + 6000 / 100) * H,
    "one item in two turn-ins: the better one to its cap, then the other")
local chained = T.Build({ { id = 1, rep = 50, items = { 9 }, maxRep = 3000 }, { id = 2, rep = 60, items = { 9 }, minRep = 3000, maxRep = 9000 } },
    { [1] = { [9] = 5 }, [2] = { [9] = 5 } }, {})
eq(T.DropTime(chained, { [9] = 10 }, H, 0, 9000, {}), (3000 / 100 + 6000 / 120) * H, "a later turn-in carries on past an earlier cap")
t, stop = T.DropTime(chained, { [9] = 10 }, H, 0, 12000, {})
eq(t, nil); eq(stop, 9000)
t, stop = T.DropTime(feathers, { [21377] = 10 }, H, 41000, 42000, { [8466] = { rep = 0, standing = 41500 } })
eq(t, nil); eq(stop, 41500, "an observed cap stops it")
eq(T.DropTime(feathers, { [21377] = 10 }, H, 21000, 21000, {}), 0, "already there")
eq(T.DropTime(feathers, { [21377] = 10 }, 0, 12000, 21000, {}), nil, "no time, no rate")
eq(T.DropTime(feathers, {}, H, 12000, 21000, {}), nil, "nothing looted")

local marks = T.Build({ { id = 8385, rep = 150, items = { 20560, 20559, 20558 } } }, ns.Data.RepTurnInCounts, {}, {})
eq(#marks, 1); eq(#marks[1].items, 4, "the extra item joins Questie's objectives"); eq(marks[1].unknown, false)
eq(marks[1].items[4][1], 274895, "items sorted, the extra last by id"); eq(marks[1].items[4][2], 3)
local fullSet = { [20558] = 6, [20559] = 6, [20560] = 6, [274895] = 6 }
value, _, left = T.Value(marks, fullSet, 0, {})
eq(value, 300, "two full sets"); eq(left[274895], 0); eq(left[20560], 0)
eq(T.Value(marks, { [20558] = 6, [20559] = 6, [20560] = 6, [274895] = 2 }, 0, {}), 0, "no set without the extra item")
local learnedMarks = T.Build({ { id = 8385, rep = 150, items = { 20560, 20559, 20558 } } }, ns.Data.RepTurnInCounts, { [8385] = { [274895] = 4 } }, {})
eq(learnedMarks[1].items[4][2], 4, "a learned count wins over the extra count")

local percent = ns.Reputation.BonusPercent
ns.Reputation.BonusPercent = function() return 10 end
local raised = only(96246)[1]
eq(raised.rep, 110, "a hand-in not done yet counts Diplomat")
eq(T.RepOf(raised, { [96246] = { rep = 110, bonus = 10 } }), 110, "a measured amount already holds the bonus")
eq(T.RepOf(raised, { [96246] = { rep = 100, bonus = 0 } }), 110, "measured before the talent")
eq(T.Build({ { id = 1, rep = 5, items = { 9 } } }, { [1] = { [9] = 3, rep = 150 } }, {}, {})[1].rep, 165, "a listed amount counts it too")
ns.Reputation.BonusPercent = percent
