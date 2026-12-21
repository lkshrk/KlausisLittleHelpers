local _, ns = ...

ns.CraftDemand = ns.CraftDemand or {}
local D = ns.CraftDemand
local S = D.Strings
local F = D.Format
local M = D.Materials
local L = {}
D.Logic = L

L.TIER = { PASS = 4, FAIL = 3, LOSS = 2, UNKNOWN = 1, SETUP = 0 }
L.PROFILE_ORDER = { "high", "regular", "premium" }
L.COST = S.COST
L.WithCost = S.WithCost
L.Gates = S.Gates
L.MATERIAL = M.MATERIAL
L.SALE_RATE = "dbregionsalerate * 1000"
L.SOLD_PER_DAY = "dbregionsoldperday * 1000"
L.SUMMARY_TOP = 5
L.TIP_HEADER = "KLH Demand"
L.SECTIONS = { "pass", "fail", "loss", "nodata" }
L.SORTS = {}
for _, key in ipairs(L.PROFILE_ORDER) do
    L.SORTS[#L.SORTS + 1] = { key = key, label = D.Config.profiles[key].label }
end

local T = L.TIER
local SCALE = 1000
local NO_SALES = "no sales data"
local STATUS = {
    [T.PASS] = { "passes", "green" },
    [T.FAIL] = { "fails", "red" },
    [T.LOSS] = { "no profit", "red" },
    [T.UNKNOWN] = { "no cost", "grey" },
    [T.SETUP] = { "setup needed", "grey" },
}
local PROFIT = { key = "profit", label = "Profit", kind = "gold" }
local PROPERTIES = {
    dbregionsalerate = { key = "saleRate", label = "Sale rate", kind = "percent" },
    dbregionsoldperday = { key = "soldPerDay", label = "Sold per day", kind = "count" },
}

local function Num(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge and v or nil
end

local function Positive(v)
    return Num(v) and v > 0 and v or nil
end

local function Round(v)
    return math.floor(v + 0.5)
end

function L.Profile(sort)
    return type(sort) == "string" and D.Config.profiles[sort] or nil
end

function L.IsSort(sort)
    return L.Profile(sort) ~= nil
end

function L.Sources(sort)
    local p = L.Profile(sort)
    return p and { p.profit, p.gold } or {}
end

function L.AllSources()
    local out = {}
    for _, key in ipairs(L.PROFILE_ORDER) do
        for _, name in ipairs(L.Sources(key)) do out[#out + 1] = name end
    end
    return out
end

function L.Missing(sort, valid)
    local out = {}
    for _, name in ipairs(L.Sources(sort)) do
        if type(valid) ~= "function" or not valid(name) then out[#out + 1] = name end
    end
    return out
end

function L.SetupText(names)
    return ("Create the TSM custom sources %s. See /klh demand setup."):format(table.concat(names, ", "))
end

local function Amount(ctx, value)
    if ctx.amount then return ctx.amount end
    return M.Cost(ctx.recipes, value, ctx.matCost, ctx.prices, ctx.valid, ctx.bound)
end

local function CostOf(amount, itemID, value)
    local cost = type(amount) == "string" and Positive(Num(value(amount, itemID))) or Positive(Num(amount))
    return cost and Round(cost) or nil
end

-- The material cost text is sent to TSM only when the tier needs it; the tooltip reads it later through L.ReadCost.
local function FromMaterials(itemID, profile, value, ctx)
    local amount, missing, farmed = Amount(ctx, value)
    if not amount then return nil, nil, nil, missing end
    if Positive(Num(amount)) == nil and type(amount) ~= "string" then return nil end
    local gold = L.WithCost(profile.gold, ctx.texts, amount)
    local profit = L.WithCost(profile.profit, ctx.texts, amount)
    if not (gold and profit) then return nil end
    local g, p = Num(value(gold, itemID)), Num(value(profit, itemID))
    if type(ctx.valid) == "function" and not ((g or ctx.valid(gold)) and (p or ctx.valid(profit))) then return nil end
    return g, p, amount, farmed
end

local function Scaled(v)
    return v and v / SCALE or nil
end

local function Fail(itemID, profile, value, texts, amount, profit)
    local failed = S.Failed(profile.gold, texts, itemID, value, amount, { [profile.profit] = profit })
    if not failed then return nil end
    local known = failed.expression == profile.profit and PROFIT or PROPERTIES[failed.expression]
    return { key = known and known.key, label = known and known.label or failed.expression, kind = known and known.kind,
        value = failed.value, needs = failed.needs, op = failed.op }
end

function L.Learned(cost, recipes, knows)
    return cost ~= nil or type(knows) == "function" and knows(recipes) == true
end

function L.Context(info, recipes)
    return { texts = info.texts, recipes = recipes, valid = info.valid, matCost = info.matCost, knows = info.knows, prices = info.prices,
        bound = info.bound }
end

function L.Eval(itemID, profile, value, ctx)
    if type(profile) ~= "table" or type(value) ~= "function" then return { tier = T.SETUP } end
    if not Num(itemID) then return { tier = T.UNKNOWN } end
    ctx = type(ctx) == "table" and ctx or {}
    local e = {
        gold = Num(value(profile.gold, itemID)),
        profit = Num(value(profile.profit, itemID)),
        cost = Num(value(L.COST, itemID)),
        saleRate = Scaled(Num(value(L.SALE_RATE, itemID))),
        soldPerDay = Scaled(Num(value(L.SOLD_PER_DAY, itemID))),
    }
    local tsmCost = e.cost ~= nil
    local material
    e.learned = L.Learned(e.cost, ctx.recipes, ctx.knows)
    if not tsmCost then
        local gold, profit, text, extra = FromMaterials(itemID, profile, value, ctx)
        if text then
            e.gold, e.profit, material, e.farmed = gold, profit, text, extra
            if type(text) ~= "string" then e.cost = CostOf(text) end
        else
            e.missing = extra
        end
    end
    if material and not (e.gold or e.profit) then
        e.loss = S.Below(profile.profit, ctx.texts, itemID, value, material)
        if e.loss == nil then e.cost = e.cost or CostOf(material, itemID, value) end
        if not (e.loss or e.cost) then e.farmed = nil end
    end
    e.tier = e.gold and T.PASS or e.profit and T.FAIL or (e.cost or e.loss) and T.LOSS or T.UNKNOWN
    local seconds, made = D.Cooldown.Of(ctx.recipes, function(recipe)
        local text = M.Recipe(recipe, value, ctx.matCost, ctx.prices, ctx.valid, ctx.bound)
        return text and Positive(Num(value(text, itemID))) or nil
    end)
    e.cooldown = seconds
    if seconds and e.gold and e.profit then
        local most = D.Cooldown.PerDay(e.profit, Positive(made) or 1, seconds)
        if most < e.gold then e.gold, e.capped = most, true end
    end
    e.noSales = e.tier == T.LOSS and not e.saleRate or nil
    if e.tier == T.LOSS and not material then e.loss = S.Below(profile.profit, ctx.texts, itemID, value, material) end
    if e.tier == T.FAIL then
        e.fail = Fail(itemID, profile, value, ctx.texts, material, e.profit)
        local text = S.Result(profile.gold, ctx.texts, material)
        e.potential = text and Num(value(text, itemID)) or nil
        if seconds and e.potential then
            local most = D.Cooldown.PerDay(e.profit, Positive(made) or 1, seconds)
            if most < e.potential then e.potential = most end
        end
    end
    return e
end

function L.ReadCost(e, itemID, value, ctx)
    if e.cost or e.costRead or type(e.tier) ~= "number" or e.tier < T.LOSS or type(value) ~= "function" then return e.cost end
    e.costRead = true
    local amount = Amount(type(ctx) == "table" and ctx or {}, value)
    e.cost = amount and CostOf(amount, itemID, value) or nil
    return e.cost
end

local function Name(row)
    local name = type(row) == "table" and row.name
    return type(name) == "string" and name or ""
end

function L.Signed(e)
    return e.profit or e.loss and 0 - e.loss or nil
end

function L.Before(a, b, ea, eb)
    if ea.tier ~= eb.tier then return ea.tier > eb.tier end
    local ga, gb = ea.gold or ea.potential or -1, eb.gold or eb.potential or -1
    if ga ~= gb then return ga > gb end
    local pa, pb = L.Signed(ea) or -math.huge, L.Signed(eb) or -math.huge
    if pa ~= pb then return pa > pb end
    local na, nb = Name(a), Name(b)
    if na ~= nb then return na < nb end
    return nil
end

function L.Begin(rows, sort, opts)
    opts = type(opts) == "table" and opts or {}
    local info = { sort = sort, rows = rows, evals = {}, byItem = {}, counts = {}, passed = 0, known = 0, done = 0, total = #rows }
    local missing = L.Missing(sort, opts.valid)
    info.value = #missing == 0 and type(opts.value) == "function" and opts.value or nil
    if not info.value then info.setup = #missing > 0 and missing or L.Sources(sort) end
    info.texts = info.value and type(opts.texts) == "function" and opts.texts() or nil
    info.matCost = info.value and type(opts.matCost) == "function" and opts.matCost() or nil
    info.knows, info.bound = opts.knows, opts.bound
    info.prices = {}
    info.valid = opts.valid
    return info
end

function L.Step(info, limit, clock, budget)
    local profile = L.Profile(info.sort)
    local last = math.min(info.total, info.done + (limit or info.total))
    local first = info.done + 1
    local deadline = type(clock) == "function" and Num(budget) and clock() + budget
    for i = first, last do
        if deadline and i > first and clock() >= deadline then
            last = i - 1
            break
        end
        local r = info.rows[i]
        local item = type(r) == "table" and Num(r.item) or nil
        local e = item and info.byItem[item]
        if not e then
            e = L.Eval(item, profile, info.value, L.Context(info, r.recipes))
            if item then info.byItem[item] = e end
        end
        info.evals[r] = e
        info.counts[e.tier] = (info.counts[e.tier] or 0) + 1
        if e.tier == T.PASS then info.passed = info.passed + 1 end
        if e.tier > T.UNKNOWN then info.known = info.known + 1 end
    end
    info.done = last
    info.complete = last >= info.total
    return info.complete
end

local function ByColumn(order, a, b, ea, eb)
    local va, vb = order.value(a, ea), order.value(b, eb)
    if va == vb then return nil end
    if va == nil then return false end
    if vb == nil then return true end
    if order.desc then return va > vb end
    return va < vb
end

function L.Ordered(info, keep, order)
    local out, index = {}, {}
    for i = 1, info.done do
        local r = info.rows[i]
        if not keep or keep(r, info.evals[r]) then
            out[#out + 1] = r
            index[r] = i
        end
    end
    table.sort(out, function(a, b)
        local ea, eb = info.evals[a], info.evals[b]
        local first = order and ByColumn(order, a, b, ea, eb)
        if first == nil then first = L.Before(a, b, ea, eb) end
        if first ~= nil then return first end
        return index[a] < index[b]
    end)
    return out
end

function L.Sort(rows, sort, opts)
    local info = L.Begin(rows, sort, opts)
    L.Step(info)
    return info
end

function L.Status(e)
    if e.noSales then return NO_SALES, "grey" end
    local status = STATUS[e.tier]
    return status[1], status[2]
end

function L.Section(e)
    if e.tier == T.PASS then return "pass" end
    if e.tier == T.FAIL then return "fail" end
    if e.tier == T.LOSS and not e.noSales then return "loss" end
    return "nodata"
end

local function Seg(text, color)
    return { text = text, color = color }
end

local function Coin(amount, color)
    return { coins = amount, color = color }
end

local function Line(label, ...)
    return { left = "  " .. label, right = { ... } }
end

local function Value(kind, v, color)
    if not v then return Seg(F.NONE, color) end
    if kind == "gold" then return Coin(v, color) end
    return Seg(kind == "percent" and F.Percent(v) or F.Count(v), color)
end

local function Failing(label, fail)
    local line = Line(label, Value(fail.kind, fail.value, "red"))
    if fail.needs then
        local right = line.right
        right[#right + 1] = Seg(" (needs ")
        right[#right + 1] = Value(fail.kind, fail.needs)
        right[#right + 1] = Seg(")")
    end
    return line
end

function L.Header(profile, e)
    local word, color = L.Status(e)
    return { left = L.TIP_HEADER, leftColor = "gold", right = { Seg(profile.label .. " ("), Seg(word, color), Seg(")") } }
end

local function CostLine(e)
    if e.profit then
        return Line("Crafting cost", Coin(e.cost), Seg(" ("), Coin(e.profit, "green"), Seg(" profit", "green"), Seg(")"))
    end
    if e.loss then
        return Line("Crafting cost", Coin(e.cost), Seg(" ("), Coin(L.Signed(e), "red"), Seg(" profit", "red"), Seg(")"))
    end
    return Line("Crafting cost", Coin(e.cost), Seg(" ("), Seg("no profit", "red"), Seg(")"))
end

function L.TipLines(profile, e, nameOf, note)
    local lines = { L.Header(profile, e) }
    if e.tier == T.SETUP then return lines end
    if e.tier == T.UNKNOWN then
        if e.missing then
            lines[2] = Line("Missing price", Seg(type(nameOf) == "function" and nameOf(e.missing) or "item " .. e.missing))
        end
        return lines
    end
    local fail = e.fail
    local failed = fail and fail.key
    local function Add(key, label, kind, v)
        if failed == key then
            lines[#lines + 1] = Failing(label, fail)
        elseif v then
            lines[#lines + 1] = Line(label, Value(kind, v))
        end
    end
    if e.tier == T.PASS and e.gold then
        lines[#lines + 1] = Line("Gold per day", Coin(e.gold))
    elseif e.potential then
        lines[#lines + 1] = Line("Gold per day", Coin(e.potential), Seg(" (if it passed)", "grey"))
    end
    if failed == "profit" then
        lines[#lines + 1] = Failing("Profit", fail)
    elseif e.cost then
        lines[#lines + 1] = CostLine(e)
    end
    if e.farmed then
        local name = type(nameOf) == "function" and nameOf(e.farmed) or "item " .. e.farmed
        lines[#lines + 1] = Line("Not counted", Seg(name), Seg(" (binds when picked up, farm it)", "grey"))
    end
    Add("saleRate", "Sale rate", "percent", e.saleRate)
    Add("soldPerDay", "Sold per day", "count", e.soldPerDay)
    if fail and not failed then lines[#lines + 1] = Failing(fail.label, fail) end
    if e.cooldown and note then
        lines[#lines + 1] = Line("Cooldown", Seg(F.Duration(e.cooldown)), Seg(" (" .. note .. ")", "grey"))
    elseif e.cooldown then
        lines[#lines + 1] = Line("Cooldown", Seg(F.Duration(e.cooldown)))
    end
    return lines
end

function L.SummaryLines(info)
    local p = L.Profile(info.sort)
    if info.setup then return { ("%s: %s"):format(p.label, L.SetupText(info.setup)) } end
    local lines = { ("%s: %s of %s recipes pass"):format(p.label, ns.Numbers.Format(info.passed), ns.Numbers.Format(info.done)) }
    local passing = L.Ordered(info, function(_, e) return e.tier == T.PASS end)
    local best, sharing = {}, {}
    for _, row in ipairs(passing) do
        local group = type(row) == "table" and row.group or nil
        if group and sharing[group] then
            sharing[group] = sharing[group] + 1
        else
            if group then sharing[group] = 0 end
            best[#best + 1] = row
        end
    end
    for i = 1, math.min(L.SUMMARY_TOP, #best) do
        local row = best[i]
        local e, others = info.evals[row], sharing[row.group or false] or 0
        local shared = others == 0 and "" or others == 1 and " (or 1 other on the same cooldown)" or
            (" (or %d others on the same cooldown)"):format(others)
        lines[#lines + 1] = ("  %d. %s  %s/day, %s profit%s"):format(i, Name(row), F.Money(e.gold),
            e.profit and F.Money(e.profit) or "?", shared)
    end
    lines[#lines + 1] = ("%s others: %s fail a gate, %s no profit, %s not in TSM"):format(p.label,
        ns.Numbers.Format(info.counts[T.FAIL] or 0), ns.Numbers.Format(info.counts[T.LOSS] or 0),
        ns.Numbers.Format(info.counts[T.UNKNOWN] or 0))
    return lines
end
