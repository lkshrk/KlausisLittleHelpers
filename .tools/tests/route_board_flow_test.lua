local Build = setfenv(assert(loadfile(".tools/tests/route_page_fixture.lua")), getfenv(1))()
local K = assert(loadfile(".tools/tests/route_board_kit.lua"))()
local Kit, Calls, Diff = K.Kit, K.Calls, K.Diff

do
    local fx = Build({ state = "typical" })
    local k, page = Kit(fx), fx.page
    local stops, add = page.byName.stops, page.byName.add
    ok(k.Row(3).arrowed and Kit(fx).Colour(k.Row(3).number, "white"), "the arrowed stop is selected, its number white")
    ok(k.Colour(k.Row(4).number, "grey"), "the others grey")
    fx.Arrow(5); ns.RoutePage.Update()
    ok(k.Row(5).arrowed and not k.Row(3).arrowed, "the selection follows the arrow")
    ok(k.Colour(k.Row(5).number, "white") and k.Colour(k.Row(3).number, "grey"))

    fx.SetState("one")
    local pool = page.stopPool
    eq(#pool, 9)
    fx.SetState("full"); ns.RoutePage.Update()
    eq(#pool, 25, "more legs grow the pool once"); eq(#page.stopRows, 25)
    fx.SetState("typical")

    fx.counts.quests = 2
    ns.Hub.Refresh(); fx.Flush()
    eq(add.rows[1].value:GetText(), "+2", "a count changing behind the open page follows the hub refresh")

    fx.Keys({ "quests" }); ns.RoutePage.Update()
    k.Hover(stops.refreshTool); eq(k.TipGrey(1), "Route your turn-ins again.", "a one-source route reads its source's Refresh text")
    k.Leave(stops.refreshTool)

    local spec = ns.RouteSources.Get("repgivers")
    local hint = spec.hint
    fx.counts.repgivers = 0
    spec.hint = function() error("hint broke") end
    local errs = #fx.errors
    ok(pcall(ns.RoutePage.Update), "a throwing hint does not abort the page")
    eq(add.rows[3].src.key, "repgivers")
    k.Hover(add.rows[3].addTool); eq(k.TipGrey(1), "Nothing new to add.", "a throwing hint falls back"); k.Leave(add.rows[3].addTool)
    eq(#fx.errors, errs + 1, "the throw reaches the error handler once")
    for i = #fx.errors, errs + 1, -1 do fx.errors[i] = nil end
    eq(#page.stopRows, 9, "the stops are still drawn"); eq(add.rows[1].title:GetText(), "Quests", "and the other source rows")
    spec.hint, fx.counts.repgivers = hint, 4

    local fill = ns.RouteSourcesPanel.Fill
    ns.RouteSourcesPanel.Fill = function() error("add broke") end
    fx.Arrow(4); ns.Hub.Refresh(); fx.Flush()
    eq(#fx.errors, 1, "a throwing panel is reported once"); fx.errors[1] = nil
    ok(k.Row(4).arrowed, "the Stops panel is still drawn")
    eq(page.byName.current.head.name:GetText(), "Salfa", "and so is Next stop")
    ns.RouteSourcesPanel.Fill = fill

    local before = Calls(fx)
    ns.Hub.Refresh()
    fx.env.Fire(add.rows[1].switchTool, "OnClick")
    fx.Flush()
    local d = Diff(before, Calls(fx))
    for key, c in pairs(d.count) do eq(c, 1, key .. ": a route event and a click in one frame count once") end
    eq(add.rows[1].note:GetText(), "off", "the click shows at once")
    fx.calls.add = {}
    fx.env.Fire(add.rows[1].switchTool, "OnClick")
    fx.env.Fire(add.rows[1].addTool, "OnClick")
    before = Calls(fx)
    ns.Hub.Refresh(); fx.calls.add[1].done("Added.", true, true); fx.Flush()
    d = Diff(before, Calls(fx))
    local n = 0
    for key, c in pairs(d.count) do n = n + 1; eq(c, 1, key .. ": a plan and its render draw once") end
    eq(n, 6)
    fx.Done()
end

do
    local fx = Build({ state = "reloaded" })
    local k, page = Kit(fx), fx.page
    local stops, cur = page.byName.stops, page.byName.current
    eq(k.Summary(), "Stop 3 of 9" .. k.SEP .. "about 29 min left")
    eq(stops.count:GetText(), "9", "the count stays the total")
    eq(stops.note:GetText(), "2 done", "the note counts the done stops even when their rows are gone")
    eq(#page.stopRows, 7); eq(k.Row(1).number:GetText(), "3")
    eq(cur.head.name:GetText(), "Grazle"); eq(cur.head.note:IsShown(), false, "the card repeats no progress")
    fx.Done()
end

do
    local fx = Build({ state = "none" })
    local k, page = Kit(fx), fx.page
    local stops = page.byName.stops
    fx.counts.quests = 30; ns.RoutePage.Update()
    eq(stops.count:GetText(), "39 ready", "the header keeps the real number")
    eq(stops.footerText:GetText(), "25-stop limit" .. k.SEP .. "14 will be left out", "more than 25 ready: the footer says so")
    ok(k.Colour(stops.footerText, "warn"), "in warn")
    eq(#page.stopRows, 25)

    fx.counts.quests = 5
    fx.counts["books-here"], fx.counts["books-all"] = 0, 12
    ns.RoutePage.Update()
    eq(k.Summary(), "No route yet" .. k.SEP .. "23 stops ready from 4 sources", "no books here: all books count")
    fx.env.Fire(page.band.plan, "OnClick")
    eq(table.concat(fx.calls.add[#fx.calls.add].keys, ","), "quests,repgivers,repitems,books-all", "and Plan route takes them")
    local failure = "Couldn't start the route."
    ns.RouteMix.SetMessage(failure)
    fx.calls.add[#fx.calls.add].done(failure, false)
    eq(page.byName.current.head.note:GetText(), failure, "the Start card shows the last plan")
    fx.hubFx.Open("other"); fx.Open()
    eq(page.byName.current.head.note:GetText(), failure, "a failed plan remains visible when reopening Route")
    k.Hover(page.band.summaryHit); eq(k.TipTitle(), "Last plan"); eq(k.TipLine(1), failure); k.Leave(page.band.summaryHit)
    ns.RouteMix.SetMessage(nil)
    fx.counts["books-here"] = 3
    ns.RoutePage.Update()
    eq(k.Summary(), "No route yet" .. k.SEP .. "14 stops ready from 4 sources", "books here wins, no double count")
    fx.Done()
end

do
    for _, state in ipairs({ "typical", "full", "long" }) do
        local fx = Build({ state = state, realWidths = true })
        for i, row in ipairs(fx.page.stopRows) do
            ok(not fx.ns.UI.IsCut(row.detail), state .. ": row " .. i .. " line 2 fits: " .. row.detail:GetText())
        end
        fx.Done()
    end
    local fx = Build({ state = "long", realWidths = true })
    eq(fx.page.stopRows[2].detail:GetText(), "Stonetalon Mountains" .. fx.ns.UI.Style.SEP .. "12 quests", "the long zone case")
    fx.Done()
end

do
    local fx = Build({ state = "typical" })
    local k, page, section = Kit(fx), fx.page, ns.RoutePage.HubSection
    local add = page.byName.add
    fx.SetState("one"); eq(section.count(), "1 stop", "the rail count is singular for one stop")
    fx.SetState("none"); eq(section.count(), nil, "no route, no rail count")
    fx.SetState("typical")
    local keys = {}
    for _, line in ipairs(ns.RoutePage.Lines()) do keys[#keys + 1] = line.key end
    eq(table.concat(keys, ","), "quests,writs,repgivers,repitems,books-here,books-all", "source lines in list order, the books last")

    fx.env.Fire(add.rows[1].addTool, "OnClick")
    local printed = #fx.hubFx.calls.printed
    fx.calls.add[#fx.calls.add].done("Quiet.", false, true)
    eq(#fx.hubFx.calls.printed, printed, "a quiet plan prints nothing")

    fx.counts.repgivers, fx.counts.repgiversHint = 0, "Choose a faction with the Rep givers add button."
    ns.RoutePage.Update()
    k.Hover(add.rows[3].addTool); eq(k.TipGrey(1), "Choose a faction with the Rep givers add button.", "a source's hint says how to get stops")
    k.Leave(add.rows[3].addTool)
    fx.counts.repgivers, fx.counts.repgiversHint = 4, nil
    ns.RoutePage.Update()
    k.Hover(add.rows[1].switchTool); eq(k.TipTitle(), "Switch off Quests", "the switch names the source"); k.Leave(add.rows[1].switchTool)
    k.Hover(page.byName.stops.stopTool); ok(k.TipGrey(1):find("^Removes its %d+ stops%. Asks first%.$"), "Stop says what it removes and that it asks: " .. tostring(k.TipGrey(1)))
    k.Leave(page.byName.stops.stopTool)

    section.show(page, nil); section.show(page, nil)
    eq(#page.stopRows, 9, "showing again keeps the view"); ok(k.Row(3).arrowed)
    fx.Done()
end
