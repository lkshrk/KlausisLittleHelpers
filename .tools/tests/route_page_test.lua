local Build = setfenv(assert(loadfile(".tools/tests/route_page_fixture.lua")), getfenv(1))()

local function Texts(page)
    local out = {}
    for i, line in ipairs(page.lines) do
        if line:IsShown() then out[#out + 1] = line.title:GetText() end
        out.n = i
    end
    return out
end

do
    local fx = Build({ legs = 3 })
    local section = ns.RoutePage.HubSection
    local page = fx.page
    eq(section.id, "route"); eq(section.group, "go"); eq(section.order, 20); eq(section.title, "Route")
    eq(page:GetWidth(), 800, "the page fills the host width"); eq(page:GetHeight(), 470, "and height")
    eq(section.count(), "3 stops", "count with 3 legs")
    fx.SetLegs(1)
    eq(section.count(), "1 stop", "singular")
    fx.SetLegs(0)
    eq(section.count(), nil, "no route, no count")
    fx.SetLegs(3)
    ns.RoutePage.Update()
    eq(#page.view.rows, 3, "one row per stop")

    local keys = {}
    for _, line in ipairs(ns.RoutePage.Lines()) do keys[#keys + 1] = line.key end
    eq(table.concat(keys, ","), "quests,writs,repgivers,repitems,books-here,books-all", "source lines in list order, the books lines last")
    local titles = Texts(page)
    eq(titles[1], "Quests"); eq(titles[5], "Books on this continent"); eq(titles[6], "Books on all continents", "the book lines carry their sources' titles")

    eq(page.lines[1].countText:GetText(), "3", "a loaded count shows")
    eq(page.lines[3].countText:GetText(), "-", "an unloaded count shows a dash")
    fx.counts.writs = 0
    ns.RoutePage.Update()
    eq(page.lines[2].add:IsEnabled(), false, "a source with nothing to add is inactive")
    eq(page.lines[3].add:IsEnabled(), false, "a source not loaded is inactive")
    fx.env.Fire(page.lines[2].add, "OnClick"); fx.env.Fire(page.lines[3].add, "OnClick")
    eq(#fx.calls.add, 0, "a click on an inactive Add plans nothing")
    eq(page.lines[1].add:IsEnabled(), true, "a source with stops can be added")

    fx.env.Fire(page.lines[1].add, "OnClick")
    eq(#fx.calls.add, 1, "Add plans the source"); eq(table.concat(fx.calls.add[1].keys, ","), "quests")
    fx.calls.add[1].done("Added 3 stops.", true, false)
    eq(fx.hubFx.calls.printed[#fx.hubFx.calls.printed], "Added 3 stops.", "the plan message is printed")
    fx.calls.add[1].done("Quiet.", false, true)
    eq(fx.hubFx.calls.printed[#fx.hubFx.calls.printed], "Added 3 stops.", "a quiet plan prints nothing")

    local UI = fx.ns.UI
    local check = page.lines[1].check
    fx.env.Fire(check, "OnClick")
    eq(ns.RouteMix.Enabled("quests"), false, "the check switches the source off")
    eq(page.lines[1].add:IsEnabled(), false, "an off source's Add is inactive")
    eq(page.lines[1].countText:GetText(), "off", "an off source says off, not the dash of an unloaded one")
    eq(page.lines[3].countText:GetText(), "-")
    ok(math.abs(check.icon.alpha - UI.IDLE_ALPHA) < 1e-6, "its check idles at IDLE_ALPHA: " .. tostring(check.icon.alpha))
    fx.env.Fire(check, "OnClick")
    eq(ns.RouteMix.Enabled("quests"), true, "the check switches it back on")
    eq(page.lines[1].add:IsEnabled(), true)
    ok(math.abs(check.icon.alpha - 1) < 1e-6, "an included source's check is at full alpha")

    ns.CharData("turnInRoute").leftOut = 2
    ns.RoutePage.Update()
    ok(page.leftOut:GetText():find("2 left out", 1, true), "left out 2 shows: " .. tostring(page.leftOut:GetText()))
    ns.CharData("turnInRoute").leftOut = 0
    ns.RoutePage.Update()
    eq(page.leftOut:GetText(), "", "nothing left out, nothing said")
    ok(page.summary:GetText():find("3 stops left", 1, true), "the summary counts the stops: " .. tostring(page.summary:GetText()))

    fx.env.Fire(page.view.rows[2], "OnClick")
    eq(fx.calls.point[1], fx.legs[2], "a click points the arrow at that stop"); eq(#fx.calls.skip, 0)
    fx.Ctrl(true)
    fx.env.Fire(page.view.rows[2], "OnClick")
    eq(fx.calls.skip[1], fx.legs[2], "Ctrl+click skips leg 2"); eq(#fx.calls.point, 1)
    fx.Ctrl(false)

    fx.env.Fire(page.stop, "OnClick"); eq(fx.calls.stop, 1, "Stop ends the route")
    fx.env.Fire(page.refresh, "OnClick"); eq(fx.calls.refresh, 1, "Refresh replans")

    fx.counts["books-here"], fx.counts["books-all"] = 2, 5
    ns.RoutePage.Update()
    eq(page.lines[5].countText:GetText(), "2"); eq(page.lines[6].add:IsEnabled(), true, "a books line with a count can be added")

    fx.Arrow(2)
    ns.RoutePage.Update()
    local UI2 = fx.ns.UI
    ok(page.view.rows[2].selected and not page.view.rows[1].selected and not page.view.rows[3].selected, "the arrowed stop's row is the selected one")
    ok(math.abs(page.view.rows[2].hl.colorTexture[4] - UI2.SELECTED_ALPHA) < 1e-6, "its wash is at SELECTED_ALPHA")
    eq(page.view.rows[1].hl.shown, false, "the others have no wash")
    fx.Arrow(1)
    ns.RoutePage.Update()
    ok(page.view.rows[1].selected and not page.view.rows[2].selected, "the highlight follows the arrow leg")

    local function Shown() local n = 0; for _, r in ipairs(page.list.pools.row.all) do if r.shown ~= false then n = n + 1 end end; return n end
    for _ = 1, 3 do ns.RoutePage.Update() end
    eq(#page.list.pools.row.all, 3, "repeated renders reuse the rows"); eq(Shown(), 3)
    fx.SetLegs(2); ns.RoutePage.Update()
    eq(#page.list.pools.row.all, 3, "fewer legs keep the pool"); eq(Shown(), 2, "and hide the spare row")
    fx.SetLegs(5); ns.RoutePage.Update(); ns.RoutePage.Update()
    eq(#page.list.pools.row.all, 5, "more legs grow it once"); eq(Shown(), 5)
    fx.SetLegs(3); ns.RoutePage.Update()

    fx.counts.quests = 0
    ns.Hub.Refresh(); fx.env.RunTimers()
    eq(page.lines[1].countText:GetText(), "0", "a count changing behind the open page follows the hub refresh")
    eq(page.lines[1].add:IsEnabled(), false); fx.counts.quests = 3; ns.RoutePage.Update()

    eq(page.refreshTip, "Route your turn-ins again.", "a one-source route reads its source's Refresh text")
    fx.Keys({ "quests", "writs" }); ns.RoutePage.Update()
    eq(page.refreshTip, "Route your stops again.", "a mixed route names stops, not one source")
    local function Tip(button)
        fx.env.Fire(button, "OnEnter")
        local lines = {}
        for i, l in ipairs(fx.env.tooltip.lines) do lines[i] = { l.left, l.grey, l.gold } end
        fx.env.Fire(button, "OnLeave")
        return lines
    end
    local refreshLines = Tip(page.refresh)
    eq(refreshLines[1][1], "Refresh"); eq(refreshLines[2][1], "Route your stops again.", "Refresh says what the strip's Refresh says")
    eq(Tip(page.stop)[2][1], ns.RouteRows.STOP_TIP, "Stop says what the strip's Stop says")
    fx.Keys({ "quests" })
    fx.counts.repgivers, fx.counts.repgiversHint = 0, "Choose a faction on its Reputation page."
    ns.RoutePage.Update()
    eq(page.lines[3].add:IsEnabled(), false, "a count of 0 leaves Add inactive")
    eq(Tip(page.lines[3].add)[2][1], "Choose a faction on its Reputation page.", "and says how to choose a faction")
    fx.counts.repgivers, fx.counts.repgiversHint = 0, nil
    ns.RoutePage.Update()
    eq(Tip(page.lines[3].add)[2][1], "Nothing to add.", "a source with no hint says nothing to add")
    local spec = ns.RouteSources.Get("repgivers")
    local realHint = spec.hint
    spec.hint = function() error("hint broke") end
    ok(pcall(ns.RoutePage.Update), "a throwing hint does not abort the page")
    ok(page.lines[1].title:GetText() ~= nil and page.lines[3].title:GetText() ~= nil, "the other lines are still drawn")
    eq(#fx.errors, 1, "and the throw reaches the error handler"); fx.errors[1] = nil
    spec.hint = realHint
    fx.counts.repgivers, fx.counts.repgiversHint = nil, nil
    local tip = page.lines[1].check.scripts.OnEnter and true
    fx.legs[1].stop.sourceKeys = { "quests", "quests" }
    ns.RoutePage.Update()
    local shownTip
    local realTip = UI2.ShowLinesTooltip
    UI2.ShowLinesTooltip = function(_, lines) shownTip = lines end
    fx.env.Fire(page.lines[1].check, "OnEnter")
    UI2.ShowLinesTooltip = realTip
    ok(tip and shownTip and shownTip[3] and shownTip[3].left == "Its stops stay until you refresh.", "leaving out a source with stops in the route says they stay")
    eq(shownTip[1].left, "Switch off Quests", "the check names the switch, not 'leave out'")
    shownTip = nil
    UI2.ShowLinesTooltip = function(_, lines) shownTip = lines end
    fx.env.Fire(page.lines[2].check, "OnEnter")
    UI2.ShowLinesTooltip = realTip
    eq(#shownTip, 2, "a source with no stops in the route adds no such line")

    section.show(page, nil); section.show(page, nil)
    eq(#page.view.rows, 3, "showing again keeps the view")
    fx.Done()
end

do
    local fx = Build({})
    local page = fx.page
    ok(page.empty:IsShown(), "no route: the empty state shows")
    eq(page.empty.heading:GetText(), "No route yet.")
    ok(not page.list:IsShown(), "and the stop list hides")
    eq(page.stop:IsEnabled(), false, "Stop is inactive without a route")
    ok(page.lines[1]:IsShown(), "the source lines still show")
    ns.RouteMix.SetMessage("Nothing to route.")
    ns.RoutePage.Update()
    eq(page.note:GetText(), "Nothing to route.", "the planner's last plan message shows under the heading")
    ns.RouteMix.SetMessage(nil)
    ns.RoutePage.Update()
    ok(not page.note:IsShown(), "no message, no note")
    fx.SetLegs(2)
    ns.RoutePage.Update()
    ok(not page.empty:IsShown() and page.list:IsShown(), "a route replaces the empty state")
    eq(#page.view.rows, 2)

    fx.hubFx.Open(fx.hubFx.Other())
    fx.env.RunTimers()
    fx.SetLegs(4)
    ns.RoutePage.Update()
    eq(#page.view.rows, 2, "a hidden page is not redrawn")
    fx.hubFx.Open("route")
    fx.env.RunTimers()
    eq(#page.view.rows, 4, "opening it again draws the route as it is")
    fx.Done()
end

do
    local fx = Build({ legs = 2 })
    local page = fx.page
    for i = 7, 10 do
        ns.RouteSources.Register("extra" .. i, { title = "Extra " .. i, order = i, count = function() return 1 end, collect = function() return {} end })
    end
    ns.RoutePage.Update()
    eq(#page.lines, 10, "more sources get lines")
    eq(page.sideList.contentHeight, 10 * (ns.UI.Layout.HEADER_H + ns.UI.Layout.ROW_GAP), "the pane scrolls instead of overflowing")
    fx.env.Fire(page.lines[1].titleHit, "OnEnter")
    ok(page.lines[1].titleHit.scripts.OnEnter, "source titles have a cut-text tooltip")
    fx.Done()
end
