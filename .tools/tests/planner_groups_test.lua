addon("Core/UI.lua")
ns.RegisterFeature = function() end
addon("Features/WritCrate/WritPlanCore.lua"); addon("Features/WritCrate/WritPlanOptions.lua"); addon("Features/WritCrate/WritPlanPrice.lua"); addon("Features/WritCrate/WritPlanRows.lua"); addon("Features/WritCrate/WritPlanText.lua"); addon("Features/WritCrate/WritPlanRun.lua"); addon("Features/WritCrate/WritPlanDepth.lua"); addon("Features/WritCrate/WritPlanList.lua"); addon("Features/WritCrate/WritPlanEvents.lua"); addon("Features/WritCrate/UI/AHHost.lua"); addon("Features/WritCrate/UI/AHButton.lua"); addon("Features/WritCrate/UI/Layout.lua"); addon("Features/WritCrate/UI/Page.lua"); addon("Features/WritCrate/WritCratePlanner.lua")
local P = ns.WritPlanner

do
    local w1 = { name = "Writ One", zone = "Ashenvale", qty = 1, writID = 501 }
    local w2 = { name = "Writ Two", zone = "Duskwood", qty = 1 }
    local w3 = { name = "Writ Three", zone = "Ashenvale", qty = 1 }
    local er = { input = { owned = {}, onQuest = {} }, bundleOf = {}, plan = { lines = {
        { kind = "writ", ref = w1, zone = "Ashenvale", cost = 120, gain = 75 },
        { kind = "writ", ref = w2, zone = "Duskwood", cost = 50, gain = 75 },
        { kind = "writ", ref = w3, zone = "Ashenvale", cost = 10, gain = 125 },
        { kind = "receipt", count = 2, cost = 30, gain = 100 },
    } } }
    local e = P.Entries(er)
    local shape = {}
    for _, x in ipairs(e) do shape[#shape + 1] = x.header and ("[" .. x.text .. "]") or x.text end
    eq(table.concat(shape, "|"), "[- Ashenvale (2)]|Craftsman's Writ: Writ One|Craftsman's Writ: Writ Three|[- Duskwood (1)]|Craftsman's Writ: Writ Two|[- Receipts (2)]|2x empty crates you have|2x Forged Delivery Receipt|"
        .. "|cff9d9d9dBuy 2 receipts at the Scribe with your Favor. Put one on each empty crate and turn it in.|r",
        "rows grouped by zone in plan order, crates and receipts last")
    eq(e[2].indent, true, "rows under a header are indented")
    eq(e[2].itemID, 501, "a writ row shows the writ's own item tooltip")
    eq(e[2].right, "1s 20c", "cost in the right column"); eq(e[2].extra, "+75", "rep in its own column")
    local receiptOnly = P.Entries({ input = { owned = {} }, bundleOf = {}, plan = { lines = {
        { kind = "receipt", count = 1, cost = 30, gain = 50 } } } })
    eq(receiptOnly[1].header, true, "receipt-only plan still gets its Receipts steps"); eq(receiptOnly[2].indent, true)
end

do
    local w1 = { name = "Writ One", zone = "Ashenvale", qty = 1 }
    local w2 = { name = "Writ Two", zone = "Duskwood", qty = 1 }
    local lines = {
        { kind = "writ", ref = w1, zone = "Ashenvale", cost = 120, gain = 75 },
        { kind = "writ", ref = w2, zone = "Duskwood", cost = 50, gain = 75 },
        { kind = "receipt", count = 2, cost = 30, gain = 100 },
    }
    local fplan = { lines = lines, cost = 200, gain = 250, zones = 2, short = 0 }
    local r = { mode = "rep", target = 250, input = { owned = {}, onQuest = {} }, bundleOf = {}, cands = { unpriced = {} },
        plan = fplan, options = { { level = 0, plan = fplan }, { level = 0.05, plan = fplan } } }
    local function shape(entries)
        local out = {}
        for _, e in ipairs(entries) do
            out[#out + 1] = e.header and ("[" .. e.text .. "]") or e.text
        end
        return table.concat(out, "|")
    end
    local folded = P.Entries(r, { closed = { Ashenvale = true } })
    ok(shape(folded):find("Ashenvale %(1%)%]|%[") ~= nil, "a zone named in closed stays folded: " .. shape(folded))
    ok(shape(folded):find("Duskwood (1)]|Craftsman's Writ: Writ Two", 1, true) ~= nil, "a zone not named in closed shows its writs: " .. shape(folded))
    ok(folded[1].text:find("Ashenvale (1)", 1, true) and folded[1].data and folded[1].data.group == "Ashenvale", "zone header: name (count): " .. folded[1].text)
    eq(folded[1].right, "1s 20c", "header cost like its rows"); eq(folded[1].extra, "+75", "header rep in the same column as its rows")
    local other
    for _, e in ipairs(folded) do if e.header and e.text:find("Receipts", 1, true) then other = e end end
    ok(other.text:find("Receipts (2)", 1, true) and other.extra == "+100", "receipts group counts items and rep: " .. other.text)
    eq(#P.Entries(r, { closed = { Ashenvale = true, Duskwood = true, Receipts = true } }), 3, "every zone named in closed is folded")
    ok(#P.Entries(r, { closed = {} }) > 3, "no zone closed: every zone is open")
    eq(#P.Entries(r), #P.Entries(r, { closed = {} }), "no view: every zone is open")

    r.standing = {}
    P.state.view = { closed = { Ashenvale = true, Duskwood = true, Receipts = true } }
    local ds = P.DrawState(r)
    eq(ds.picked, false, "nothing picked: not picked"); eq(#ds.rows, 2, "only the options")
    r.selected = 2
    ds = P.DrawState(r)
    eq(ds.picked, true, "picked")
    eq(ds.rows[1].header, true, "the rows hold the writ list")
    eq(#ds.rows, 3, "zones folded")
    eq(r.selected, 2, "and the option stays picked")
end

do
    local textiles = { itemID = 248688, name = "Journeyman Textiles" }
    local empty = { itemID = 248549, name = "Waylaid Crate", labeled = false }
    local rplan = { cost = 0, gain = 3100, zones = 0, short = 0, favor = { need = 930, fromBalance = 160, fromCrates = 770 }, lines = {
        { kind = "receipt", count = 62, bought = 62, crateRef = empty, cost = 1812, gain = 3100 },
        { kind = "crate", ref = textiles, count = 77, owned = false, cost = 274257, gain = 770 },
    } }
    local rr = { mode = "rep", target = 3100, plan = rplan, input = { owned = {}, onQuest = {} },
        bundleOf = { [textiles] = { name = "Wool Cloth", count = 20 } }, cands = { unpriced = {} } }
    ns.Data.DeliveryReceipt = 262902
    local e = P.Entries(rr)
    local texts = {}
    for _, x in ipairs(e) do texts[#texts + 1] = x.text end
    local joined = table.concat(texts, "|")
    ok(e[1].header and e[1].text:find("Receipts (62)", 1, true), "receipts group titled with the receipt count: " .. e[1].text)
    eq(e[1].extra, "+3,100", "group rep is the receipts' rep")
    ok(joined:find("77x Waylaid Crate: Journeyman Textiles|62x Waylaid Crate |cff9d9d9d(empty)|r|62x Forged Delivery Receipt|", 1, true),
        "items listed like the Favor view, no step numbers: " .. joined)
    local howTo = e[#e]
    eq(howTo.text, "|cff9d9d9dFill and turn in every Waylaid Crate: Journeyman Textiles for Favor. Buy 62 receipts at the Scribe "
        .. "with that and your own Favor. Put one on each empty Waylaid Crate and turn it in.|r", "one plain how-to line from the plan")
    eq(howTo.right, nil, "the how-to has no right column, so it wraps")
    ok(howTo.tooltip:find("KLH Fill Crate", 1, true) and howTo.tooltip:find("Uncertified Scribe", 1, true), "its tooltip names the Scribe and the macros")
    local fill, trade
    for _, x in ipairs(e) do
        if x.text:find("Journeyman Textiles", 1, true) and x.right then fill = x end
        if x.text:find("Forged Delivery Receipt", 1, true) then trade = x end
    end
    eq(trade.itemID, 262902, "the receipt row shows the receipt's item tooltip")
    ok(fill.tooltip:find("20 Wool Cloth", 1, true), "fill step names the bundle: " .. fill.tooltip)
    eq(fill.extra, "+770 Favor")
    eq(trade.extra, "+3,100", "receipt row: rep"); eq(trade.right, nil, "and no cost")
    ok(trade.tooltip:find("930 Favor", 1, true) and trade.tooltip:find("Uncertified Scribe", 1, true), trade.tooltip)
end

do
    local w = { name = "W", zone = "Z", writID = 1, itemID = 2, qty = 1 }
    local line = { kind = "writ", ref = w, zone = "Z", cost = 10, gain = 75 }
    local p1 = { cost = 10, gain = 75, zones = 1, short = 0, lines = { line } }
    local p2 = { cost = 12, gain = 75, zones = 1, short = 0, lines = { line } }
    local r = { mode = "rep", target = 75, input = { owned = {}, onQuest = {} }, bundleOf = {}, cands = { unpriced = {} },
        plan = p1, options = { { level = 0, plan = p1, marks = { [2] = { live = true, short = 0 } } }, { level = 0.05, plan = p2 } } }
    local rows = P.OptionRows(r)
    local function popupText(i)
        local out = {}
        for _, l in ipairs(rows[i].tooltipLines) do out[#out + 1] = l.left end
        return table.concat(out, "|")
    end
    ok(not popupText(2):find("none listed", 1, true), "an option without marks does not borrow another option's notes")
    r.selected = 1
    local e = P.Entries(setmetatable({ plan = p1, option = r.options[1] }, { __index = r }))
    local texts = {}
    for _, x in ipairs(e) do texts[#texts + 1] = x.text end
    ok(table.concat(texts, "|"):find("(none listed)", 1, true), "an option view shows its own notes")
    r.options[2].marks = { [2] = { short = 3, atScan = true } }
    e = P.Entries(setmetatable({ plan = p2, option = r.options[2] }, { __index = r }))
    texts = {}
    for _, x in ipairs(e) do texts[#texts + 1] = x.text end
    ok(table.concat(texts, "|"):find("(only 3 listed at last scan)", 1, true), "marks added later are read live")
end

do
    local bcrate = { itemID = 10, name = "Artisan Curiosities" }
    local bundle = { itemID = 11176, name = "Dream Dust", count = 20 }
    local bwrit = { writID = 1, itemID = 14343, item = "Small Brilliant Shard", qty = 4, questID = 7, name = "Shards" }
    local bplan = { cost = 0, gain = 0, short = 0, lines = {
        { kind = "writ", ref = bwrit, count = 1, cost = 0, gain = 50, zone = "Z" },
        { kind = "crate", ref = bcrate, count = 2, owned = true, cost = 0, gain = 40 },
    } }
    local input = { owned = { [11176] = 13, [14343] = 4 }, bags = { [11176] = 4 }, onQuest = {}, bankAt = 1000 }
    local bmap = { [bcrate] = bundle }
    local priced = P.RepriceLines(bplan, { [1] = 500, [11176] = 100, [14343] = 50 }, input, bmap)
    eq(priced.fromBank[11176], 9); eq(priced.fromBank[14343], 4)
    eq(priced.ownValue, 13 * 100 + 4 * 50)
    eq(P.BankText(priced, bmap, {}), "4 Small Brilliant Shard, 9 Dream Dust", "bank list in bplan order")
    eq(P.BankText({ lines = bplan.lines }, bmap, {}), nil, "no bank list without bank use")
    eq(P.CostSplit(priced), "Cost 47s 00c: buy 32s 00c, your mats 15s 00c")
    eq(P.BankAge(1000, 1000 + 3600), "", "fresh bank scan says nothing")
    eq(P.BankAge(1000, 1000 + 86400), " (bank seen 1 day ago)")
    eq(P.BankAge(1000, 1000 + 3 * 86400), " (bank seen 3 days ago)")
    eq(P.BankAge(nil, 5), "")

    local r = { mode = "rep", target = 90, input = input, bundleOf = bmap, plan = priced,
        options = { { level = 0, plan = priced } }, selected = 1, cands = { unpriced = {} } }
    local btext = P.Summary(r).text
    ok(btext:find("Get from your bank first: 4 Small Brilliant Shard, 9 Dream Dust", 1, true), "summary lists the bank trip")
    ok(btext:find("your mats 15s", 1, true), "summary splits the cost")
    local all = {}
    for _, e in ipairs(P.Entries(r)) do all[#all + 1] = e.text end
    local joined = table.concat(all, "|")
    ok(joined:find("(4 from bank)", 1, true), "writ line notes its bank part")
    ok(joined:find("(9 from bank)", 1, true), "crate line notes its bank part")
    local tip = P.PlanLines(r, r.options[1])
    local found = {}
    for _, l in ipairs(tip) do found[l.left] = l end
    ok(found["  Your mats"] and found["  To buy"], "tooltip splits the cost")
    ok(has(tip, nil, nil, function(l) return l.warn and l.left:find("Get from your bank first", 1, true) end), "tooltip warns about the bank")
end

do
    local tipCrate = { itemID = 30, name = "Expert Ingots" }
    local emptyRef = { itemID = 31, name = "Apprentice Herbs" }
    local lines = {
        { kind = "crate", ref = tipCrate, count = 2, owned = true, cost = 10, gain = 60 },
        { kind = "receipt", count = 3, bought = 2, crateRef = emptyRef, cost = 5, gain = 150 },
    }
    local favorRows = P.Entries({ mode = "favor", input = { owned = {}, onQuest = {} }, bundleOf = {}, plan = { lines = { lines[1] } } })
    local crateRow = find(favorRows, "text", nil, function(x) return x.text:find("Expert Ingots", 1, true) end)
    eq(crateRow.itemID, 30, "a crate row shows the crate's item tooltip")
    local repRows = P.Entries({ mode = "rep", input = { owned = {}, onQuest = {} }, bundleOf = {}, plan = { lines = lines } })
    local fill = find(repRows, "text", nil, function(x) return x.text:find("2x Waylaid Crate: Expert Ingots", 1, true) and x.right end)
    local buy = find(repRows, "text", nil, function(x) return x.text:find("2x Waylaid Crate: Apprentice Herbs", 1, true) end)
    eq(fill.itemID, 30, "the receipt step's fill row shows the crate")
    eq(buy.itemID, 31, "the buy row shows the empty crate")
end
