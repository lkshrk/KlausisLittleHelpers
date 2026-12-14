addon("Core/UI.lua")
ns.RegisterFeature = function() end
addon("Features/WritCrate/WritPlanCore.lua"); addon("Features/WritCrate/WritPlanOptions.lua"); addon("Features/WritCrate/WritPlanPrice.lua"); addon("Features/WritCrate/WritPlanRows.lua"); addon("Features/WritCrate/WritPlanText.lua"); addon("Features/WritCrate/WritPlanRun.lua"); addon("Features/WritCrate/WritPlanDepth.lua"); addon("Features/WritCrate/WritPlanList.lua"); addon("Features/WritCrate/WritPlanEvents.lua"); addon("Features/WritCrate/UI/AHHost.lua"); addon("Features/WritCrate/UI/AHButton.lua"); addon("Features/WritCrate/UI/Layout.lua"); addon("Features/WritCrate/UI/Page.lua"); addon("Features/WritCrate/WritCratePlanner.lua")
local P = ns.WritPlanner

eq(P.GainTo({ standingID = 4, current = 1000, max = 3000 }, 5), 2000)
eq(P.GainTo({ standingID = 4, current = 1000, max = 3000 }, 6), 8000)
eq(P.GainTo({ standingID = 5, current = 200, max = 0 }, 8), 5800 + 12000 + 21000)
eq(P.GainTo({ standingID = 6, current = 0 }, 6), 0)
eq(P.GainTo({ standingID = 8, current = 0 }, 6), 0)
eq(P.GainTo({}, 6), nil)

eq(P.ParseAmount("+5,800 rep"), 5800); eq(P.ParseAmount(" 500 "), 500); eq(P.ParseAmount("Honored"), nil)
eq(P.FormatMoney(450300), "45g 03s"); eq(P.FormatMoney(12345678), "1,234g 57s", "copper rounds into silver from 1g up"); eq(P.FormatMoney(1133987), "113g 40s"); eq(P.FormatMoney(19999), "2g 00s"); eq(P.FormatMoney(305), "3s 05c")
eq(P.FormatMoney(7), "7c"); eq(P.FormatNumber(42000), "42,000"); eq(P.FormatNumber(500), "500")

local writ = { writID = 10, name = "Big Bronze Knife", itemID = 20, item = "Big Bronze Knife", qty = 2 }
local crate = { itemID = 30, name = "Expert Ingots" }
local plan = { lines = {
    { kind = "writ", ref = writ, count = 1 },
    { kind = "crate", ref = crate, count = 2, owned = true },
    { kind = "crate", ref = crate, count = 3, owned = false },
    { kind = "receipt", count = 3, bought = 2, crateRef = { itemID = 31, name = "Apprentice Herbs" } },
} }
local bundleOf = { [crate] = { itemID = 40, name = "Mithril Bar", count = 20 } }
local terms = P.ShoppingTerms(plan, { [20] = 1, [40] = 30, [30] = 2 }, bundleOf)
eq(#terms, 5)
eq(find(terms, "itemID", 10).name, "Craftsman's Writ: Big Bronze Knife"); eq(find(terms, "itemID", 10).count, 1)
eq(find(terms, "itemID", 20).count, 1)
eq(find(terms, "itemID", 30).name, "Waylaid Crate: Expert Ingots"); eq(find(terms, "itemID", 30).count, 3)
eq(find(terms, "itemID", 40).count, 20 * 5 - 30)
eq(find(terms, "itemID", 31).count, 2)
plan.lines[4] = { kind = "receipt", count = 1, bought = 0 }
terms = P.ShoppingTerms(plan, { [10] = 1, [20] = 2, [40] = 100 }, bundleOf)
eq(#terms, 1); eq(terms[1].itemID, 30)


local quested = { lines = { { kind = "writ", ref = { questID = 7, writID = 10, name = "K", itemID = 20, item = "K", qty = 1 }, count = 1 } } }
terms = P.ShoppingTerms(quested, {}, nil, { [7] = true })
eq(#terms, 1); eq(terms[1].itemID, 20, "accepted writ not on the list")
eq(#P.ShoppingTerms(quested, {}, nil, nil), 2)

local crates = { { itemID = 1 }, { itemID = 2 }, { itemID = 3 } }
local ownedEmpty, crateCost, crateRef = P.EmptyCrates({ data = { WaylaidCrates = crates }, owned = { [1] = 2, [3] = 1 },
    prices = { [2] = 50, [3] = 40 } })
eq(ownedEmpty, 3); eq(crateCost, 40); eq(crateRef, crates[3])
ownedEmpty, crateCost, crateRef = P.EmptyCrates({ data = { WaylaidCrates = crates }, owned = {}, prices = {} })
eq(ownedEmpty, 0); eq(crateCost, nil); eq(crateRef, nil)

local st = { mode = "rep" }
eq(P.SwitchMode(st, "rep"), false)
eq(P.SwitchMode(st, "favor"), true); eq(st.mode, "favor")
eq(P.SwitchMode(st, "rep"), true); eq(st.mode, "rep")

eq(P.CleanAmount(" 5 800\n"), "5800", "spaces and new lines stripped")
eq(P.CleanAmount("\t12,345 rep"), "12345", "tabs, commas and words stripped")
eq(P.CleanAmount("abc"), "", "no digits: empty")
eq(P.CleanAmount("12345678901"), "123456789", "at most 9 digits")
eq(P.CleanAmount(nil), "")
eq(P.Footer, nil, "the planner has no info popup")

local fr = { mode = "rep", target = 500, cands = { unpriced = {} },
    plan = { lines = { {} }, cost = 100, gain = 500, short = 0, zones = 1 } }
eq(P.Summary(fr), nil, "picked plan: cost, gain and zones are on its row, no summary")
fr.plan.short = 20
local sum = P.Summary(fr).text
ok(sum:find("Reaches +500 of +500; nothing available covers the other 20 rep.", 1, true), "shortfall still warned: " .. sum)
ok(not sum:find("today", 1, true) and not sum:find("another day", 1, true), "a shortfall promises no later day: " .. sum)
fr.plan.short = 0
fr.progress = { 3, 8 }
sum = P.Summary(fr).text
ok(sum:find("3 of 8 items", 1, true), "progress shown")
ok(sum:find("Adding up AH listings...", 1, true) and not sum:find("1s 00c", 1, true), "loading summary: " .. sum)
fr.progress = nil

local unlabeled = { itemID = 248549, name = "Waylaid Crate", labeled = false }
ownedEmpty, crateCost, crateRef = P.EmptyCrates({ data = { WaylaidCrates = crates, UnlabeledCrate = unlabeled },
    owned = { [1] = 1, [248549] = 2 }, prices = { [2] = 50, [248549] = 20 } })
eq(ownedEmpty, 3, "unlabeled crates count as empty"); eq(crateCost, 20); eq(crateRef, unlabeled)
terms = P.ShoppingTerms({ lines = { { kind = "receipt", count = 1, bought = 1, crateRef = unlabeled } } }, {}, nil)
eq(terms[1].name, "Waylaid Crate", "unlabeled crate keeps its own name")

local saved = _G.C_Item
_G.C_Item = { GetItemNameByID = function(id) if id == 20 then return "Live Knife" end end }
terms = P.ShoppingTerms({ lines = { { kind = "writ", ref = writ, count = 1 } } }, {}, nil)
eq(find(terms, "itemID", 20).name, "Live Knife", "client item name wins")
eq(find(terms, "itemID", 10).name, "Craftsman's Writ: Big Bronze Knife", "data name when the client has none")
_G.C_Item = saved

eq(P.ResetText, nil, "no reset countdown: writs are one-time quests"); eq(P.DailyReset, nil)

local savedLabel = rawget(_G, "FACTION_STANDING_LABEL6")
eq(P.StandingName(6), "Honored", "fallback standing name")
_G.FACTION_STANDING_LABEL6 = "Respecte"
eq(P.StandingName(6), "Respecte", "client standing label wins")
ok(P.Summary({ mode = "rep", target = 0, cands = { unpriced = {} } }).text:find("Already reached.", 1, true))
ok(P.Summary({ mode = "rep", cands = { unpriced = {} } }).text:find("Type a target amount, or pick a standing.", 1, true))
_G.FACTION_STANDING_LABEL6 = savedLabel

local savedItem = _G.C_Item
_G.C_Item = { GetItemNameByID = function(id) if id == 1 then return "A" end end, RequestLoadItemDataByID = function() end }
local missing = P.MissingNames({ { itemID = 1 }, { itemID = 2 } })
eq(missing[1], nil); eq(missing[2], true)
_G.C_Item = nil
eq(next(P.MissingNames({ { itemID = 2 } })), nil, "no item API, nothing to wait for")
_G.C_Item = savedItem

do
    local ids = P.NeedIDs({ [3] = 1, [1] = 2, [2] = 1, [4] = 1 }, { [2] = {} }, { [4] = true })
    eq(table.concat(ids, ","), "1,3", "ids already fetched or tried this run are not asked for again")
    eq(#P.NeedIDs({ [5] = 1 }), 1)
    eq(table.concat(P.NeedIDs({ [6] = 1, [7] = 10, [8] = 60 }, nil, nil, 10), ","), "7,8", "only items bought at least the threshold")
end

do
    local ps = { mode = "rep" }
    eq(P.RestoreState(ps, { mode = "favor", target = "900" }), "900", "saved target text returned")
    eq(ps.mode, "favor")
    ps = { mode = "rep" }
    eq(P.RestoreState(ps, nil), "", "nothing saved: empty target"); eq(ps.mode, "rep")
    eq(P.RestoreState(ps, { mode = "bogus", target = 5 }), "", "bad saved values ignored"); eq(ps.mode, "rep")
end

do
    local function opt(level, cost, zones) return { level = level, plan = { cost = cost, zones = zones, lines = {} } } end
    local front = P.Frontier({ opt(0.2, 140, 4), opt(0, 100, 9), opt(0.05, 104, 6), opt(0.1, 104, 6), opt(0.15, 120, 7) })
    local shape = {}
    for _, o in ipairs(front) do shape[#shape + 1] = o.plan.cost .. "/" .. o.plan.zones .. "@" .. o.level end
    eq(table.concat(shape, " "), "100/9@0 104/6@0.05 140/4@0.2", "cheapest first, then only plans with fewer zones; ties keep the lower level")
    eq(#P.Frontier({ { level = 0, plan = { cost = 5, lines = {} } }, { level = 0.1, plan = { cost = 5, lines = {} } } }), 1,
        "favor plans without zones collapse to one")

    local w = { name = "Writ One", zone = "Ashenvale", qty = 1 }
    local base = { mode = "rep", target = 75, input = { owned = {}, onQuest = {} }, bundleOf = {}, selected = 2, options = {
        { level = 0, plan = { cost = 100, gain = 75, zones = 2, short = 0, lines = { { kind = "writ", ref = w, zone = "Ashenvale", cost = 100, gain = 75 } } } },
        { level = 0.05, plan = { cost = 104, gain = 75, zones = 1, short = 0, lines = { { kind = "writ", ref = w, zone = "Ashenvale", cost = 104, gain = 75 } } } },
    } }
    local rows = P.OptionRows(base)
    eq(#rows, 2); eq(rows[1].text, "Cheapest"); eq(rows[1].data, 1); eq(rows[2].data, 2)
    eq(rows[2].text, "-1 zone, +4c", "trade-off named by what it saves and costs")
    eq(rows[1].right, "1s 00c", "option cost"); eq(rows[1].extra, "2 zones", "zones in their own column")
    eq(rows[2].selected, true); eq(rows[1].selected, nil)
    local lines = rows[1].tooltipLines
    ok(type(lines) == "table" and #lines >= 3, "hover popup lines")
    eq(lines[1].left, "Cheapest", "popup titled with the option"); eq(lines[1].gold, true)
    local stats = {}
    for _, l in ipairs(lines) do if l.right and l.label then stats[l.left] = l.right end end
    ok(stats.Cost and stats.Cost:find("1s 00c", 1, true), "cost row")
    eq(stats.Gain, "+75 rep"); eq(stats.Zones, "2")
    local flat = {}
    for _, l in ipairs(lines) do flat[#flat + 1] = (l.left or "") .. "=" .. (l.right or "") end
    flat = table.concat(flat, ";")
    ok(flat:find("Ashenvale (1)=1s 00c", 1, true) and flat:find("+75", 1, true), "popup has one line per zone: " .. flat)
    ok(not flat:find("Writ One", 1, true), "popup lists no single writs: " .. flat)

    base.progress = { 1, 4 }
    rows = P.OptionRows(base)
    eq(rows[1].tooltipLines, nil, "no popup while the search runs"); eq(rows[1].data, nil, "no picking while the search runs")
    base.progress, base.selected, base.plan = nil, nil, base.options[1].plan
    rows = P.OptionRows(base)
    eq(rows[1].selected, nil); eq(rows[2].selected, nil)
    eq(P.Summary(base), nil, "no summary until an option is picked")
    local idle = P.Summary({ idle = true, mode = "rep", target = 5800 }).text
    ok(idle:find("Press Search to plan +5,800 rep.", 1, true), idle)

    eq(P.ShortMoney(1234567), "123g 46s"); eq(P.ShortMoney(4567), "45s 67c"); eq(P.ShortMoney(45), "45c")
    local three = { mode = "rep", options = {
        { plan = { cost = 5000000, zones = 18 } }, { plan = { cost = 5019446, zones = 13 } }, { plan = { cost = 5602100, zones = 9 } } } }
    eq(P.OptionLabel(three, 1), "Cheapest"); eq(P.OptionLabel(three, 2), "-5 zones, +1g 94s"); eq(P.OptionLabel(three, 3), "-9 zones, +60g 21s")
end

do
    ok(type(P.FewestBuys) == "function", "fewest-buys planner")
    local writs = {
        { ref = { name = "Cheap A" }, cost = 100, rep = 75, zone = "Z1" },
        { ref = { name = "Cheap B" }, cost = 100, rep = 75, zone = "Z1" },
        { ref = { name = "Big C" }, cost = 500, rep = 150, zone = "Z2" },
    }
    local fake = { RepPlan = function(ws, target)
        table.sort(ws, function(x, y) return x.cost / x.rep < y.cost / y.rep end)
        local fp = { lines = {}, cost = 0, gain = 0, zones = 0, short = 0, target = target }
        for _, w in ipairs(ws) do
            if fp.gain >= target then break end
            fp.lines[#fp.lines + 1] = { kind = "writ", ref = w.ref, count = 1, cost = w.cost, gain = w.rep, zone = w.zone }
            fp.cost, fp.gain = fp.cost + w.cost, fp.gain + w.rep
        end
        return fp
    end }
    local fb = P.FewestBuys(fake, writs, 150)
    eq(#fb.lines, 1, "one big writ instead of two cheap ones"); eq(fb.lines[1].ref.name, "Big C")
    eq(fb.cost, 500, "real cost, not the penalty"); eq(fb.lines[1].cost, 500)
    eq(writs[1].cost, 100, "input writs untouched")
end

do
    local withFavor = { lines = { { kind = "receipt", count = 62, cost = 1812, gain = 3100 } }, cost = 1812, gain = 5800, short = 0, zones = 0,
        favor = { need = 930, fromBalance = 160, fromCrates = 770 } }
    local fr2 = { mode = "rep", target = 5800, plan = withFavor, options = { { level = 0, plan = withFavor } }, selected = 1,
        input = { owned = {}, onQuest = {} }, bundleOf = {}, cands = { unpriced = {} } }
    ok(not (P.Summary(fr2) or { text = "" }).text:find("Favor", 1, true), "the Favor split lives in the option tooltip, not the summary")
    local lines = P.PlanLines(fr2, fr2.options[1], "Cheapest")
    local stats = {}
    for _, l in ipairs(lines) do if l.label then stats[l.left] = l.right end end
    eq(stats["Favor for receipts"], "930"); eq(stats["Paid with your Favor"], "160"); eq(stats["From crates"], "770")
    withFavor.favor.fromBalance = 0
    stats = {}
    for _, l in ipairs(P.PlanLines(fr2, fr2.options[1], "Cheapest")) do if l.label then stats[l.left] = l.right end end
    eq(stats["Paid with your Favor"], nil, "no own-Favor row when it is not spent"); eq(stats["From crates"], "930")
    withFavor.favor.fromBalance = 160

end

do
    local rw = { writID = 1, itemID = 2, qty = 2, questID = 9 }
    local rc = { itemID = 10 }
    local rb = { [rc] = { itemID = 11, count = 20 } }
    local rp = { cost = 999, lines = {
        { kind = "writ", ref = rw, count = 1, cost = 1 },
        { kind = "crate", ref = rc, count = 3, owned = false, cost = 1 },
        { kind = "crate", ref = rc, count = 1, owned = true, cost = 1 },
        { kind = "receipt", count = 4, bought = 2, crateRef = rc, cost = 1 },
    } }
    local shared = rp.lines[4]
    local prices = { [1] = 100, [2] = 30, [10] = 7, [11] = 2 }
    local out = P.RepriceLines(rp, prices, { owned = { [2] = 1 }, onQuest = {} }, rb)
    eq(out.lines[1].cost, 100 + 2 * 30, "writ: writ plus both items, the owned one at its price")
    eq(out.lines[2].cost, 3 * (20 * 2 + 7), "bought crates: fill plus crate")
    eq(out.lines[3].cost, 20 * 2, "owned crate: fill only")
    eq(out.lines[4].cost, 2 * 7, "receipts: the empty crates bought")
    eq(out.cost, 160 + 141 + 40 + 14, "total is the sum of its lines")
    eq(out.costByItem[1], 100, "writ purchase attribution")
    eq(out.costByItem[2], 60, "owned materials retain their full charge")
    eq(out.costByItem[10], 35, "crate and receipt purchases share attribution")
    eq(out.costByItem[11], 160, "crate fill attribution")
    eq(out.ownValue, 30, "value of the owned item used")
    eq(out.fromBank, nil, "nothing from the bank without bank counts")
    eq(shared.cost, 1, "lines are copied, shared lines untouched")

    local missingReceipt = P.RepriceLines({ lines = { shared } }, {}, { owned = {} }, {})
    eq(missingReceipt.lines[1].cost, 1, "receipt retains its cost without a crate price")
    eq(missingReceipt.costByItem, nil, "receipt fallback cannot be attributed")
    local unknownOwned = P.RepriceLines({ lines = { { kind = "writ", ref = rw } } }, { [1] = 100 }, { owned = { [2] = 10 } }, rb)
    eq(unknownOwned.cost, 100, "unknown owned material preserves displayed cost")
    eq(unknownOwned.costByItem, nil, "unknown owned material cannot be attributed")
    local missingUncosted = P.RepriceLines({ lines = { { kind = "writ", ref = rw } } }, {}, { owned = {} }, rb)
    eq(missingUncosted.costByItem, nil, "unpriced line without old cost cannot be attributed")

    local fav = { mode = "favor", target = 200, input = { owned = {}, onQuest = {} }, rb = {}, cands = { unpriced = {} } }
    local fplan2 = { lines = {}, cost = 5, gain = 200, zones = 0, short = 0 }
    local zl = P.PlanLines(fav, { plan = fplan2 }, "Cheapest")
    for _, l in ipairs(zl) do ok(l.left ~= "Zones", "no Zones row in Favor mode") end
    fav.options, fav.plan = { { level = 0, plan = fplan2 } }, fplan2
    ok(not P.OptionRows(fav)[1].extra:find("zone", 1, true), "favor option row shows Favor, not zones")
end

do
    local rc = { itemID = 10 }
    local rb = { [rc] = { itemID = 11, count = 20 } }
    local rw1 = { writID = 1, itemID = 2, qty = 1, questID = 8 }
    local rw2 = { writID = 3, itemID = 2, qty = 1, questID = 9 }
    local rp = { cost = 0, lines = {
        { kind = "writ", ref = rw1, count = 1, cost = 0 },
        { kind = "writ", ref = rw2, count = 1, cost = 0 },
        { kind = "crate", ref = rc, count = 3, owned = false, cost = 0 },
    } }
    local prices = { [1] = 100, [2] = 30, [3] = 100, [10] = 7, [11] = 2 }
    local out = P.RepriceLines(rp, prices, { owned = { [2] = 1, [11] = 25 }, onQuest = {} }, rb)
    eq(out.lines[1].cost, 130, "the writ that uses the owned item still pays its value")
    eq(out.lines[2].cost, 130, "the owned item is not counted twice")
    eq(out.lines[3].cost, 3 * 7 + 60 * 2, "owned bundle items count at full value")
    eq(out.costByItem[2], 60, "shared material pool charges both uses")
    eq(out.costByItem[11], 120, "shared owned materials are charged once per use")
    eq(out.ownValue, 30 + 25 * 2, "owned value is the owned items used, at their price")

    local fallback = P.RepriceLines(rp, { [1] = 100, [2] = 30, [3] = 100, [10] = 7 },
        { owned = { [2] = 1 }, onQuest = {} }, rb)
    eq(fallback.lines[3].cost, 0, "missing fill price preserves original cost")
    eq(fallback.costByItem, nil, "fallback cost has no attributable provenance")
    local repriced = P.RepriceLines(fallback, prices, { owned = {}, onQuest = {} }, rb)
    eq(repriced.costByItem[11], 120, "attribution returns after prices become available")
    local fallbackAgain = P.RepriceLines(repriced, { [1] = 100, [2] = 30, [3] = 100, [10] = 7 },
        { owned = {}, onQuest = {} }, rb)
    eq(fallbackAgain.costByItem, nil, "stale attribution is not retained after fallback")

    local banked = P.RepriceLines(rp, prices, { owned = { [2] = 1, [11] = 25 }, bags = { [2] = 1, [11] = 5 }, onQuest = {} }, rb)
    eq(banked.fromBank[11], 20, "bags are used first, the rest comes from the bank")
    eq(banked.fromBank[2], nil, "items all in bags need no bank trip")
    eq(banked.lines[3].fromBank, 20, "the line notes its bank part")
    eq(banked.lines[1].fromBank, nil)
    eq(banked.cost, out.cost, "where an item sits does not change the cost")

    local function reason(fields)
        local r = { mode = "rep", target = 500, cands = { unpriced = {} }, input = {},
            plan = { lines = {}, cost = 0, gain = 0, short = 500 }, options = { { level = 0, plan = { lines = {} } } } }
        for k, v in pairs(fields) do
            if k == "cands" then for ck, cv in pairs(v) do r.cands[ck] = cv end else r[k] = v end
        end
        return P.Summary(r).text
    end
    ok(reason({ cands = { lowLevel = true } }):find("level 10", 1, true), "empty plan: level reason")
    local allDone = reason({ allDone = true, reset = "Writs reset in 3h 7m" })
    eq(allDone, "Every writ is done. A writ can be fulfilled only once.", "empty plan: every writ done, no reset text")
    eq(reason({ allDone = true, cands = { needLevel = 35 } }), "Every writ for your level is done. More writs need level 35.",
        "empty plan: the rest is level-gated")
    local savedAuc, savedTsm = _G.Auctionator, _G.TSM_API
    _G.Auctionator, _G.TSM_API = nil, nil
    eq(reason({ cands = { unpriced = { "A" } } }), "Nothing priced to plan with. Needs Auctionator or TradeSkillMaster.",
        "empty plan: missing prices, no price addon")
    _G.TSM_API = { GetCustomPriceValue = function() end }
    eq(reason({ cands = { unpriced = { "A" } } }),
        "Nothing priced to plan with. TradeSkillMaster has no prices yet: open the TSM desktop app or scan.",
        "empty plan: missing prices with TradeSkillMaster")
    _G.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function() end } } }
    eq(reason({ cands = { unpriced = { "A" } } }), "Nothing priced to plan with. Scan the AH with Auctionator first.",
        "empty plan: missing prices with Auctionator")
    _G.Auctionator, _G.TSM_API = savedAuc, savedTsm
    ok(reason({}):find("Nothing to plan", 1, true), "empty plan: generic")
end

do
    local savedNames = rawget(_G, "C_Item")
    _G.C_Item = nil
    eq(P.WritName({ writID = 1, name = "Big Bronze Knife" }), "Craftsman's Writ: Big Bronze Knife", "writ fallback is the full name")
    eq(P.CrateName({ itemID = 2, name = "Expert Ore" }), "Waylaid Crate: Expert Ore", "crate fallback is the full name")
    eq(P.CrateName({ itemID = 3, name = "Waylaid Crate", labeled = false }), "Waylaid Crate", "the unlabeled crate keeps its own name")
    _G.C_Item = { GetItemNameByID = function(id) return id == 2 and "Waylaid Crate: Expert Ore (game)" or nil end }
    eq(P.CrateName({ itemID = 2, name = "Expert Ore" }), "Waylaid Crate: Expert Ore (game)", "the game's cached name wins")
    eq(P.ItemLabel(9, "Dream Dust"), "Dream Dust", "uncached items use the fallback")
    _G.C_Item = savedNames
end

do
    local rowA = { itemID = 10, name = "A" }
    local rowB = { itemID = 12, name = "B" }
    local plain = { itemID = 13, name = "Waylaid Crate", labeled = false }
    local buyRef = { itemID = 14, name = "D" }
    local fillMat = { itemID = 20, name = "Dust", count = 5 }
    local data = { WaylaidCrates = { rowA, rowB }, UnlabeledCrate = plain }
    local cplan = { cost = 0, gain = 0, short = 0, lines = {
        { kind = "crate", ref = rowA, count = 2, owned = true, cost = 0, gain = 40 },
        { kind = "receipt", count = 5, bought = 1, crateRef = buyRef, cost = 0, gain = 250 },
    } }
    local prices = { [10] = 50, [12] = 60, [13] = 70, [14] = 80, [20] = 3 }
    local owned = { [10] = 3, [12] = 2, [13] = 1, [20] = 10 }
    local bmap = { [rowA] = fillMat }
    local allBags = P.RepriceLines(cplan, prices, { owned = owned, onQuest = {}, data = data }, bmap)
    eq(allBags.fromBank, nil, "crates and empties in bags need no bank trip")
    local split = P.RepriceLines(cplan, prices,
        { owned = owned, bags = { [10] = 1, [13] = 1, [20] = 10 }, onQuest = {}, data = data }, bmap)
    eq(split.lines[1].fromBank, 1, "owned labeled crate: bags first, the rest from the bank")
    eq(split.lines[2].fromBank, 3, "owned empties: bags of every empty crate type first, then the bank")
    eq(split.fromBank[10], 2, "one owned crate and one empty of the same type from the bank")
    eq(split.fromBank[12], 2, "then the next empty crate type in data order")
    eq(split.fromBank[13], nil, "the unlabeled crate in the bags is used first")
    eq(split.cost, allBags.cost, "owned crates and empties stay free wherever they sit")
    eq(split.lines[1].cost, 2 * 5 * 3, "owned crate: fill only")
    eq(split.lines[2].cost, 80, "receipts: only the bought empty")
    eq(P.BankText(split, bmap, {}), "2 Waylaid Crate: A, 2 Waylaid Crate: B", "bank list names the crates")

    local r = { mode = "rep", target = 250, input = { owned = owned, onQuest = {}, data = data }, bundleOf = bmap, plan = split,
        options = { { level = 0, plan = split } }, selected = 1, cands = { unpriced = {} } }
    local joined = {}
    for _, e in ipairs(P.Entries(r)) do joined[#joined + 1] = e.text end
    joined = table.concat(joined, "|")
    ok(joined:find("4x empty crates you have |cffff8800(3 from bank)|r", 1, true), "the owned empties row notes its bank part: " .. joined)
    ok(joined:find("2x Waylaid Crate: A |cff9d9d9d(owned)|r |cffff8800(1 from bank)|r", 1, true), "owned crate row: " .. joined)

    local howTo = P.ReceiptHowTo({ receipt = split.lines[2], lines = split.lines }, r)
    ok(howTo:find("Put one on each empty crate and turn it in.", 1, true), "mixed empties: generic crate: " .. howTo)
    local allBought = { kind = "receipt", count = 3, bought = 3, crateRef = buyRef }
    ok(P.ReceiptHowTo({ receipt = allBought, lines = { allBought } }, { plan = { lines = {} } }):find("each empty Waylaid Crate: D", 1, true),
        "all empties bought: their type is named")
    local noneBought = { kind = "receipt", count = 3, bought = 0 }
    ok(P.ReceiptHowTo({ receipt = noneBought, lines = { noneBought } }, { plan = { lines = {} } }):find("each empty crate and", 1, true))

    local shown = { cost = 0, gain = 0, short = 0, lines = { { kind = "crate", ref = rowA, count = 1, owned = false, cost = 0, gain = 20 } },
        fromBank = { [20] = 5 } }
    local rv = { mode = "favor", target = 20, input = { owned = {}, onQuest = {} }, bundleOf = {}, plan = shown, selected = 1,
        options = { { level = 0, plan = shown } }, cands = { unpriced = {} } }
    rv.view = setmetatable({ plan = shown, bundleOf = bmap, input = { owned = {}, onQuest = {} } }, { __index = rv })
    ok(P.Summary(rv).text:find("Get from your bank first: 5 Dust", 1, true), "summary reads the bundles of the shown option's round")
end
