local K = setfenv(assert(loadfile(".tools/tests/craftdemand_kit.lua")), getfenv(1))()

local function Items()
    local items = K.Items()
    items[20], items[21] = { matprice = 300 }, { matprice = 200 }
    return items
end

local function Titles(m)
    local out = {}
    for _, section in ipairs(m.sections) do
        out[#out + 1] = ("%s %d:"):format(section.key, section.count)
        for _, r in ipairs(section.rows) do out[#out + 1] = r.entry.name .. (r.entry.cooldown and "*" or "") end
    end
    return table.concat(out, ",")
end

local function Row(ref) return ns.CraftDemand.View.Row(ref.entry, ref.e) end

local function Cells(row)
    local out = {}
    for _, key in ipairs({ "rate", "sold", "profit", "gold" }) do
        local c = row.cells[key]
        out[#out + 1] = c.text .. (c.color and "[" .. c.color .. "]" or "")
    end
    return table.concat(out, " ")
end

do
    local tsm = K.Tsm(Items())
    local fx = K.Build({ tsm = tsm })
    local D = fx.D
    local spec = fx.spec
    eq(spec.key, "CraftDemand"); eq(spec.title, "TradeSkillMaster Craft Demand"); eq(spec.page, nil); eq(spec.pageTitle, "Crafting"); eq(spec.pageOrder, 6); eq(spec.alwaysOn, true)
    eq(table.concat(spec.requires, ","), "TradeSkillMaster"); eq(spec.optional, nil)
    eq(spec.hub.section.id, "crafting"); eq(spec.hub.section.group, "tools"); eq(spec.hub.section.order, 10)
    eq(spec.hub.section.title, "Crafting"); eq(spec.hub.section.icon, "hubCrafting"); eq(spec.hub.today, nil)
    eq(spec.defaults.profile, "regular"); eq(spec.defaults.passOnly, nil, "the hide option is gone"); eq(spec.defaults.tooltips, true)

    local C = D.Catalog
    eq(#C.Entries(), 5, "one entry per recipe"); eq(C.Entries()[1].name, "Best"); eq(C.Entries()[4].cooldown, 7200); eq(C.Entries()[1].cooldown, nil)
    ok(C.Entries()[1].recipes == C.Recipes(2), "an entry carries every recipe of its item"); eq(C.Recipes(99), nil)
    eq(C.Bound(20), false, "no bound list: nothing is farmed")
    local mark = C.Mark()
    ns.Data.Recipes.bound = { [20] = true }
    eq(C.Bound(20), true); eq(C.Bound(21), false); eq(C.Bound("20"), false)
    C.Reset(); ok(C.Mark() ~= mark, "the bound list is part of the data mark")
    ns.Data.Recipes.bound = nil; C.Reset()
    eq(C.ProfessionName(197), "Tailoring"); eq(C.Professions()[1].name, "Alchemy"); eq(#C.Professions(), 2)
    eq(C.Mine(), nil, "no profession API: unknown")
    local restore = K.Globals({ GetProfessions = function() return 1, nil, 3 end,
        GetProfessionInfo = function(i) return "n", "t", 1, 1, 1, 1, i == 1 and 197 or 999 end })
    local mine = C.Mine()
    eq(mine[197], true, "the seventh return is the skill line"); eq(mine[999], nil, "a line without recipes is left out")
    restore()
    restore = K.Globals({ GetProfessions = function() error("x") end, GetProfessionInfo = function() end })
    eq(C.Mine(), nil, "a failing API is no answer")
    restore()

    eq(D.Sort(), "regular"); eq(D.PassOnly, nil); eq(D.Tooltips(), true); eq(D.Profession(), "mine")
    D.SetProfession(171); eq(D.Profession(), 171); D.SetProfession(5); eq(D.Profession(), "mine", "an unknown profession")
    D.SetProfession("all")

    local Scan = D.Scan
    eq(Scan.Passed("regular"), nil, "nothing before the first evaluation"); eq(D.View.Count(), nil)
    eq(D.View.State(), "Open Crafting to evaluate recipes"); eq(D.View.Model().state, "idle")
    eq(#tsm.asked, 0, "none of them asked TSM")
    Scan.STEP = 2
    local notes, done = 0, 0
    Scan.OnChange("test", function() notes = notes + 1 end)
    local info = Scan.Start("regular", function() done = done + 1 end)
    eq(info.done, 0); eq(info.total, 5); eq(D.View.Model().state, "scanning")
    eq(fx.Step(), 1); eq(info.done, 2); eq(Scan.Passed("regular"), nil, "not while evaluating")
    local partial = D.View.Model()
    eq(partial.done, 2); eq(partial.total, 5); eq(Titles(partial), "pass 2:,Best,Good")
    ok(Scan.Start("regular") == info, "a second start joins the running scan")
    fx.Run()
    eq(info.complete, true); eq(done, 1); eq(Scan.Passed("regular"), 2); ok(notes >= 4, "listeners hear every step")
    local asked = #tsm.asked
    ok(Scan.Start("regular", function() done = done + 1 end) == info, "a finished scan is kept")
    eq(done, 2); eq(#tsm.asked, asked, "and answers at once without TSM")

    local m = D.View.Model()
    eq(m.state, "ready"); eq(m.passed, 2); eq(m.matched, 5); eq(m.found, 5); eq(m.listed, 2)
    eq(Titles(m), "pass 2:,Best,Good,fail 1:,loss 1:,nodata 1:", "only Pass is open; the others keep their counts")
    local ref = m.sections[1].rows[1]
    ok(ref.e == D.Scan.Info("regular").evals[ref.entry], "a section row is a light ref to the recipe and its evaluation")
    local best = Row(ref)
    eq(best.profession, "Tailoring"); eq(best.learned, true); eq(Cells(best), "50% 20 30.0g 30.0g"); eq(best.cells.gold.color, nil)
    eq(best.item, 2); eq(m.label, "All professions"); eq(m.single, false); eq(m.sections[1].title, "Pass"); eq(m.sections[2].title, "Fails a gate")
    eq(m.sections[3].title, "No profit"); eq(m.sections[4].title, "No data"); eq(m.sections[2].collapsed, true)
    for _, key in ipairs({ "fail", "loss", "nodata" }) do D.SetCollapsed(key, false) end
    m = D.View.Model()
    eq(Titles(m), "pass 2:,Best,Good,fail 1:,Miss,loss 1:,Loss*,nodata 1:,Gap"); eq(m.listed, 5)
    eq(Cells(Row(m.sections[2].rows[1])), "25% 2.5 50s -[grey]", "a failing row has no gold a day")
    eq(Cells(Row(m.sections[3].rows[1])), "50% 20 none[red] -[grey]"); eq(Cells(Row(m.sections[4].rows[1])), "-[grey] -[grey] -[grey] -[grey]")
    eq(Row(m.sections[4].rows[1]).learned, false); eq(Row(m.sections[4].rows[1]).profession, "Alchemy")
    local V, T = D.View, D.Logic.TIER
    local gate = { key = "saleRate", label = "Sale rate", kind = "percent", value = 0.05, needs = 0.4 }
    local failing = { tier = T.FAIL, profit = 123456, cost = 5, saleRate = 0.05, soldPerDay = 0.04, fail = gate }
    eq(Cells({ cells = V.Cells(failing) }), "5%[warn] <0.1 12.3g -[grey]", "the failing property's cell is the warning")
    local LOSS = fx.D.Logic.TIER.LOSS
    eq(Cells({ cells = V.Cells({ tier = LOSS, cost = 5, saleRate = 0.5, soldPerDay = 20, loss = 12000 }) }), "50% 20 -1.2g[red] -[grey]",
        "a known loss is a red negative profit")
    eq(Cells({ cells = V.Cells({ tier = LOSS, cost = 5, saleRate = 0.5, soldPerDay = 20, loss = 0 }) }), "50% 20 0c[red] -[grey]", "break-even is a red zero")
    eq(Cells({ cells = V.Cells({ tier = LOSS, cost = 5, noSales = true, loss = 300 }) }), "-[grey] -[grey] -3s[red] -[grey]", "also without sales figures")
    eq(Cells({ cells = V.Cells({ tier = LOSS, cost = 5, saleRate = 0.5, soldPerDay = 20 }) }), "50% 20 none[red] -[grey]", "an unknown loss keeps the word")
    gate.key = "soldPerDay"
    eq(Cells({ cells = V.Cells(failing) }), "5% <0.1[warn] 12.3g -[grey]")
    gate.key = "profit"
    eq(Cells({ cells = V.Cells(failing) }), "5% <0.1 12.3g[warn] -[grey]")
    gate.key = nil
    eq(Cells({ cells = V.Cells(failing) }), "5% <0.1 12.3g -[grey]", "a gate without a column adds nothing to the row")
    eq(Cells({ cells = V.Cells({ tier = T.PASS, gold = 1234567, profit = 45 }) }), "-[grey] -[grey] 45c 123g")
    D.SetProfession(171)
    m = D.View.Model()
    eq(Titles(m), "fail 1:,Miss,loss 1:,Loss*,nodata 1:,Gap", "an empty section is left out"); eq(m.passed, 0); eq(m.matched, 3)
    eq(m.label, "Alchemy"); eq(m.single, true, "one profession listed")
    eq(D.View.Count(), "0"); eq(D.View.State(), "0 recipes pass")
    D.SetProfession("mine")
    eq(D.View.Model().label, "All professions", "without the profession API mine falls back to all")
    restore = K.Globals({ GetProfessions = function() return 1 end, GetProfessionInfo = function() return "n", "t", 1, 1, 1, 1, 197 end })
    m = D.View.Model()
    eq(m.label, "My professions"); eq(Titles(m), "pass 2:,Best,Good"); eq(m.matched, 2); eq(m.single, true)
    local text, style = D.View.Count()
    eq(text, "2"); eq(style, "green"); eq(D.View.State(), "2 recipes pass")
    local choices = D.View.Choices()
    eq(choices[1].text, "My professions"); eq(choices[1].button, "My professions"); eq(choices[2].text, "All professions"); eq(choices[2].button, "All professions")
    eq(choices[3].divider, true); eq(choices[4].text, "Alchemy"); eq(choices[4].button, "Alchemy"); eq(choices[5].key, 197); eq(#choices, 5)
    eq(D.View.PROFILES[1].text, "High volume"); eq(D.View.PROFILES[2].key, "regular"); eq(D.View.LEARNED[1].short, "All")
    restore()
    eq(D.View.Choices()[1].disabled, true, "My professions cannot be picked without the API")
    D.SetProfession("all")
    m = D.View.Model()
    eq(D.View.ROW_CAP, nil, "no row cap"); eq(m.capped, nil)
    eq(m.listed, 5); eq(Titles(m), "pass 2:,Best,Good,fail 1:,Miss,loss 1:,Loss*,nodata 1:,Gap", "every row of an open section is listed")

    asked = #tsm.asked
    local fresh = Scan.Refresh("regular")
    ok(fresh ~= info, "Refresh starts over"); eq(Scan.Passed("regular"), nil)
    fx.Run()
    ok(#tsm.asked > asked, "and asks TSM again"); eq(Scan.Passed("regular"), 2)
    eq(Scan.Start("junk"), nil)

    tsm.items[2].error = true
    Scan.Refresh("regular")
    fx.Run()
    eq(Scan.Info("regular").complete, true, "a TSM error inside a read is a missing value, not a stuck scan")
    tsm.items[2].error = nil
    fx.restore()
end

do
    local tsm = K.Tsm(Items())
    tsm.eval = function(source) return source == "(netprice - 300) * 2" and 99 or source == "netprice - 300" and 50 or nil end
    local fx = K.Build({ tsm = tsm, db = { ["g@ @userData@customPriceSources"] = { regprofit = "netprice - crafting", reggold = "regprofit * 2" } } })
    local D = fx.D
    local Tip = D.Tooltip
    local tip = K.Tip()
    eq(Tip.AddBlock(tip, 99), false, "an item no recipe makes"); eq(#tip.lines, 0)
    eq(Tip.AddBlock(tip, 2), true)
    local G, S, WHITE = "|cffffd70ag|r", "|cffc7c7cfs|r", "|cffffffff"
    eq(tip:Text(), table.concat({ " ", "KLH Demand = Regular (" .. WHITE .. "passes|r)", "  Gold per day = 30" .. G,
        "  Crafting cost = 10" .. G .. " (" .. WHITE .. "30|r" .. G .. WHITE .. " profit|r)", "  Sale rate = 50%", "  Sold per day = 20" }, "\n"),
        "TSM's shape: a heading, indented label and value pairs, coin letters in their colours")
    eq(tip.colors, 6, "each pair carries both colours"); eq(fx.colors[1], "white", "values are white"); eq(fx.colors[2], "gold", "the heading is gold")
    eq(tip.shows, 0, "the game shows the tooltip after the post calls; the block never shows it again")
    eq(Tip.Text({ { text = "a" }, { text = "b", color = "red" }, { coins = 4512 }, { coins = 12, color = "green" } }),
        "a" .. WHITE .. "b|r45" .. S .. " 12|cffeda55fc|r" .. WHITE .. "12|r|cffeda55fc|r")
    local asked = #tsm.asked
    eq(Tip.AddBlock(tip, 2), false, "the block is added once per tooltip"); eq(#tip.lines, 6)
    tip:Clear()
    eq(Tip.AddBlock(tip, 2), true); eq(#tsm.asked, asked, "a rebuild within five seconds does not ask TSM again")
    fx.now = fx.now + 6
    tip:Clear()
    Tip.AddBlock(tip, 2)
    ok(#tsm.asked > asked, "after that it does")
    tip:Clear()
    Tip.AddBlock(tip, 6)
    eq(tip.lines[2], "KLH Demand = Regular (" .. WHITE .. "no cost|r)"); eq(tip.lines[3], "  Missing price = item 22"); eq(#tip.lines, 3)
    tsm.items[22] = { matprice = 300 }
    fx.now = fx.now + 6
    tip:Clear()
    Tip.AddBlock(tip, 6)
    eq(tip:Text(), " \nKLH Demand = Regular (" .. WHITE .. "passes|r)\n  Gold per day = 99|cffeda55fc|r\n  Crafting cost = 3" .. S .. " (" .. WHITE
        .. "50|r|cffeda55fc|r" .. WHITE .. " profit|r)", "an unlearned recipe is judged through the saved texts at its material cost")
    D.Scan.Start("regular"); fx.Run()
    local scanned = D.Scan.Info("regular").byItem[6]
    eq(scanned.tier, D.Logic.TIER.PASS); eq(scanned.cost, nil, "the scan sends no material cost string for a priced row")
    fx.now = fx.now + 6
    tip:Clear()
    Tip.AddBlock(tip, 6)
    ok(tip:Text():find("Crafting cost = 3" .. S, 1, true), "the tooltip reads it from TSM when shown: " .. tip:Text())
    eq(scanned.cost, 300, "and keeps it with the eval")
    fx.char.craftDemand.sort = "high"
    tip:Clear()
    Tip.AddBlock(tip, 2)
    eq(tip.lines[2], "KLH Demand = High volume (" .. WHITE .. "passes|r)", "the character's profile")
    eq(Tip.AddBlock({}, 2), false); eq(Tip.AddBlock(tip, "2"), false); eq(Tip.AddBlock(nil, 2), false)

    local named = K.Tip()
    named:AddLine("KLH Demand for Cloth")
    eq(Tip.AddBlock(named, 2), true, "an item line that merely starts with the words is no block")

    local posts = {}
    local game, ref, other = K.Tip(), K.Tip(), K.Tip()
    local restore = K.Globals({ GameTooltip = game, ItemRefTooltip = ref, Enum = { TooltipDataType = { Item = 0 } },
        TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) posts[#posts + 1] = { kind, fn } end } })
    eq(Tip.Watch(), true); eq(Tip.Watch(), true); eq(#posts, 1, "registered once"); eq(posts[1][1], 0)
    local post = posts[1][2]
    post(game, { id = 2 })
    eq(#game.lines, 0, "nothing before the feature runs")
    fx.spec.enable()
    eq(#posts, 1, "enable does not register again")
    post(game, { id = 2 }); post(ref, { id = 3 }); post(other, { id = 2 }); post(game, { id = 99 }); post(game, {}); post(game, nil)
    eq(game.lines[2], "KLH Demand = High volume (" .. WHITE .. "passes|r)"); eq(#game.lines, 6); eq(ref.lines[2], game.lines[2])
    eq(#other.lines, 0, "only the game tooltip and the link tooltip")
    game:Clear()
    fx.settings.tooltips = false
    post(game, { id = 2 })
    eq(#game.lines, 0, "the option switches the lines off")
    fx.settings.tooltips = true
    game.AddDoubleLine = function() error("boom") end
    post(game, { id = 2 })
    eq(#(fx.errors or {}), 1, "an error goes to the error handler, not into the tooltip code")
    restore()
    fx.restore()
end

do
    local tsm = K.Tsm(Items(), { invalid = { reggold = true } })
    local fx = K.Build({ tsm = tsm })
    local D = fx.D
    local tip = K.Tip()
    D.Tooltip.AddBlock(tip, 2)
    eq(tip:Text(), " \nKLH Demand = Regular (|cffffffffsetup needed|r)", "one line while a source is not valid")
    local info = D.Scan.Start("regular")
    eq(info.complete, true); eq(table.concat(info.setup, ","), "reggold"); eq(D.Scan.Passed("regular"), nil)
    local m = D.View.Model()
    eq(m.state, "setup"); eq(table.concat(m.missing, ","), "reggold"); eq(#m.sections, 0); eq(D.View.Count(), nil)

    fx.spec.enable()
    local run = fx.commands.demand
    run("")
    eq(table.concat(fx.toggles, ","), "crafting", "the bare command opens the page"); eq(#fx.printed, 0)
    run("high")
    eq(fx.char.craftDemand.sort, "high"); eq(fx.Printed("Craft Demand [High volume] /klh demand | high | regular | premium | summary | setup"), 1)
    run("ALL"); run("pass")
    eq(fx.char.craftDemand.passOnly, nil, "the old words only report"); eq(fx.char.craftDemand.collapsed, nil)
    run("junk")
    eq(fx.char.craftDemand.sort, "high", "an unknown word only reports")
    ok(fx.refreshes >= 1, "a profile change refreshes the hub")
    fx.printed = {}
    run("setup")
    eq(fx.Printed("reggold: missing or not valid"), 1); eq(fx.Printed("hvgold: valid"), 1)
    eq(fx.Printed("docs/4. Deep Dive/Craft Demand.md"), 1)
    fx.printed = {}
    run("summary")
    eq(fx.Printed("evaluating recipes"), 1); eq(fx.Printed("High volume:"), 0)
    fx.Run()
    eq(fx.Printed("High volume: 3 of 5 recipes pass"), 1); eq(fx.Printed("Regular: Create the TSM custom sources reggold"), 1)
    eq(fx.Printed("Premium: 1 of 5 recipes pass"), 1)
    fx.printed = {}
    run("summary")
    eq(fx.Printed("evaluating recipes"), 0, "cached scans answer at once"); eq(fx.Printed("High volume: 3 of 5 recipes pass"), 1)

    local o = fx.spec.options()
    eq(o.profile.get(), "regular"); eq(o.profile.values.high, "High volume"); eq(table.concat(o.profile.sorting, ","), "high,regular,premium")
    o.profile.set(nil, "premium")
    eq(fx.settings.profile, "premium"); eq(fx.char.craftDemand.sort, nil, "the option replaces the character's pick"); eq(D.Sort(), "premium")
    eq(o.passOnly, nil, "no hide option"); eq(o.tooltips.order, 2)
    eq(o.tooltips.get(), true)
    o.tooltips.set(nil, false)
    eq(D.Tooltips(), false)
    fx.settings = {}
    fx.spec.onReset()
    eq(D.Sort(), "regular", "a reset profile gives the defaults back"); eq(D.Tooltips(), true)
    fx.restore()
end

do
    local fx = K.Build({})
    local D = fx.D
    eq(D.Tsm.Available(), false); eq(D.View.Model().state, "notsm")
    local tip = K.Tip()
    D.Tooltip.AddBlock(tip, 2)
    eq(tip:Text(), " \nKLH Demand = Regular (|cffffffffsetup needed|r)")
    fx.spec.enable()
    fx.commands.demand("summary")
    eq(fx.Printed("needs TradeSkillMaster"), 1)
    fx.restore()
end

do
    local fx = K.Build({ tsm = K.Tsm(Items()) })
    local D, A = fx.D, ns.Async
    local ms, deferred, combat = 0, {}, false
    local restore = K.Globals({ debugprofilestop = function() ms = ms + 1 return ms end, InCombatLockdown = function() return combat end })
    ns.UI.Defer = function(key, fn) deferred[#deferred + 1] = { key, fn } end
    fx.now = 777
    A.Spend(A.BUDGET - 1)
    local names, left, spend = {}, A.Left, A.Spend
    A.Left = function(me) names[#names + 1] = me return left(me) end
    A.Spend = function(spent, me) names[#names + 1] = me return spend(spent, me) end
    local info = D.Scan.Start("regular")
    eq(fx.Step(), 1); eq(info.done, 2, "a scan slice keeps its fair share of a frame another consumer spent most of")
    eq(names[1], "KLH_CraftDemandScan"); eq(names[2], "KLH_CraftDemandScan", "it asks and pays under its own name")
    A.Left, A.Spend = left, spend
    eq(A.Left(), 0, "and its time is charged to the frame")
    fx.Step(); eq(info.done, 3, "with its share spent a slice evaluates one recipe, like a job up to its first clock check")
    fx.now = 778
    fx.Step(); eq(info.done, 5, "a new frame gives the slice the whole budget"); eq(info.complete, true)

    combat = true
    info = D.Scan.Refresh("high")
    fx.Step()
    eq(info.done, 0, "in combat the next slice does not run"); eq(fx.Step(), 0, "nor is it queued for the next frame")
    eq(#deferred, 1); eq(deferred[1][1], "KLH_CraftDemandScan_high", "it waits for the end of combat")
    combat = false
    deferred[1][2]()
    fx.Run()
    eq(info.complete, true, "and the scan finishes after it")

    combat, deferred = true, {}
    eq(D.Scan.Relearn("high", function() return true end), true)
    fx.Step()
    eq(#deferred, 1); eq(deferred[1][1], "KLH_CraftDemandRelearn", "a relearn pass waits out combat too")
    combat = false
    deferred[1][2]()
    fx.Run()
    eq(D.Scan.Relearn("high", function() return true end), true, "and ends after it")
    fx.Run()
    eq(#(fx.errors or {}), 0)
    ns.UI.Defer = nil
    restore()
    fx.restore()
end
