local K = setfenv(assert(loadfile(".tools/tests/craftdemand_kit.lua")), getfenv(1))()
addon("Features/CraftDemand/DemandConfig.lua")
addon("Features/CraftDemand/DemandStrings.lua")
addon("Features/CraftDemand/DemandCooldown.lua")
addon("Features/CraftDemand/DemandFormat.lua")
addon("Features/CraftDemand/DemandMaterials.lua")
addon("Features/CraftDemand/DemandLogic.lua")
local L = ns.CraftDemand.Logic
local T = L.TIER
local Reader = K.Reader

local function Rows()
    return K.Entries({ { "Loss", 5 }, { "Best", 2 }, { "Miss", 4 }, { "Good", 3 }, { "Gap", 6 } })
end

local function Names(list)
    local out = {}
    for i, r in ipairs(list) do out[i] = r.name end
    return table.concat(out, ",")
end

ok(T.PASS > T.FAIL and T.FAIL > T.LOSS and T.LOSS > T.UNKNOWN and T.UNKNOWN > T.SETUP, "tier order")
eq(#L.SORTS, 3); eq(L.SORTS[1].key, "high"); eq(L.SORTS[2].label, "Regular"); eq(L.SORTS[3].key, "premium")
eq(L.IsSort("regular"), true); eq(L.IsSort("off"), false); eq(L.IsSort(nil), false)
eq(table.concat(L.Sources("regular"), ","), "regprofit,reggold"); eq(#L.Sources("junk"), 0)
eq(table.concat(L.AllSources(), ","), "hvprofit,hvgold,regprofit,reggold,premprofit,premgold")
eq(L.SALE_RATE, "dbregionsalerate * 1000"); eq(L.SOLD_PER_DAY, "dbregionsoldperday * 1000"); eq(L.COST, "crafting")

do
    local reader = Reader(K.Items())
    local p = L.Profile("regular")
    local e = L.Eval(2, p, reader.value)
    eq(e.tier, T.PASS); eq(e.gold, 300000); eq(e.profit, 300000); eq(e.cost, 100000); eq(e.saleRate, 0.5); eq(e.soldPerDay, 20)
    eq(e.learned, true, "TSM has a crafting value")
    eq(table.concat(reader.api.asked, ","), "reggold|i:2,regprofit|i:2,crafting|i:2,dbregionsalerate * 1000|i:2,dbregionsoldperday * 1000|i:2",
        "five TSM reads per item, each a named source or a scaled built-in")
    e = L.Eval(4, p, reader.value)
    eq(e.tier, T.FAIL, "profit without gold: a gate in TSM fails"); eq(e.gold, nil); eq(e.profit, 5000); eq(e.saleRate, 0.25); eq(e.soldPerDay, 2.5)
    e = L.Eval(5, p, reader.value)
    eq(e.tier, T.LOSS, "a crafting cost without a profit"); eq(e.profit, nil); eq(e.cost, 50000)
    e = L.Eval(6, p, reader.value)
    eq(e.tier, T.UNKNOWN, "no crafting cost and no recipe to price"); eq(e.learned, false)
    eq(L.Eval(nil, p, reader.value).tier, T.UNKNOWN, "no output item"); eq(L.Eval("2", p, reader.value).tier, T.UNKNOWN)
    eq(L.Eval(2, p, nil).tier, T.SETUP, "no reader"); eq(L.Eval(2, nil, reader.value).tier, T.SETUP)
    eq(L.Eval(4, L.Profile("high"), reader.value).tier, T.PASS, "each profile reads its own sources")
    eq(L.Eval(3, L.Profile("premium"), reader.value).tier, T.FAIL)
    local odd = { [1] = { cost = 1, regprofit = 0 / 0, reggold = math.huge }, [2] = { cost = "5", regprofit = true } }
    local junk = Reader(odd)
    eq(L.Eval(1, p, junk.value).tier, T.LOSS, "NaN and infinity are no value")
    eq(L.Eval(2, p, junk.value).tier, T.UNKNOWN, "other types are no value")
    eq(L.Eval(2, p, function() return 0 end).tier, T.PASS, "the value decides nothing: non-nil gold passes")
end

do
    local reader = Reader(K.Items())
    local rows = Rows()
    local info = L.Sort(rows, "regular", reader)
    eq(Names(rows), "Loss,Best,Miss,Good,Gap", "the rows stay in place")
    eq(Names(L.Ordered(info)), "Best,Good,Miss,Loss,Gap", "tier, then gold a day")
    eq(info.sort, "regular"); eq(info.passed, 2); eq(info.known, 4); eq(info.total, 5); eq(info.done, 5); eq(info.complete, true)
    eq(info.setup, nil)
    eq(info.counts[T.PASS], 2); eq(info.counts[T.FAIL], 1); eq(info.counts[T.LOSS], 1); eq(info.counts[T.UNKNOWN], 1)
    eq(info.evals[rows[2]].gold, 300000); ok(info.byItem[2] == info.evals[rows[2]], "evals are kept by output item")
    eq(table.concat(reader.api.validated, ","), "regprofit,reggold", "the profile's two sources are checked once")
    eq(Names(L.Ordered(info, function(_, e) return e.tier == T.PASS end)), "Best,Good", "a filter keeps the order")
    local byProfit = { value = function(_, e) return e.profit end, desc = true }
    local down, up = L.Ordered(info, nil, byProfit), L.Ordered(info, nil, { value = byProfit.value })
    local function Check(list, desc)
        local last, gone
        for _, r in ipairs(list) do
            local v = info.evals[r].profit
            if v == nil then gone = true else
                ok(not gone, "a row without a profit comes last in both directions")
                ok(not last or (desc and v <= last) or (not desc and v >= last), "rows compare by the column's raw value")
                last = v
            end
        end
    end
    Check(down, true); Check(up, false); eq(#down, #L.Ordered(info)); eq(#up, #down)
    eq(Names(L.Ordered(info, nil, { value = function() return nil end, desc = true })), Names(L.Ordered(info)), "ties fall back to the default order")
    eq(Names(L.Ordered(info, nil, { value = function(_, e) return e.tier == T.PASS and e.gold or nil end, desc = true })), Names(L.Ordered(info)),
        "gold a day descending is the default order")

    info = L.Sort(rows, "high", reader)
    eq(info.passed, 3); eq(Names(L.Ordered(info)), "Best,Good,Miss,Loss,Gap")

    local stepped = L.Begin(rows, "regular", reader)
    eq(stepped.done, 0); eq(stepped.complete, nil)
    eq(L.Step(stepped, 2), false); eq(stepped.done, 2); eq(stepped.passed, 1); eq(Names(L.Ordered(stepped)), "Best,Loss", "only what is evaluated so far")
    eq(L.Step(stepped, 2), false); eq(stepped.done, 4)
    eq(L.Step(stepped, 2), true); eq(stepped.done, 5); eq(stepped.complete, true); eq(stepped.passed, 2)

    local ms = 0
    local function Clock() ms = ms + 4 return ms end
    local timed = L.Begin(rows, "regular", reader)
    eq(L.Step(timed, 40, Clock, 6), false); eq(timed.done, 2, "a step stops once its time budget is spent")
    eq(L.Step(timed, 40, function() return 0 end, 0), false); eq(timed.done, 3, "a step always evaluates one row")
    eq(L.Step(timed, 40, Clock, 1000), true); eq(timed.done, 5); eq(timed.passed, 2)

    local twice = K.Entries({ { "One", 2 }, { "Two", 2 } })
    local shared = Reader(K.Items())
    info = L.Sort(twice, "regular", shared)
    eq(#shared.api.asked, 5, "two recipes of one item ask TSM once"); eq(info.passed, 2)

    local tie = K.Entries({ { "Zed", 7 }, { "Abe", 8 }, { "Top", 9 }, { "Mid", 10 }, { "", 11 }, { "", 12 } })
    local same = { cost = 1, regprofit = 50, reggold = 10 }
    local ties = Reader({ [7] = same, [8] = same, [9] = { cost = 1, regprofit = 60, reggold = 10 },
        [10] = { cost = 1, regprofit = 70 }, [11] = { cost = 1 }, [12] = { cost = 1 } })
    local first, second = tie[5], tie[6]
    local ordered = L.Ordered(L.Sort(tie, "regular", ties))
    eq(ordered[1].name, "Top", "equal gold: the higher profit first"); eq(ordered[2].name, "Abe", "then the name")
    eq(ordered[3].name, "Zed"); eq(ordered[4].name, "Mid"); ok(ordered[5] == first and ordered[6] == second, "full ties keep their order")
end

do
    local rows = Rows()
    local info = L.Sort(rows, "regular", Reader(K.Items(), { reggold = true }))
    eq(table.concat(info.setup, ","), "reggold", "an invalid source is named")
    eq(info.passed, 0); eq(info.evals[rows[2]].tier, T.SETUP); eq(info.counts[T.SETUP], 5)
    info = L.Sort(rows, "regular", { value = function() return 5 end })
    eq(table.concat(info.setup, ","), "regprofit,reggold", "no validity check: both sources are missing")
    info = L.Sort(rows, "regular", { valid = function() return true end })
    eq(table.concat(info.setup, ","), "regprofit,reggold", "no reader: setup, not an error")
    info = L.Sort(rows, "regular")
    eq(#info.setup, 2)
    eq(L.SetupText(info.setup), "Create the TSM custom sources regprofit, reggold. See /klh demand setup.")
    eq(L.Sort({}, "regular", Reader(K.Items())).complete, true)
end

do
    local reader = Reader(K.Items())
    local p = L.Profile("regular")
    local function Eval(id) return L.Eval(id, p, reader.value) end
    local F = ns.CraftDemand.Format
    local text, color = L.Status(Eval(2))
    eq(text, "passes"); eq(color, "green"); eq(L.Section(Eval(2)), "pass")
    text, color = L.Status(Eval(4)); eq(text, "fails"); eq(color, "red"); eq(L.Section(Eval(4)), "fail")
    text, color = L.Status(Eval(5)); eq(text, "no profit"); eq(color, "red"); eq(L.Section(Eval(5)), "loss")
    text, color = L.Status(Eval(6)); eq(text, "no cost"); eq(color, "grey"); eq(L.Section(Eval(6)), "nodata")
    eq(L.Section({ tier = T.SETUP }), "nodata"); eq(table.concat(L.SECTIONS, ","), "pass,fail,loss,nodata")
    eq(F.Money(1234567), "123g"); eq(F.Money(1000000), "100g"); eq(F.Money(999999), "100g", "never 100.0g")
    eq(F.Money(97000), "9.7g"); eq(F.Money(10000), "1.0g"); eq(F.Money(9999), "1.0g", "never 100s")
    eq(F.Money(4500), "45s"); eq(F.Money(100), "1s"); eq(F.Money(99.6), "1s"); eq(F.Money(12), "12c"); eq(F.Money(0), "0c")
    eq(F.Money(1), "1c", "never 0.0g"); eq(F.Money(-4500), "-45s"); eq(F.Money(-0.2), "0c")
    eq(F.Coins(283812), "28|cffffd70ag|r 38|cffc7c7cfs|r", "gold and silver from 1g up, the unit letters in TSM's coin colours")
    eq(F.Coins(10000), "1|cffffd70ag|r", "a zero lower part is left out"); eq(F.Coins(4512), "45|cffc7c7cfs|r 12|cffeda55fc|r")
    eq(F.Coins(4500), "45|cffc7c7cfs|r"); eq(F.Coins(12), "12|cffeda55fc|r"); eq(F.Coins(0), "0|cffeda55fc|r")
    eq(F.Coins(4512, "ff0000"), "|cffff000045|r|cffc7c7cfs|r |cffff000012|r|cffeda55fc|r", "a coloured amount keeps the coin letters, no nested codes")
    eq(F.Percent(0.456), "46%"); eq(F.Percent(0), "0%"); eq(F.Count(24.4), "24"); eq(F.Count(10), "10"); eq(F.Count(9.96), "10")
    eq(F.Count(5), "5"); eq(F.Count(2.5), "2.5"); eq(F.Count(0.1), "0.1"); eq(F.Count(0.05), "<0.1"); eq(F.Count(0), "<0.1")
    eq(F.Duration(3600), "1h"); eq(F.Duration(169200), "47h"); eq(F.Duration(172800), "2d 0h"); eq(F.Duration(342000), "3d 23h")
    eq(F.NONE, "-")

    local lines = K.Flat(L.TipLines(p, Eval(2)))
    eq(table.concat(lines, "\n"), table.concat({ "KLH Demand = Regular (passes[green])", "  Gold per day = $300000",
        "  Crafting cost = $100000 ($300000[green] profit[green])", "  Sale rate = 50%", "  Sold per day = 20" }, "\n"),
        "a header and label/value pairs, no sentences")
    eq(L.TipLines(p, Eval(2))[1].leftColor, "gold"); eq(L.TipLines(p, Eval(2))[2].leftColor, nil, "labels are white")
    lines = K.Flat(L.TipLines(p, Eval(4)))
    eq(table.concat(lines, "\n"), table.concat({ "KLH Demand = Regular (fails[red])", "  Crafting cost = $20000 ($5000[green] profit[green])",
        "  Sale rate = 25%", "  Sold per day = 2.5" }, "\n"), "without TSM's saved text the gate is not named, and no gold a day")
    lines = K.Flat(L.TipLines(p, Eval(5)))
    eq(table.concat(lines, "\n"), table.concat({ "KLH Demand = Regular (no profit[red])", "  Crafting cost = $50000 (no profit[red])",
        "  Sale rate = 50%", "  Sold per day = 20" }, "\n"))
    lines = K.Flat(L.TipLines(p, Eval(6)))
    eq(table.concat(lines, "\n"), "KLH Demand = Regular (no cost[grey])")
    local quiet = L.Eval(1, p, function(source) return source == "crafting" and 700 or nil end)
    eq(quiet.tier, T.LOSS); eq(quiet.noSales, true, "a cost but no sale rate value at all"); eq(L.Status(quiet), "no sales data")
    eq(L.Section(quiet), "nodata")
    lines = K.Flat(L.TipLines(p, quiet))
    eq(lines[1], "KLH Demand = Regular (no sales data[grey])"); eq(#lines, 2)
    eq(Eval(5).noSales, nil, "a sale rate without a profit is no profit"); eq(Eval(4).noSales, nil); eq(Eval(6).noSales, nil)
    lines = K.Flat(L.TipLines(p, { tier = T.UNKNOWN, missing = 21, cost = 5, saleRate = 1 }))
    eq(lines[2], "  Missing price = item 21"); eq(#lines, 2, "a missing price and nothing else")
    lines = K.Flat(L.TipLines(p, { tier = T.UNKNOWN, missing = 21 }, function(id) return "Name" .. id end))
    eq(lines[2], "  Missing price = Name21")
    local fail = { key = "saleRate", label = "Sale rate", kind = "percent", value = 0.08, needs = 0.3 }
    local failing = { tier = T.FAIL, profit = 100, cost = 50, saleRate = 0.08, soldPerDay = 9, fail = fail }
    lines = K.Flat(L.TipLines(p, failing))
    eq(lines[1], "KLH Demand = Regular (fails[red])"); eq(lines[3], "  Sale rate = 8%[red] (needs 30%)")
    eq(lines[2], "  Crafting cost = $50 ($100[green] profit[green])"); eq(lines[4], "  Sold per day = 9"); eq(#lines, 4)
    failing.fail = { key = "profit", label = "Profit", kind = "gold", value = 100, needs = 10000 }
    lines = K.Flat(L.TipLines(p, failing))
    eq(lines[2], "  Profit = $100[red] (needs $10000)", "a failing profit replaces the cost line"); eq(#lines, 4)
    failing.fail = { key = "soldPerDay", label = "Sold per day", kind = "count", value = 0, needs = 0.5 }
    failing.soldPerDay = nil
    eq(K.Flat(L.TipLines(p, failing))[4], "  Sold per day = <0.1[red] (needs 0.5)", "a failing value TSM gave no number for is still shown")
    failing.fail = { label = "dbminbuyout", value = 12, needs = 40.5 }
    lines = K.Flat(L.TipLines(p, failing))
    eq(lines[1], "KLH Demand = Regular (fails[red])"); eq(lines[4], "  dbminbuyout = 12[red] (needs 41)", "a gate with no line of its own comes last")
    failing.fail = { key = "saleRate", label = "Sale rate", kind = "percent", value = 0 }
    eq(K.Flat(L.TipLines(p, failing))[3], "  Sale rate = 0%[red]", "no requirement value: the value alone")
    eq(table.concat(K.Flat(L.TipLines(p, { tier = T.SETUP })), "\n"), "KLH Demand = Regular (setup needed[grey])", "one line without valid sources")
end

do
    local rows = Rows()
    local reader = Reader(K.Items())
    local lines = L.SummaryLines(L.Sort(rows, "high", reader))
    eq(lines[1], "High volume: 3 of 5 recipes pass"); eq(lines[2], "  1. Best  120g/day, 31.0g profit"); eq(lines[3], "  2. Good  32.0g/day, 8.2g profit")
    eq(lines[4], "  3. Miss  2.0g/day, 52s profit"); eq(lines[5], "High volume others: 0 fail a gate, 1 no profit, 1 not in TSM"); eq(#lines, 5)
    lines = L.SummaryLines(L.Sort(rows, "premium", reader))
    eq(lines[1], "Premium: 1 of 5 recipes pass"); eq(lines[2], "  1. Best  15.0g/day, 30.0g profit")
    eq(lines[3], "Premium others: 2 fail a gate, 1 no profit, 1 not in TSM")

    local many, items = {}, {}
    for i = 1, 8 do
        many[i] = { "R" .. i, i }
        items[i] = { cost = 1, regprofit = 10, reggold = i * 10000 }
    end
    many = K.Entries(many)
    reader = Reader(items, { hvgold = true })
    lines = L.SummaryLines(L.Sort(many, "high", reader))
    eq(table.concat(lines, "|"), "High volume: Create the TSM custom sources hvgold. See /klh demand setup.")
    lines = L.SummaryLines(L.Sort(many, "regular", reader))
    eq(lines[1], "Regular: 8 of 8 recipes pass"); eq(lines[2], "  1. R8  8.0g/day, 10c profit"); eq(lines[6], "  5. R4  4.0g/day, 10c profit")
    eq(lines[7], "Regular others: 0 fail a gate, 0 no profit, 0 not in TSM", "the top five only"); eq(#lines, 7)
    many[8].group, many[6].group, many[5].group, many[3].group, many[2].group = 310, 310, 310, 44, 44
    lines = L.SummaryLines(L.Sort(many, "regular", reader))
    eq(lines[1], "Regular: 8 of 8 recipes pass")
    eq(lines[2], "  1. R8  8.0g/day, 10c profit (or 2 others on the same cooldown)", "one line for a shared cooldown, its best recipe")
    eq(lines[3], "  2. R7  7.0g/day, 10c profit"); eq(lines[4], "  3. R4  4.0g/day, 10c profit")
    eq(lines[5], "  4. R3  3.0g/day, 10c profit (or 1 other on the same cooldown)"); eq(lines[6], "  5. R1  1.0g/day, 10c profit"); eq(#lines, 7)
end

do
    local texts = { netprice = "95%safeprice", regprofit = "NetPrice - crafting - 0.3 * first(vendorsell, 0)",
        reggold = "ifgte(regprofit, max(1g, 15%crafting), max(1, regprofit * 2))", premprofit = "regprofit",
        odd = "mycrafting + crafting2 + crafting_x + 20g", loop = "loop + 1", deep = "a1", a1 = "a2", a2 = "a3", a3 = "a4", a4 = "a5",
        a5 = "a6", a6 = "crafting", empty = "", number = 5 }
    eq(L.WithCost("regprofit", texts, 1234.4), "netprice - 1234 - 0.3 * first(vendorsell, 0)", "crafting becomes whole copper")
    eq(L.WithCost("reggold", texts, 500),
        "ifgte((netprice - 500 - 0.3 * first(vendorsell, 0)), max(1g, 15%500), max(1, (netprice - 500 - 0.3 * first(vendorsell, 0)) * 2))",
        "the profit source is inlined, a source without crafting keeps its name, and crafting inside 15%crafting replaced")
    eq(L.WithCost("premprofit", texts, 500), "(netprice - 500 - 0.3 * first(vendorsell, 0))", "a source that only names another")
    eq(ns.CraftDemand.Strings.Inlined("premprofit", texts), "((95%safeprice) - crafting - 0.3 * first(vendorsell, 0))", "the signature still inlines every source")
    eq(L.WithCost("odd", texts, 7), "mycrafting + crafting2 + crafting_x + 20g", "names that merely contain crafting, and money, are left alone")
    eq(L.WithCost("regprofit", texts, 0.2), "netprice - 1 - 0.3 * first(vendorsell, 0)", "never a cost of zero")
    eq(L.WithCost("loop", texts, 5), nil, "a source that names itself"); eq(L.WithCost("deep", texts, 5), nil, "nesting past the limit")
    eq(L.WithCost("a2", texts, 5), "((((5))))")
    eq(L.WithCost("missing", texts, 5), nil, "missing text"); eq(L.WithCost("empty", texts, 5), nil); eq(L.WithCost("number", texts, 5), nil)
    eq(L.WithCost("regprofit", nil, 5), nil); eq(L.WithCost("regprofit", texts, 0), nil); eq(L.WithCost("regprofit", texts, nil), nil)
    eq(L.WithCost(nil, texts, 5), nil); eq(texts.regprofit, "NetPrice - crafting - 0.3 * first(vendorsell, 0)", "the texts are not changed")

    local M = ns.CraftDemand.Materials
    local prices = { [20] = 300, [21] = 1000, [23] = 0 }
    local function Price(source, id) return source == "matprice" and prices[id] or nil end
    local function Made(quantity, reagents)
        return { 1, 197, 6, quantity, "Made", reagents }
    end
    local two = { 20, 3, 21, 1 }
    local mats = { [20] = { matprice = 300 }, [21] = { matprice = 1000 }, [22] = { mydefault = 50, vendorbuy = 40 } }
    eq(M.Recipe(Made(1, two), Price), "(3 * matprice(i:20) + 1 * matprice(i:21))", "count x matprice over the direct reagents, for TSM to add")
    eq(K.Fold(M.Recipe(Made(1, two), Price), mats), "1900")
    eq(M.Recipe(Made(2, two), Price), "((3 * matprice(i:20) + 1 * matprice(i:21)) / 2)", "a recipe that makes two: per item")
    eq(K.Fold(M.Recipe(Made(2, two), Price), mats), "950")
    local amount, missing = M.Recipe(Made(1, { 20, 3, 22, 1 }), Price)
    eq(amount, nil); eq(missing, 22, "a reagent without a matprice is named")
    amount, missing = M.Recipe(Made(1, { 23, 1 }), Price)
    eq(amount, nil); eq(missing, 23, "a price of zero is no price")
    eq(M.Recipe(Made(nil, two), Price), nil, "no output quantity"); eq(M.Recipe(Made(1, {}), Price), nil, "no reagents")
    eq(M.Recipe(Made(1, { 20 }), Price), nil); eq(M.Recipe(Made(1, { "x", 1 }), Price), nil)
    eq(M.Recipe({ 1, 197, 6, 1 }, Price), nil); eq(M.Recipe(nil, Price), nil); eq(M.Recipe(Made(1, two), nil), nil)
    eq(L.MATERIAL, "matprice")
    local cheapest = M.Cost({ Made(1, two), Made(4, two), Made(1, { 22, 1 }) }, Price)
    eq(cheapest, "min((3 * matprice(i:20) + 1 * matprice(i:21)), ((3 * matprice(i:20) + 1 * matprice(i:21)) / 4))",
        "TSM picks the cheapest recipe of an item that can be priced")
    eq(K.Fold(cheapest, mats), "475")
    amount, missing = M.Cost({ Made(1, { 22, 1 }), Made(1, { 23, 1 }) }, Price)
    eq(amount, nil); eq(missing, 22, "none priced: the first missing reagent"); eq(M.Cost(nil, Price), nil)
    eq(M.Cost({ Made(1, { 20, 1 }) }, Price), "(1 * matprice(i:20))", "one recipe needs no min")
    local function Bound(id) return id == 22 or id == 21 end
    local text, lacks, farmed = M.Recipe(Made(1, { 20, 3, 22, 5 }), Price, nil, nil, nil, Bound)
    eq(text, "(3 * matprice(i:20))", "a bound material without a price is farmed: the rest is summed"); eq(lacks, nil); eq(farmed, 22)
    text, lacks, farmed = M.Recipe(Made(1, two), Price, nil, nil, nil, Bound)
    eq(text, "(3 * matprice(i:20) + 1 * matprice(i:21))", "a bound material with a price keeps it"); eq(lacks, nil); eq(farmed, nil)
    text, lacks = M.Recipe(Made(1, { 22, 1 }), Price, nil, nil, nil, Bound)
    eq(text, nil, "only farmed materials: no cost"); eq(lacks, 22)
    eq(select(2, M.Recipe(Made(1, { 20, 1, 23, 1 }), Price, nil, nil, nil, Bound)), 23, "an unbound material without a price still blocks")
    text, lacks, farmed = M.Cost({ Made(1, { 23, 1 }), Made(2, { 20, 3, 22, 1 }) }, Price, nil, nil, nil, Bound)
    eq(text, "((3 * matprice(i:20)) / 2)"); eq(lacks, nil, "the priced recipe wins over the blocked one"); eq(farmed, 22)
    local function Default(source, id)
        if source == "matprice" then return prices[id] end
        if source == "mydefault" then return id == 22 and 50 or 7 end
    end
    eq(M.Recipe(Made(1, { 20, 3, 22, 2 }), Default, "mydefault"), "(3 * matprice(i:20) + 2 * (mydefault(i:22)))",
        "a reagent TSM has no matprice for: the default material cost, for that material")
    eq(K.Fold(M.Recipe(Made(1, { 20, 3, 22, 2 }), Default, "mydefault"), mats), "1000")
    eq(M.Recipe(Made(1, two), Default, "mydefault"), "(3 * matprice(i:20) + 1 * matprice(i:21))", "matprice wins where TSM has one")
    amount, missing = M.Recipe(Made(1, { 23, 1 }), Price, "mydefault")
    eq(amount, nil); eq(missing, 23, "no price from either")
    eq(M.Cost({ Made(1, { 22, 2 }) }, Default, ""), nil, "an empty default text is no default")
    eq(M.ForItem("min(VendorBuy, max(dbminbuyout, dbmarket))", 22), "min(vendorbuy(i:22), max(dbminbuyout(i:22), dbmarket(i:22)))",
        "every source of the default text asks for the material")
    eq(M.ForItem("first(dbmarket(i:5), 95%dbmarket, 1g)", 22), "first(dbmarket(i:5), 95%dbmarket(i:22), 1g)", "a source with its own item and money stay")
    eq(M.ForItem("dbmarket(baseitem)", 22), "dbmarket(baseitem)"); eq(M.ForItem(nil, 22), nil); eq(M.ForItem("x", nil), nil)
    eq(M.Price(22, Default, "mydefault", nil, function() return false end), "50", "a default text TSM rejects per material: its value")
    local reads = 0
    local function Counted(source, id) reads = reads + 1 return Default(source, id) end
    local memo = {}
    eq(M.Cost({ Made(1, { 22, 2 }), Made(2, { 22, 4, 23, 1 }) }, Counted, "mydefault", memo), "min((2 * (mydefault(i:22))), ((4 * (mydefault(i:22)) + 1 * (mydefault(i:23))) / 2))")
    eq(reads, 4, "each material is read once a scan"); eq(memo[23], "(mydefault(i:23))")
    eq(M.Recipe(Made(1, { 22, 1 }), Counted, "mydefault", memo), "(1 * (mydefault(i:22)))"); eq(reads, 4, "a later recipe reuses it")
    local none = {}
    eq(M.Recipe(Made(1, { 23, 1 }), Counted, nil, none), nil); eq(none[23], false)
    eq(M.Recipe(Made(1, { 23, 1 }), Counted, nil, none), nil); eq(reads, 5, "a missing price is not asked again")

    local p = L.Profile("regular")
    local simple = { regprofit = "netprice - crafting", reggold = "regprofit * 2" }
    local asked = {}
    local function Value(answers, known)
        return function(source, id)
            asked[#asked + 1] = source
            local folded = K.Fold(source, known)
            return answers[source] or answers[folded] or tonumber(folded), id
        end
    end
    local e = L.Eval(6, p, Value({ ["(netprice - 400) * 2"] = 1200, ["netprice - 400"] = 600 }), { texts = simple, amount = 400.4 })
    eq(e.tier, T.PASS); eq(e.gold, 1200); eq(e.profit, 600); eq(e.cost, 400); eq(e.learned, false)
    e = L.Eval(6, p, Value({ ["netprice - 400"] = 600 }), { texts = simple, amount = 400 })
    eq(e.tier, T.FAIL); eq(e.learned, false)
    e = L.Eval(6, p, Value({}), { texts = simple, amount = 400 })
    eq(e.tier, T.LOSS, "a material cost without a profit")
    asked = {}
    e = L.Eval(6, p, Value({ crafting = 900, reggold = 5 }), { texts = simple, amount = 400 })
    eq(e.cost, 900, "TSM's own crafting cost wins"); eq(e.learned, true); eq(#asked, 5, "and no built string is evaluated")
    eq(L.Eval(6, p, Value({}), { texts = { regprofit = "x" }, amount = 400 }).tier, T.UNKNOWN, "a missing text")
    eq(L.Eval(6, p, Value({}), { texts = simple }).tier, T.UNKNOWN, "no cost"); eq(L.Eval(6, p, Value({}), nil).tier, T.UNKNOWN)
    local checked = {}
    local function Valid(bad) return function(s) checked[#checked + 1] = s return s ~= bad end end
    e = L.Eval(6, p, Value({}), { texts = simple, amount = 400, valid = Valid("netprice - 400") })
    eq(e.tier, T.UNKNOWN, "a built string TSM rejects")
    checked = {}
    e = L.Eval(6, p, Value({ ["(netprice - 400) * 2"] = 1200, ["netprice - 400"] = 600 }), { texts = simple, amount = 400, valid = Valid("") })
    eq(e.tier, T.PASS); eq(#checked, 0, "a built string TSM gave a value for is not parsed again")
    e = L.Eval(6, p, Value({ ["netprice - 400"] = 600 }), { texts = simple, amount = 400, valid = Valid("") })
    eq(e.tier, T.FAIL); eq(table.concat(checked, ","), "(netprice - 400) * 2", "only the string without a value is checked")
    e = L.Eval(6, p, Value({ ["(netprice - 400) * 2"] = 1200, ["netprice - 400"] = 600 }), { texts = simple, amount = 400, knows = function() return true end })
    eq(e.tier, T.PASS, "a known recipe without a TSM crafting value is priced from its materials"); eq(e.cost, 400)
    eq(e.learned, true, "and counts as learned")
    local asks = 0
    e = L.Eval(6, p, Value({ crafting = 900, reggold = 5 }), { texts = simple, amount = 400, knows = function() asks = asks + 1 return false end })
    eq(e.learned, true, "a TSM crafting value is learned whatever the spellbook says"); eq(asks, 0, "and the spellbook is not asked")
    eq(L.Learned(nil, { 1 }, function(r) return r[1] == 1 end), true); eq(L.Learned(nil, nil, nil), false); eq(L.Learned(5, nil, nil), true)
    local AMOUNT = "(2 * (mydefault(i:22)))"
    local function Asked(source)
        for _, s in ipairs(asked) do if s == source then return true end end
        return false
    end
    asked = {}
    e = L.Eval(6, p, Value({ mydefault = 200, ["(netprice - 400) * 2"] = 1200, ["netprice - 400"] = 600 }, { [22] = { mydefault = 200 } }),
        { texts = simple, recipes = { Made(1, { 22, 2 }) }, matCost = "mydefault" })
    eq(Asked(AMOUNT), false, "a priced row sends no bare material cost string to TSM")
    asked = {}
    local lossy = L.Eval(6, p, Value({ mydefault = 200, ["0 - (netprice - ((2 * (mydefault(i:22)))))"] = 50 }, { [22] = { mydefault = 200 } }),
        { texts = simple, recipes = { Made(1, { 22, 2 }) }, matCost = "mydefault" })
    eq(lossy.tier, T.LOSS); eq(lossy.loss, 50); eq(lossy.cost, nil); eq(Asked(AMOUNT), false, "nor a row whose loss TSM gives")
    asked = {}
    lossy = L.Eval(6, p, Value({ mydefault = 200 }, { [22] = { mydefault = 200 } }), { texts = simple, recipes = { Made(1, { 22, 2 }) }, matCost = "mydefault" })
    eq(lossy.tier, T.LOSS, "without a loss the cost decides the tier"); eq(lossy.cost, 400); eq(Asked(AMOUNT), true)
    eq(e.cost, nil, "a priced row leaves its material cost for the tooltip"); eq(e.tier, T.PASS); eq(e.learned, false); eq(e.farmed, nil)
    local defaultCtx = { texts = simple, recipes = { Made(1, { 22, 2 }) }, matCost = "mydefault" }
    asked = {}
    eq(L.ReadCost(e, 6, Value({ mydefault = 200 }, { [22] = { mydefault = 200 } }), defaultCtx), 400, "the default material cost reaches the tooltip")
    eq(e.cost, 400); eq(e.costRead, true)
    local before = #asked
    eq(L.ReadCost(e, 6, Value({}), defaultCtx), 400, "read once per eval"); eq(#asked, before)
    local only22 = Value({ ["(netprice - 400) * 2"] = 1200, ["netprice - 400"] = 600 }, { [22] = { mydefault = 200 } })
    local function Farm(source, id)
        if source == "mydefault" then return id == 22 and 200 or nil end
        return only22(source, id)
    end
    e = L.Eval(6, p, Farm, { texts = simple, recipes = { Made(1, { 22, 2, 24, 3 }) }, matCost = "mydefault", bound = function(id) return id == 24 end })
    eq(e.tier, T.PASS); eq(e.farmed, 24)
    eq(L.ReadCost(e, 6, Farm, { texts = simple, recipes = { Made(1, { 22, 2, 24, 3 }) }, matCost = "mydefault", bound = function(id) return id == 24 end }), 400,
        "a farmed material is left out of the cost")
    local lines = K.Flat(L.TipLines(p, e, function(id) return "Name" .. id end))
    ok(table.concat(lines, "|"):find("Not counted = Name24 (binds when picked up, farm it)", 1, true), "the tooltip names the farmed material")

    local rows = K.Entries({ { "Made", 6, 197, { Made(2, { 20, 2, 21, 1 }), Made(1, { 20, 9 }) } }, { "None", 7, 197, { Made(1, { 22, 1 }) } },
        { "Known", 2 } })
    local calls = 0
    local items = K.Items()
    items[20], items[21], items[7] = { matprice = 300 }, { matprice = 200 }, {}
    local reader = Reader(items)
    reader.api.eval = function(source) return source == "(netprice - 400) * 2" and 99 or source == "netprice - 400" and 50 or nil end
    reader.texts = function()
        calls = calls + 1
        return simple
    end
    local info = L.Sort(rows, "regular", reader)
    local ordered = L.Ordered(info)
    eq(ordered[1].name, "Known"); eq(ordered[2].name, "Made"); eq(info.evals[rows[1]].tier, T.PASS); eq(info.evals[rows[2]].tier, T.UNKNOWN)
    eq(L.ReadCost(info.evals[rows[1]], 6, info.value, L.Context(info, rows[1].recipes)), 400, "(2 x 300 + 200) / 2, the cheaper of the item's two recipes"); eq(info.evals[rows[2]].missing, 22)
    eq(L.TipLines(L.Profile("regular"), info.evals[rows[2]])[2].right[1].text, "item 22")
    eq(L.TipLines(L.Profile("regular"), info.evals[rows[2]], function(id) return "Name" .. id end)[2].right[1].text, "Name22")
    eq(info.known, 2); eq(calls, 1, "the saved texts are fetched once per scan")
end

do
    local items = K.Items()
    items[20], items[22], items[7] = { matprice = 300 }, { mydefault = 50 }, {}
    local reader = Reader(items)
    reader.api.eval = function(source) return source == "(netprice - 400) * 2" and 99 or source == "netprice - 400" and 50 or nil end
    reader.texts = function() return { regprofit = "netprice - crafting", reggold = "regprofit * 2" } end
    local defaults, seen = 0, {}
    reader.matCost = function()
        defaults = defaults + 1
        return "mydefault"
    end
    reader.knows = function(recipes)
        local name = type(recipes) == "table" and recipes[1][5] or "none"
        seen[#seen + 1] = name
        return name == "Fresh"
    end
    local fresh = { 1, 197, 7, 1, "Fresh", { 20, 1, 22, 2 } }
    local rows = K.Entries({ { "Fresh", 7, 197, { fresh } }, { "Known", 2 } })
    local info = L.Sort(rows, "regular", reader)
    local e = info.evals[rows[1]]
    eq(L.ReadCost(e, 7, info.value, L.Context(info, rows[1].recipes)), 400, "300 + 2 x the default material cost of a reagent TSM has no matprice for"); eq(e.tier, T.PASS)
    eq(e.learned, true, "the spellbook knows it"); eq(info.evals[rows[2]].learned, true)
    eq(table.concat(seen, ","), "Fresh", "asked once per row without a TSM crafting value"); eq(defaults, 1, "the default text is fetched once per scan")
    reader.matCost, reader.knows = nil, nil
    e = L.Sort(rows, "regular", reader).evals[rows[1]]
    eq(e.tier, T.UNKNOWN, "without the default material cost text"); eq(e.missing, 22); eq(e.learned, false)
end

do
    local S = ns.CraftDemand.Strings
    local SHIPPED = {
        hvgold = "ifgte(dbregionsalerate, 0.4, ifgte(dbregionsoldperday, 20, ifgte(hvprofit, max(1c, 0.05 * crafting), max(1, hvprofit * min(10 * dbregionsalerate, 0.2 * dbregionsoldperday)))))",
        reggold = "ifgte(dbregionsalerate, 0.3, ifgte(dbregionsoldperday, 5, ifgte(regprofit, max(1g, 0.15 * crafting), max(1, regprofit * min(2 * dbregionsalerate, 0.2 * dbregionsoldperday)))))",
        premgold = "ifgte(dbregionsalerate, 0.2, ifgte(dbregionsoldperday, 0.5, ifgte(premprofit, max(20g, 0.1 * crafting), max(1, premprofit * min(dbregionsalerate, 0.2 * dbregionsoldperday)))))",
    }
    local function Flat(gates)
        local out = {}
        for i, g in ipairs(gates) do out[i] = g.op .. ":" .. g.left .. ":" .. g.right end
        return table.concat(out, " | ")
    end
    eq(Flat(L.Gates(SHIPPED.hvgold)), "ifgte:dbregionsalerate:0.4 | ifgte:dbregionsoldperday:20 | ifgte:hvprofit:max(1c, 0.05 * crafting)")
    eq(Flat(L.Gates(SHIPPED.reggold)), "ifgte:dbregionsalerate:0.3 | ifgte:dbregionsoldperday:5 | ifgte:regprofit:max(1g, 0.15 * crafting)")
    eq(Flat(L.Gates(SHIPPED.premgold)), "ifgte:dbregionsalerate:0.2 | ifgte:dbregionsoldperday:0.5 | ifgte:premprofit:max(20g, 0.1 * crafting)")
    eq(Flat(L.Gates("  IfGTE ( DBRegionSaleRate ,0.3,\n IFLT(min(a, max(b, c)), first(x, 0) ,  regprofit ) )  ")),
        "ifgte:dbregionsalerate:0.3 | iflt:min(a, max(b, c)):first(x, 0)", "whitespace, upper case, nested calls and their commas")
    eq(Flat(L.Gates("ifgt(a, b, iflte(c, d, 5))")), "ifgt:a:b | iflte:c:d")
    eq(#L.Gates("max(1, regprofit)"), 0, "no chain"); eq(#L.Gates("regprofit * 2"), 0); eq(#L.Gates(""), 0); eq(#L.Gates(nil), 0)
    eq(#L.Gates("ifeq(a, b, c)"), 0, "only the four ordered checks"); eq(#L.Gates("ifgte(a, b, c) + 1"), 0, "a check inside a larger string")
    eq(Flat(L.Gates("ifgte(a, b, ifgte(c, d, e, f))")), "ifgte:a:b", "a check with a false branch ends the chain")
    eq(#L.Gates("ifgte(a, b)"), 0); eq(#L.Gates("ifgte(a, b, c"), 0, "unbalanced")

    local function Value(answers, asked)
        return function(source, id)
            if asked then asked[#asked + 1] = source .. "|" .. id end
            return answers[source]
        end
    end
    local asked = {}
    local f = S.Failed("reggold", SHIPPED, 7, Value({ ["(dbregionsalerate) * 1000"] = 500, ["(0.3) * 1000"] = 300,
        ["(dbregionsoldperday) * 1000"] = 2500, ["(5) * 1000"] = 5000 }, asked))
    eq(f.expression, "dbregionsoldperday", "the first check that does not hold"); eq(f.value, 2.5); eq(f.needs, 5); eq(f.op, "ifgte")
    eq(table.concat(asked, ","), "(dbregionsalerate) * 1000|7,(0.3) * 1000|7,(dbregionsoldperday) * 1000|7,(5) * 1000|7",
        "both sides through TSM, scaled; later checks are not read")
    f = S.Failed("reggold", SHIPPED, 7, Value({ ["(0.3) * 1000"] = 300 }))
    eq(f.expression, "dbregionsalerate"); eq(f.value, 0, "a side TSM gives no value for fails at zero"); eq(f.needs, 0.3)
    f = S.Failed("reggold", SHIPPED, 7, Value({}))
    eq(f.value, 0); eq(f.needs, nil)
    local all = { ["(dbregionsalerate) * 1000"] = 500, ["(0.3) * 1000"] = 300, ["(dbregionsoldperday) * 1000"] = 9000, ["(5) * 1000"] = 5000,
        ["(regprofit) * 1000"] = 4000000, ["(max(1g, 0.15 * crafting)) * 1000"] = 10000000 }
    f = S.Failed("reggold", SHIPPED, 7, Value(all))
    eq(f.expression, "regprofit"); eq(f.value, 4000); eq(f.needs, 10000)
    all["(regprofit) * 1000"] = 10000000
    eq(S.Failed("reggold", SHIPPED, 7, Value(all)), nil, "every check holds: none to name")
    all["(max(1g, 0.15 * crafting)) * 1000"] = nil
    eq(S.Failed("reggold", SHIPPED, 7, Value(all)), nil, "a requirement without a value cannot be judged")
    eq(S.Failed("reggold", { reggold = "iflt(dbminbuyout, 40, 1)" }, 7, Value({ ["(dbminbuyout) * 1000"] = 50000, ["(40) * 1000"] = 40000 })).op, "iflt")
    eq(S.Failed("reggold", { reggold = "iflt(dbminbuyout, 40, 1)" }, 7, Value({ ["(dbminbuyout) * 1000"] = 30000, ["(40) * 1000"] = 40000 })), nil)
    eq(S.Failed("missing", SHIPPED, 7, Value({})), nil); eq(S.Failed("reggold", nil, 7, Value({})), nil); eq(S.Failed("reggold", SHIPPED, 7, nil), nil)
    eq(S.Failed("reggold", { reggold = "regprofit * 2" }, 7, Value({})), nil, "no chain: nothing to name")

    local texts = { netprice = "95%safeprice", regprofit = "netprice - crafting", reggold = SHIPPED.reggold }
    asked = {}
    f = S.Failed("reggold", texts, 7, Value({ ["(dbregionsalerate) * 1000"] = 500, ["(0.3) * 1000"] = 300, ["(dbregionsoldperday) * 1000"] = 9000,
        ["(5) * 1000"] = 5000, ["((netprice - 400)) * 1000"] = 600000, ["(max(1g, 0.15 * 400)) * 1000"] = 10000000 }, asked), 400)
    eq(f.expression, "regprofit", "with a material cost the sources reaching crafting are inlined and crafting replaced"); eq(f.value, 600); eq(f.needs, 10000)
    eq(asked[#asked], "(max(1g, 0.15 * 400)) * 1000|7"); eq(S.Failed("reggold", texts, 7, Value({}), 0), nil, "no usable cost")
    asked = {}
    f = S.Failed("reggold", texts, 7, Value({ ["(dbregionsalerate) * 1000"] = 500, ["(0.3) * 1000"] = 300, ["(dbregionsoldperday) * 1000"] = 9000,
        ["(5) * 1000"] = 5000, ["(max(1g, 0.15 * 400)) * 1000"] = 10000000 }, asked), 400, { regprofit = 600 })
    eq(f.value, 600, "a side whose value is known is not asked again"); eq(f.needs, 10000)
    for _, source in ipairs(asked) do eq(source:find("netprice", 1, true), nil, "no profit text built for the known side") end

    local p = L.Profile("regular")
    local function Tsm(answers)
        return function(source) return answers[source] end
    end
    local e = L.Eval(7, p, Tsm({ regprofit = 4000, crafting = 900, ["dbregionsalerate * 1000"] = 80, ["(dbregionsalerate) * 1000"] = 80,
        ["(0.3) * 1000"] = 300 }), { texts = SHIPPED })
    eq(e.tier, T.FAIL); eq(e.fail.key, "saleRate"); eq(e.fail.label, "Sale rate"); eq(e.fail.kind, "percent"); eq(e.fail.value, 0.08)
    eq(L.Status(e), "fails"); eq(K.Flat(L.TipLines(p, e))[3], "  Sale rate = 8%[red] (needs 30%)")
    all["(regprofit) * 1000"], all["(max(1g, 0.15 * crafting)) * 1000"] = 4000000, 10000000
    all.regprofit, all.crafting = 4000, 900
    e = L.Eval(7, p, Tsm(all), { texts = SHIPPED })
    eq(e.fail.key, "profit"); eq(e.fail.label, "Profit")
    eq(K.Flat(L.TipLines(p, e))[2], "  Profit = $4000[red] (needs $10000)")
    e = L.Eval(7, p, Tsm({ regprofit = 4000, crafting = 900, ["(dbminbuyout) * 1000"] = 50000, ["(40) * 1000"] = 40000 }),
        { texts = { reggold = "iflt(DBMinBuyout, 40, regprofit)" } })
    eq(e.fail.key, nil); eq(e.fail.label, "dbminbuyout", "another expression is named by its text")
    eq(e.potential, 4000, "the chain's result, as TSM values it, is the gold a day it would earn")
    eq(K.Flat(L.TipLines(p, e))[2], "  Gold per day = $4000 (if it passed)[grey]")
    eq(K.Flat(L.TipLines(p, e))[4], "  dbminbuyout = 50[red] (needs 40)")
    eq(S.Result("reggold", { reggold = "iflt(DBMinBuyout, 40, ifgt(a, b, max(1, regprofit * 2)))" }), "max(1, regprofit * 2)", "the innermost result")
    eq(S.Result("reggold", { reggold = "ifgt(a, b, mine * crafting)", mine = "dbmarket" }, 400), "mine * 400", "with a cost, a source without crafting keeps its name")
    eq(S.Result("reggold", { reggold = "regprofit * 2" }), nil, "no chain, no result"); eq(S.Result("reggold", {}), nil); eq(S.Result("reggold", nil), nil)
    eq(S.Result("reggold", { reggold = "ifgt(a, b, x)" }, 0), nil, "no usable cost")
    local asks = {}
    local cooled = L.Eval(7, p, function(source) asks[#asks + 1] = source; return ({ regprofit = 4000, crafting = 900, ["regprofit * 9"] = 36000 })[source] end,
        { texts = { reggold = "ifgt(dbminbuyout, 40, regprofit * 9)" }, recipes = { { 1, 171, 7, 1, "Cooled", { 20, 2 }, 86400 } } })
    eq(cooled.tier, T.FAIL); eq(cooled.potential, 4000, "a cooldown caps it like a passing row's gold a day")
    local before = L.Before({ name = "b" }, { name = "a" }, { tier = T.FAIL, profit = 1, potential = 9 }, { tier = T.FAIL, profit = 5, potential = 2 })
    eq(before, true, "failing rows order by what they would earn")
    eq(L.Before({}, {}, { tier = T.FAIL, profit = 1, potential = 9 }, { tier = T.PASS, gold = 1 }), false, "and never above a passing row")
    e = L.Eval(7, p, Tsm({ regprofit = 4000, crafting = 900 }), { texts = { reggold = "regprofit * 2" } })
    eq(e.fail, nil); eq(L.Status(e), "fails", "no gate identified")
    eq(L.Eval(7, p, Tsm({ regprofit = 4000, crafting = 900 }), nil).fail, nil, "no saved text")
    eq(L.Eval(7, p, Tsm({ reggold = 5, regprofit = 4000, crafting = 900 }), { texts = SHIPPED }).fail, nil, "a passing row names no gate")
end

do
    local C = ns.CraftDemand.Cooldown
    local p = L.Profile("regular")
    local function Recipe(quantity, reagents, cooldown) return { 1, 197, 9, quantity, "Moon", reagents, cooldown } end
    local function Tsm(answers)
        local items = setmetatable({}, { __index = function(_, n) return { matprice = answers["m" .. n] } end })
        return function(source, id)
            if source == "matprice" then return answers["m" .. id] end
            local folded = K.Fold(source, items)
            return answers[source] or answers[folded] or tonumber(folded)
        end
    end
    local moon = { Recipe(1, { 20, 2 }, 342000) }
    local e = L.Eval(9, p, Tsm({ reggold = 900000, regprofit = 413000, crafting = 5 }), { recipes = moon })
    eq(e.tier, T.PASS); eq(e.gold, 104337, "413000 x 1 x 86400 / 342000"); eq(e.capped, true); eq(e.cooldown, 342000)
    local lines = K.Flat(L.TipLines(p, e))
    eq(lines[2], "  Gold per day = $104337", "no cooldown suffix on the label"); eq(lines[#lines], "  Cooldown = 3d 23h")
    e = L.Eval(9, p, Tsm({ reggold = 50000, regprofit = 413000, crafting = 5 }), { recipes = moon })
    eq(e.gold, 50000, "TSM's value is already lower"); eq(e.capped, nil); eq(e.cooldown, 342000)
    eq(K.Flat(L.TipLines(p, e))[2], "  Gold per day = $50000")
    e = L.Eval(9, p, Tsm({ reggold = 900000, regprofit = 413000, crafting = 5 }), { recipes = { Recipe(1, { 20, 2 }) } })
    eq(e.gold, 900000, "no cooldown, no cap"); eq(e.capped, nil); eq(e.cooldown, nil)
    eq(L.Eval(9, p, Tsm({ reggold = 900000, regprofit = 413000, crafting = 5 }), nil).gold, 900000, "no recipe data")
    e = L.Eval(9, p, Tsm({ reggold = 900000, regprofit = 413000, crafting = 5 }), { recipes = { Recipe(2, { 20, 2 }, 342000) } })
    eq(e.gold, 208674, "a craft that makes two")
    e = L.Eval(9, p, Tsm({ reggold = 900000, regprofit = 1, crafting = 5 }), { recipes = moon })
    eq(e.gold, 1, "a passing recipe keeps at least one copper"); eq(e.tier, T.PASS)
    e = L.Eval(9, p, Tsm({ regprofit = 413000, crafting = 5 }), { recipes = moon })
    eq(e.tier, T.FAIL, "the cap never decides pass or fail"); eq(e.gold, nil); eq(e.cooldown, 342000); eq(e.capped, nil)
    local both = { Recipe(1, { 20, 2 }, 342000), Recipe(1, { 21, 1 }) }
    e = L.Eval(9, p, Tsm({ reggold = 900000, regprofit = 413000, crafting = 5, m21 = 10 }), { recipes = both })
    eq(e.gold, 900000, "a priced recipe without a cooldown makes the same item"); eq(e.cooldown, nil)
    e = L.Eval(9, p, Tsm({ reggold = 900000, regprofit = 413000, crafting = 5 }), { recipes = both })
    eq(e.gold, 104337, "the other recipe cannot be priced: the cooldown counts")
    local two = { Recipe(1, { 20, 1 }, 7200), Recipe(1, { 21, 1 }, 342000) }
    e = L.Eval(9, p, Tsm({ reggold = 900000, regprofit = 1000, crafting = 5, m20 = 50, m21 = 10 }), { recipes = two })
    eq(e.cooldown, 342000, "the cooldown of the cheaper recipe"); eq(e.gold, 253)
    e = L.Eval(9, p, Tsm({ reggold = 900000, regprofit = 1000, crafting = 5 }), { recipes = two })
    eq(e.cooldown, 7200, "neither priced: the shorter cooldown"); eq(e.gold, 12000)
    local simple = { regprofit = "netprice - crafting", reggold = "regprofit * 2" }
    e = L.Eval(9, p, Tsm({ m20 = 200, ["(netprice - 400) * 2"] = 900000, ["netprice - 400"] = 413000 }), { texts = simple, recipes = moon })
    eq(e.learned, false); eq(e.gold, 104337, "an unlearned cooldown recipe is capped too"); eq(e.capped, true)
    eq(C.Of(nil, function() end), nil); eq(C.Of({ Recipe(1, { 20, 1 }, 60) }, function() end), nil, "under an hour is no cooldown")

    local rows = K.Entries({ { "Moon", 9, 197, moon }, { "Plain", 2 } })
    local items = K.Items()
    items[9] = { cost = 5, regprofit = 413000, reggold = 900000 }
    local info = L.Sort(rows, "regular", Reader(items))
    eq(L.Ordered(info)[1].name, "Plain", "the list is ordered by the capped value: 10.4g under 30g"); eq(info.evals[rows[1]].gold, 104337)
end
