for _, f in ipairs({ "DemandConfig", "DemandStrings", "DemandCooldown", "DemandFormat", "DemandMaterials", "DemandLogic", "DemandStore" }) do
    addon("Features/CraftDemand/" .. f .. ".lua")
end
local D = ns.CraftDemand
local L, Store, F = D.Logic, D.Store, D.Format
local T = L.TIER

local function Same(a, b, what)
    for _, field in ipairs({ "tier", "gold", "profit", "cost", "saleRate", "soldPerDay", "cooldown", "missing", "potential", "learned", "capped", "noSales" }) do
        eq(b[field], a[field], what .. ": " .. field)
    end
    eq(b.fail ~= nil, a.fail ~= nil, what .. ": fail")
    for _, field in ipairs(a.fail and { "key", "kind", "label", "op", "value", "needs" } or {}) do eq(b.fail[field], a.fail[field], what .. ": fail." .. field) end
end

local EVALS = {
    [10] = { tier = T.PASS, gold = 1234567, profit = 23456, cost = 345678, saleRate = 0.046, soldPerDay = 2.4, learned = true },
    [11] = { tier = T.PASS, gold = 63, profit = 25000, cost = 9, saleRate = 0.5, soldPerDay = 20, learned = false, cooldown = 342000, capped = true },
    [12] = { tier = T.FAIL, profit = 5000, cost = 1000, saleRate = 0.1 / 3, soldPerDay = 1234, learned = true, potential = 77777,
        fail = { key = "saleRate", kind = "percent", label = "Sale rate", op = "ifgte", value = 0.1 / 3, needs = 0.3 } },
    [17] = { tier = T.FAIL, profit = 5000, cost = 1000, saleRate = 0.2, learned = true,
        fail = { key = "soldPerDay", kind = "count", label = "Sold per day", op = "ifgte", value = 0, needs = 5 } },
    [13] = { tier = T.FAIL, profit = 5000, cost = 1000, learned = true,
        fail = { label = "ifgt(dbmarket, 5g, 1, 0) * avg(a, b)", op = "ifgt", value = 12, needs = 50000 } },
    [14] = { tier = T.LOSS, cost = 1000, learned = false, noSales = true },
    [15] = { tier = T.UNKNOWN, learned = false, missing = 2589 },
    [16] = { tier = T.UNKNOWN, learned = false },
}

do
    for item, e in pairs(EVALS) do
        local words = { list = {}, index = {} }
        Same(e, Store.Decode(Store.Encode(e, words), words.list), "item " .. item)
    end
    eq(Store.Encode(EVALS[16]), "1", "an unknown item is its tier alone")
    eq(Store.Encode(EVALS[10]), "4;1234567;23456;345678;0.046;2.4;;l", "numbers in their shortest exact form, no text")
    eq(Store.Decode("9"), nil, "an unknown tier"); eq(Store.Decode(""), nil); eq(Store.Decode(nil), nil); eq(Store.Decode("x;1"), nil)
    eq(Store.Decode("4;abc").gold, nil, "a broken number reads as missing")
    eq(Store.Decode(Store.Encode({ tier = 2, cost = 5, farmed = 12662 })).farmed, 12662, "the farmed material is kept")
end

local function Info(at)
    local byItem = {}
    for item, e in pairs(EVALS) do byItem[item] = e end
    return { byItem = byItem, at = at, sig = "12:345", mark = "7:99" }
end

local function Rows()
    local rows = {}
    for item = 10, 17 do rows[#rows + 1] = { item = item, name = "R" .. item } end
    return rows
end

do
    local record = Store.Pack(Info(1000))
    eq(record.v, Store.VERSION); eq(record.at, 1000); eq(record.sig, "12:345"); eq(record.data, "7:99")
    eq(#record.items, 1, "items travel as a few long strings"); eq(type(record.items[1]), "string")
    eq(#record.words, 3, "the failing gates are named once per record")
    ok(record.items[1]:find("^10:4;1234567"), "lines sorted by item id")
    local rows = Rows()
    local info = Store.Unpack(record, rows, "regular")
    eq(info.complete, true); eq(info.stored, true); eq(info.at, 1000); eq(info.sig, "12:345"); eq(info.mark, "7:99"); eq(info.sort, "regular")
    eq(info.total, 8); eq(info.done, 8); eq(info.passed, 2); eq(info.known, 6); eq(info.counts[T.FAIL], 3); eq(info.counts[T.UNKNOWN], 2)
    for _, r in ipairs(rows) do Same(EVALS[r.item], info.evals[r], "row " .. r.item); eq(info.byItem[r.item], info.evals[r]) end
    rows[#rows + 1] = { item = 99, name = "New" }
    info = Store.Unpack(record, rows, "regular")
    eq(info.evals[rows[9]].tier, T.UNKNOWN, "a recipe the record does not hold reads as unknown"); eq(info.total, 9)

    local function Bad(change, what)
        local r = Store.Pack(Info(1000))
        change(r)
        eq(Store.Unpack(r, Rows(), "regular"), nil, what)
    end
    Bad(function(r) r.v = Store.VERSION + 1 end, "another format version is no record")
    Bad(function(r) r.v = nil end, "no version")
    Bad(function(r) r.at = "yesterday" end, "a time that is no number")
    Bad(function(r) r.at = 0 end, "no time")
    Bad(function(r) r.items = "x" end, "items that are no table")
    Bad(function(r) r.items[1] = 5 end, "a chunk that is no string")
    Bad(function(r) r.items[1] = r.items[1] .. "\nnonsense" end, "a line without an item id")
    Bad(function(r) r.items[1] = r.items[1] .. "\n77:8" end, "a line with an unknown tier")
    eq(Store.Unpack(nil, Rows(), "regular"), nil); eq(Store.Unpack("x", Rows(), "regular"), nil); eq(Store.Unpack({}, Rows(), "regular"), nil)
    eq(Store.Unpack(Store.Pack(Info(1000)), nil, "regular"), nil)
    local older = { v = Store.VERSION, at = 1000, items = { [10] = "4;1" } }
    local read = Store.Unpack(older, Rows(), "regular")
    eq(read.passed, 0, "a table keyed by item, an older shape, holds no chunk and gives no values")
    local loose = Store.Pack(Info(1000))
    loose.words, loose.sig, loose.data = "x", 5, {}
    read = Store.Unpack(loose, Rows(), "regular")
    eq(read.evals[Rows()[1]], nil); eq(read.sig, nil, "malformed optional fields are dropped"); eq(read.mark, nil); eq(read.byItem[12].fail, nil)
end

do
    local texts = { regprofit = "ifgt(first, 1g, first)", reggold = "regprofit * dbregionsoldperday", first = "dbminbuyout - crafting" }
    local sig = Store.Signature("regular", texts)
    eq(type(sig), "string"); eq(Store.Signature("regular", texts), sig, "the same texts give the same fingerprint")
    eq(Store.Signature("regular", nil), nil, "no fingerprint without TSM's texts")
    local changed = { regprofit = texts.regprofit, reggold = texts.reggold, first = "dbmarket - crafting" }
    ok(Store.Signature("regular", changed) ~= sig, "a change in a nested custom source changes it")
    local other = { regprofit = texts.regprofit, reggold = texts.reggold, first = texts.first, hvgold = "1" }
    eq(Store.Signature("regular", other), sig, "another profile's source does not")
    ok(Store.Signature("regular", { regprofit = texts.regprofit }) ~= sig, "a missing source does")
    eq(Store.Signature("regular", texts, nil), sig, "no default material cost text keeps the fingerprint")
    local priced = Store.Signature("regular", texts, "min(vendorbuy, dbmarket)")
    ok(priced ~= sig, "the default material cost text changes it")
    ok(Store.Signature("regular", texts, "dbmarket") ~= priced, "and so does a change of it")

    local info = { at = 1000, sig = sig, mark = "7:99" }
    eq(Store.Outdated(info, 1000 + Store.MAX_AGE, sig, "7:99"), nil, "a day old is still current")
    eq(Store.Outdated(info, 1001 + Store.MAX_AGE, sig, "7:99"), "age")
    eq(Store.Outdated(info, 1001, Store.Signature("regular", changed), "7:99"), "sources")
    eq(Store.Outdated(info, 1001, sig, "8:99"), "data")
    eq(Store.Outdated(info, 1001 + Store.MAX_AGE, Store.Signature("regular", changed), "8:99"), "data", "the data reason comes first")
    eq(Store.Outdated(info, 1001, nil, nil), nil, "unreadable TSM texts flag nothing")
    eq(Store.Outdated(info, 500, sig, "7:99"), nil, "a clock set back flags nothing")
    eq(Store.Outdated({}, 1001, sig, "7:99"), nil); eq(Store.Outdated(nil, 1001), nil)
    eq(Store.MAX_AGE, 86400)
    for _, key in ipairs({ "age", "sources", "data" }) do eq(type(Store.REASONS[key]), "string") end
end

do
    eq(F.Ago(0), "just now"); eq(F.Ago(59), "just now"); eq(F.Ago(60), "1 min ago"); eq(F.Ago(3599), "59 min ago")
    eq(F.Ago(3600), "1h ago"); eq(F.Ago(86399), "23h ago"); eq(F.Ago(86400), "1 day ago"); eq(F.Ago(3 * 86400 + 5), "3 days ago")
    eq(F.Ago(-5), "just now"); eq(F.Ago(nil), "just now")
    local real = rawget(_G, "date")
    _G.date = function(format, at) return format .. "@" .. at end
    eq(F.Stamp(1000), "%Y-%m-%d %H:%M@1000")
    _G.date = function() error("no date") end
    eq(F.Stamp(1000), nil)
    _G.date = nil
    eq(F.Stamp(1000), nil); eq(F.Stamp("x"), nil)
    _G.date = real
end

do
    addon("Features/CraftDemand/Data/Recipes.lua")
    local items, count = {}, 0
    for _, row in ipairs(ns.Data.Recipes.list) do
        if not items[row[3]] then
            items[row[3]] = true
            count = count + 1
        end
    end
    local function Size(make)
        local byItem, n = {}, 0
        for item in pairs(items) do
            n = n + 1
            byItem[item] = make(n)
        end
        local record = Store.Pack({ byItem = byItem, at = 1800000000, sig = "120:4294967295", mark = "2301:123456789" })
        local bytes = 200
        for _, chunk in ipairs(record.items) do bytes = bytes + #chunk + select(2, chunk:gsub("\n", "")) + 16 end
        for _, word in ipairs(record.words) do bytes = bytes + #word + 16 end
        return bytes
    end
    local gate = { key = "saleRate", kind = "percent", label = "Sale rate", op = "ifgte", value = 0.0463, needs = 0.3 }
    local function Mixed(n)
        local kind = n % 10
        if kind == 0 then return { tier = T.PASS, gold = 1234567, profit = 234567, cost = 345678, saleRate = 0.463, soldPerDay = 12.4, learned = true } end
        if kind <= 3 then return { tier = T.FAIL, potential = 1234567, profit = 234567, cost = 345678, saleRate = 0.0463, soldPerDay = 2.4, learned = false, fail = gate } end
        if kind <= 7 then return { tier = T.LOSS, cost = 345678, saleRate = 0.046, soldPerDay = 2.4, learned = false } end
        return { tier = T.UNKNOWN, learned = false, missing = 12345 }
    end
    local function Failing() return { tier = T.FAIL, potential = 12345678, profit = 1234567, cost = 2345678, saleRate = 0.0463, soldPerDay = 12.45, learned = true, fail = gate } end
    local mixed, worst = Size(Mixed), Size(Failing)
    ok(count > 2000, "the full catalog: " .. count .. " items")
    ok(3 * mixed < 300 * 1024, "three profiles of a mixed scan stay under 300 KiB: " .. 3 * mixed)
    ok(3 * worst < 450 * 1024, "three profiles with every item failing a gate stay under 450 KiB: " .. 3 * worst)
    if os.getenv("KLH_SIZES") then print(("store sizes: %d items, mixed %d bytes a profile, worst %d"):format(count, mixed, worst)) end
end
