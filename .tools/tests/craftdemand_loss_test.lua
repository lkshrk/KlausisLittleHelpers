local K = setfenv(assert(loadfile(".tools/tests/craftdemand_kit.lua")), getfenv(1))()
for _, f in ipairs({ "DemandConfig", "DemandStrings", "DemandCooldown", "DemandFormat", "DemandLogic", "DemandStore" }) do
    addon("Features/CraftDemand/" .. f .. ".lua")
end
local D = ns.CraftDemand
local L, S, F, Store = D.Logic, D.Strings, D.Format, D.Store
local T = L.TIER
local p = L.Profile("regular")

local GATED = { regprofit = "ifgte(DBRegionSaleRate * 1000, 100, ifgt(income - Crafting, 0, income - Crafting))", income = "dbminbuyout * 0.95",
    reggold = "regprofit * 2" }
local PLAIN = { regprofit = "income - crafting", income = "dbminbuyout * 0.95", reggold = "regprofit * 2" }

eq(S.Tail("regprofit", GATED), "income - crafting", "the result of the user's own chain, as written");
eq(S.Tail("regprofit", PLAIN), "income - crafting", "a source without checks is its whole text")
eq(S.Tail("regprofit", GATED, 400), "(dbminbuyout * 0.95) - 400", "with a material cost the names are inlined")
eq(S.Tail("regprofit", PLAIN, 400.4), "(dbminbuyout * 0.95) - 400")
eq(S.Tail("missing", PLAIN), nil); eq(S.Tail("regprofit", nil), nil); eq(S.Tail("regprofit", { regprofit = " " }), nil)
eq(S.Tail("regprofit", PLAIN, 0), nil, "no cost to put in")

local function Value(answers, asked)
    return function(source, id)
        if asked then asked[#asked + 1] = source end
        return answers[source], id
    end
end

do
    local asked = {}
    eq(S.Below("regprofit", GATED, 5, Value({ ["0 - (income - crafting)"] = 12000 }, asked)), 12000, "TSM values the negated result")
    eq(table.concat(asked, "|"), "0 - (income - crafting)", "one read when it is below zero")
    asked = {}
    eq(S.Below("regprofit", GATED, 5, Value({ ["(income - crafting) + 1"] = 1 }, asked)), 0, "exactly break-even: the result plus one copper is one copper")
    eq(table.concat(asked, "|"), "0 - (income - crafting)|(income - crafting) + 1")
    eq(S.Below("regprofit", GATED, 5, Value({ ["(income - crafting) + 1"] = 501 })), nil, "a result above zero that a check stopped is no loss")
    eq(S.Below("regprofit", GATED, 5, Value({})), nil, "TSM has no value either way: unknown")
    eq(S.Below("regprofit", GATED, 5, Value({ ["0 - (income - crafting)"] = 0 / 0 })), nil)
    eq(S.Below("regprofit", GATED, 5, Value({ ["0 - (income - crafting)"] = "12" })), nil)
    eq(S.Below("regprofit", PLAIN, 5, Value({ ["0 - ((dbminbuyout * 0.95) - 400)"] = 30 }), 400), 30)
    eq(S.Below("regprofit", GATED, 5, nil), nil); eq(S.Below("nope", GATED, 5, Value({})), nil)
end

do
    local asked = {}
    local e = L.Eval(5, p, Value({ crafting = 50000, [L.SALE_RATE] = 500, ["0 - (income - crafting)"] = 12000 }, asked), { texts = GATED })
    eq(e.tier, T.LOSS); eq(e.profit, nil); eq(e.loss, 12000, "a learned recipe: TSM's own crafting value stays in the text")
    eq(L.Signed(e), -12000); eq(L.Status(e), "no profit", "the status keeps its word")
    eq(asked[#asked], "0 - (income - crafting)", "one more read for a row without profit")
    e = L.Eval(6, p, Value({ ["0 - ((dbminbuyout * 0.95) - 400)"] = 77 }), { texts = PLAIN, amount = 400 })
    eq(e.tier, T.LOSS); eq(e.learned, false); eq(e.loss, 77, "an unlearned recipe: the material cost goes into the text")
    e = L.Eval(5, p, Value({ crafting = 50000 }), { texts = GATED })
    eq(e.tier, T.LOSS); eq(e.loss, nil, "unknown stays unknown")
    e = L.Eval(5, p, Value({ crafting = 50000 }))
    eq(e.loss, nil, "without TSM's saved texts nothing is negated")
    asked = {}
    e = L.Eval(4, p, Value({ crafting = 20000, regprofit = 5000 }, asked), { texts = GATED })
    eq(e.tier, T.FAIL); eq(e.loss, nil)
    for _, source in ipairs(asked) do ok(not source:find("^0 %-"), "a row with a profit asks for no negation: " .. source) end
    e = L.Eval(2, p, Value({ crafting = 1, regprofit = 5, reggold = 9 }, asked), { texts = GATED })
    eq(e.tier, T.PASS); eq(e.loss, nil); eq(L.Signed(e), 5); eq(L.Signed({}), nil)
    eq(L.Signed({ loss = 0 }) == 0, true)
end

do
    local function Loss(v) return { tier = T.LOSS, cost = 1, saleRate = 1, loss = v } end
    eq(L.Before({ name = "b" }, { name = "a" }, Loss(100), Loss(900)), true, "the smaller loss comes first")
    eq(L.Before({ name = "a" }, { name = "b" }, Loss(900), Loss(100)), false)
    eq(L.Before({ name = "b" }, { name = "a" }, Loss(900), Loss(nil)), true, "a known loss before an unknown one")
    eq(L.Before({ name = "b" }, { name = "a" }, Loss(0), Loss(1)), true, "break-even before any loss")
    eq(L.Before({ name = "a" }, { name = "b" }, Loss(5), Loss(5)), true, "then the name"); eq(L.Before({ name = "a" }, { name = "b" }, Loss(nil), Loss(nil)), true)
    eq(L.Before({}, {}, { tier = T.FAIL, profit = 1 }, Loss(0)), true, "never across tiers")
end

do
    local lines = K.Flat(L.TipLines(p, { tier = T.LOSS, cost = 50000, saleRate = 0.5, soldPerDay = 20, loss = 12000 }))
    eq(lines[2], "  Crafting cost = $50000 ($-12000[red] profit[red])", "the loss as a red negative profit")
    eq(lines[1], "KLH Demand = Regular (no profit[red])")
    lines = K.Flat(L.TipLines(p, { tier = T.LOSS, cost = 50000, saleRate = 0.5, loss = 0 }))
    eq(lines[2], "  Crafting cost = $50000 ($0[red] profit[red])")
    lines = K.Flat(L.TipLines(p, { tier = T.LOSS, cost = 50000, saleRate = 0.5 }))
    eq(lines[2], "  Crafting cost = $50000 (no profit[red])", "an unknown loss keeps the words")
    eq(F.Money(-12000), "-1.2g"); eq(F.Money(L.Signed({ loss = 0 })), "0c", "no minus on zero")
    eq(F.Coins(-12000, "ff0000"), "-|cffff00001|r|cffffd70ag|r |cffff000020|r|cffc7c7cfs|r")
    eq(F.Coins(L.Signed({ loss = 0 })), "0|cffeda55fc|r")
end

do
    local words = { list = {}, index = {} }
    local text = Store.Encode({ tier = T.LOSS, cost = 50000, saleRate = 0.5, learned = true, loss = 12000 }, words)
    local e = Store.Decode(text, words.list)
    eq(e.tier, T.LOSS); eq(e.loss, 12000, "the loss is kept with the scan"); eq(e.cost, 50000); eq(e.learned, true)
    e = Store.Decode(Store.Encode({ tier = T.LOSS, cost = 5, loss = 0 }, words), words.list)
    eq(e.loss, 0, "break-even is kept as zero, not dropped")
    e = Store.Decode(Store.Encode({ tier = T.LOSS, cost = 5 }, words), words.list)
    eq(e.loss, nil)
    eq(Store.VERSION, 2, "records written before the loss was stored are no records: the page scans again")
    eq(Store.Unpack({ v = 1, at = 1, items = {} }, {}, "regular"), nil)
end
