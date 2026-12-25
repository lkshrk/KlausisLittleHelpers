local Build = setfenv(assert(loadfile(".tools/tests/route_page_fixture.lua")), getfenv(1))()
local K = assert(loadfile(".tools/tests/route_board_kit.lua"))()
local Kit, Calls, Diff = K.Kit, K.Calls, K.Diff

do
    local fx = Build({ state = "typical" })
    local k, page, section = Kit(fx), fx.page, ns.RoutePage.HubSection
    eq(section.id, "route"); eq(section.group, "quests"); eq(section.order, 10); eq(section.title, "Route"); eq(section.icon, "hubRoute")
    eq(page:GetWidth(), 800, "the page fills the host width"); eq(page:GetHeight(), 470, "and height")
    eq(section.count(), "7 stops", "the rail counts the open stops")

    local names = {}
    for i, p in ipairs(page.panels) do names[i] = p.gridName .. "@" .. table.concat(p.gridSlot, ",") end
    eq(table.concat(names, " "), "current@0,8,0,4 add@0,8,4,2 stops@8,4,0,6", "three panels in their Focus slots")
    ok(page.byName.stops.area ~= nil and page.byName.stops.footer ~= nil, "Stops scrolls and has a footer")
    ok(page.byName.current.area == nil and page.byName.add.area == nil, "Next stop and Add are plain")

    eq(page.band.title:GetText(), "Route", "the band title")
    eq(k.Summary(), "Stop 3 of 9" .. k.SEP .. "about 29 min left", "the band says the stop and the time left")
    ok(not page.band.plan:IsShown(), "no Plan route while a route runs")

    local cur, add, stops = page.byName.current, page.byName.add, page.byName.stops
    eq(cur.title:GetText(), "Next stop")
    eq(cur.head.name:GetText(), "Grazle", "the next stop is the arrowed one")
    eq(add.title:GetText(), "Add to route"); eq(add.count:GetText(), "+14 new", "the Add count sums the new stops per dedup group")
    eq(stops.title:GetText(), "Stops"); eq(stops.count:GetText(), "9", "the Stops count is the planned total")
    eq(stops.note:GetText(), "2 done", "and the note the done rows it lists")
    eq(stops.footerText:GetText(), "3 flights" .. k.SEP .. "1 boat", "the footer counts the travel left; the band owns the time")
    ok(k.Colour(stops.footerText, "grey"), "in grey")
    ok(stops.stopTool:IsShown() and stops.refreshTool:IsShown(), "Stop and Refresh are Stops tools")
    eq(stops.stopTool.iconName, "stopSquare", "the stop tool is a square, not a close cross")

    eq(#page.stopRows, 9, "every leg has a row, done ones included")
    local r3 = k.Row(3)
    eq(r3.number:GetText(), "3"); eq(r3.title:GetText(), "Grazle"); eq(r3.detail:GetText(), "Felwood" .. k.SEP .. "2 quests")
    eq(r3.value:GetText(), "4 min", "the leg's own minutes")
    ok(r3.arrowed and not k.Row(4).arrowed, "the arrowed stop is the selected row")
    ok(k.Row(1).done and k.Row(1).doneIcon:IsShown(), "a done leg draws the done check")
    eq(k.Row(1).content.alpha, k.UI.IDLE_ALPHA, "and is dimmed")
    eq(k.Row(1).value:GetText(), "2 min", "it keeps its minutes")
    eq(page.view.state, "active")
    eq(page.band.help, nil, "no line under the band title")
    ok(k.Colour(r3.value, "grey"), "a leg's minutes are grey"); eq(r3.hl:IsShown(), false, "the arrowed row has no fill")
    ok(r3.bar:IsShown() and k.Colour(r3.number, "white"), "its bar and white number mark it")
    eq(r3.icon:IsShown(), true, "a route of several sources shows each stop's source icon")

    local first = k.Row(1):GetWidth()
    eq(first, stops:BodyWidth(), "rows are as wide as the body on the first draw")
    ok(r3.title:GetWidth() > 100, "titles have their room on the first draw: " .. r3.title:GetWidth())
    for i, row in ipairs(add.rows) do eq(row:GetWidth(), math.floor((add:BodyWidth() - 8) / 2), "add row " .. i .. " width on the first draw") end

    fx.env.Fire(k.Row(4), "OnClick")
    eq(fx.calls.point[1], fx.legs[4], "a click points the arrow at that stop"); eq(#fx.calls.skip, 0)
    fx.env.Fire(k.Row(4), "OnClick", "RightButton")
    eq(fx.calls.skip[1], fx.legs[4], "a right-click skips it"); eq(#fx.calls.point, 1)
    fx.env.Fire(k.Row(1), "OnClick")
    eq(#fx.calls.point, 1, "a done row does nothing")

    k.Hover(k.Row(1))
    eq(k.TipTitle(), "Meilosh", "a done row names its stop"); eq(k.TipGrey(1), "Done.")
    k.Leave(k.Row(1))
    k.Hover(k.Row(3))
    eq(k.TipTitle(), "3. Grazle", "an open row shows the route tooltip")
    k.Leave(k.Row(3))

    local before = Calls(fx)
    ns.Hub.Refresh(); fx.Flush()
    local d = Diff(before, Calls(fx))
    local n = 0
    for key, c in pairs(d.count) do n = n + 1; eq(c, 1, key .. " count once per refresh") end
    eq(n, 6, "every source counted once")
    eq(next(d.preview), nil, "no preview while a route runs")

    k.Hover(stops.stopTool)
    eq(k.TipTitle(), "Stop the route"); eq(k.TipGrey(1), "Removes its 7 stops. Asks first.")
    k.Leave(stops.stopTool)
    fx.env.Fire(stops.stopTool, "OnClick")
    eq(fx.popups[#fx.popups].key, "KLH_STOP_ROUTE", "Stop asks first"); eq(fx.calls.stop, 0, "the tool only asks")
    fx.popups[#fx.popups].data.accept()
    eq(fx.calls.stop, 1, "accepting stops the route")
    k.Hover(stops.refreshTool)
    eq(k.TipTitle(), "Refresh"); eq(k.TipGrey(1), "Route your stops again.", "a mixed route names stops")
    k.Leave(stops.refreshTool)
    fx.env.Fire(stops.refreshTool, "OnClick"); eq(fx.calls.refresh, 1, "Refresh replans")

    local quests = add.rows[1]
    eq(quests.src.key, "quests")
    fx.env.Fire(quests.addTool, "OnClick")
    eq(table.concat(fx.calls.add[#fx.calls.add].keys, ","), "quests", "Add adds its source")
    fx.calls.add[#fx.calls.add].done("Added 5 stops.", true, false)
    eq(fx.hubFx.calls.printed[#fx.hubFx.calls.printed], "Added 5 stops.", "the plan message is printed")
    fx.env.Fire(quests.switchTool, "OnClick")
    eq(ns.RouteMix.Enabled("quests"), false, "the switch flips the source")
    eq(add.rows[1].note:GetText(), "off", "and the page redraws at once"); eq(add.rows[1].value:GetText(), "")
    fx.env.Fire(add.rows[1].switchTool, "OnClick")
    eq(ns.RouteMix.Enabled("quests"), true)

    for _ = 1, 3 do ns.RoutePage.Update() end
    local pool = page.stopPool
    eq(#pool, 9, "redraws reuse the rows")
    fx.SetState("one")
    eq(#pool, 9, "fewer legs keep the pool"); eq(#page.stopRows, 1)
    eq(k.Row(1).icon:IsShown(), false, "a route of one source shows no source icon"); eq(k.Row(1).title.points[1][4], 26, "the name takes its room")
    eq(stops.footerText:GetText(), "Right-click a stop to skip it.", "without flights or boats the footer says how to skip")
    local hidden = 0
    for _, row in ipairs(pool) do if not row:IsShown() then hidden = hidden + 1 end end
    eq(hidden, 8, "and hide the spare rows")
    eq(k.Summary(), "Stop 1 of 1" .. k.SEP .. "about 6 min left")
    eq(stops.note:GetText(), "", "no done rows, no note")

    fx.SetState("paused")
    eq(k.Summary(), "Stop 3 of 9" .. k.SEP .. "paused", "a paused route says so")
    local Src, planning = fx.ns.RouteSources, fx.ns.RouteSources.Planning
    Src.Planning = function() return true end
    fx.ns.RoutePage.Update()
    eq(k.Summary(), "Stop 3 of 9" .. k.SEP .. "planning", "an active route says when a plan runs")
    Src.Planning = planning
    fx.ns.RoutePage.Update()
    ok(not cur.tools[2].button:IsShown(), "the pin hides while paused")

    fx.SetState("off")
    local off
    for _, row in ipairs(add.rows) do if row.src.key == "repgivers" then off = row end end
    eq(off.note:GetText(), "off"); eq(off.value:GetText(), ""); eq(off.content.alpha, k.UI.IDLE_ALPHA, "an off source's row is dimmed")

    fx.SetState("finished")
    eq(page.band.title:GetText(), "Route")
    ok(k.Summary():find("Route complete", 1, true) == 1, "a finished route")
    ok(cur:IsShown(), "finished shows the Start card"); eq(cur.title:GetText(), "Start")
    ok(stops.empty:IsShown(), "nothing ready: the Stops panel is empty")
    eq(stops.empty.heading:GetText(), "Nothing to route yet.")

    fx.hubFx.Open(fx.hubFx.Other()); fx.Flush()
    fx.SetState("typical")
    ok(stops.empty:IsShown(), "a hidden page is not redrawn")
    fx.Open()
    eq(table.concat(add.gridSlot, ","), "0,8,4,2"); eq(cur.title:GetText(), "Next stop")
    eq(#page.stopRows, 9, "opening it again draws the route as it is")
    fx.Done()
end

do
    local fx = Build({ state = "full" })
    local k, page = Kit(fx), fx.page
    local stops, add = page.byName.stops, page.byName.add
    eq(k.Summary(), "Stop 1 of 25" .. k.SEP .. "about 2h 05m left")
    eq(stops.count:GetText(), "25"); eq(stops.note:GetText(), "", "no done stops")
    eq(stops.footerText:GetText(), "25-stop limit" .. k.SEP .. "6 stops left out", "the cap wins the footer")
    ok(k.Colour(stops.footerText, "warn"), "in the warn colour")
    eq(add.count:GetText(), "full", "the Add panel is full")
    eq(#page.stopRows, 25)
    ok(stops.area.contentHeight > stops:BodyHeight(), "the list scrolls")

    local area = stops.area
    area:SetScroll(200)
    ns.Hub.Open("route"); fx.Flush()
    eq(area:GetScroll(), 200, "show keeps the scroll")
    ns.Hub.Refresh(); fx.Flush()
    eq(area:GetScroll(), 200, "refresh keeps the scroll")

    k.Hover(k.Row(5))
    fx.SetLegsTime(5, 600)
    ns.Hub.Refresh(); fx.Flush()
    eq(k.TipTitle(), "5. " .. k.Row(5).leg.stop.name, "a hovered row keeps its tooltip across a redraw")
    eq(k.Row(5).value:GetText(), "10 min", "and shows the new time")
    k.Leave(k.Row(5))

    fx.env.Fire(stops.stopTool, "OnClick")
    eq(fx.popups[#fx.popups].key, "KLH_STOP_ROUTE"); eq(fx.rp.LegCount(), 25, "the tool only asks")
    fx.Done()
end

do
    local fx = Build({ state = "none" })
    local k, page = Kit(fx), fx.page
    local stops, cur = page.byName.stops, page.byName.current
    eq(page.band.title:GetText(), "Route")
    eq(k.Summary(), "No route yet" .. k.SEP .. "14 stops ready from 4 sources")
    ok(page.band.plan:IsShown() and page.band.plan:IsEnabled(), "Plan route is the band's action")
    local Src = fx.ns.RouteSources
    local planning = Src.Planning
    Src.Planning = function() return true end
    fx.ns.RoutePage.Update()
    eq(k.Summary(), "Planning route" .. k.SEP .. "ordering the stops", "while a plan runs the band says so")
    ok(not page.band.plan:IsEnabled(), "and Plan route waits for it")
    Src.Planning = planning
    fx.ns.RoutePage.Update()
    ok(page.band.plan:IsEnabled(), "Plan route is back once the plan is done")
    eq(page.band.plan.label and page.band.plan.label:GetText() or page.band.plan:GetText(), "Plan route")
    ok(cur:IsShown(), "without a route the card is the Start card"); eq(cur.title:GetText(), "Start")
    eq(table.concat(page.byName.add.gridSlot, ","), "0,8,4,2", "the panels keep their slots without a route")
    eq(table.concat(stops.gridSlot, ","), "8,4,0,6"); eq(page.byName.add.title:GetText(), "Add to route")
    eq(page.band.help, nil)
    eq(k.Row(1).icon:IsShown(), true, "previews of several sources show their source icon")
    eq(stops.title:GetText(), "Stops"); eq(stops.count:GetText(), "14 ready"); eq(stops.note:GetText(), "not planned yet")
    eq(stops.footerText:GetText(), "Plan route puts these in order.")
    ok(not stops.stopTool:IsShown() and not stops.refreshTool:IsShown(), "no Stop or Refresh without a route")
    eq(#page.stopRows, 14, "a preview row per stop Plan route would add")
    eq(k.Row(1).number:GetText(), "", "previews have no number"); eq(k.Row(1).title:GetText(), "Quest giver 1")
    ok(k.Row(1).preview, "and are preview rows")
    k.Hover(k.Row(1)); eq(k.TipTitle(), "Quest giver 1"); eq(k.TipLine(1), "Zone 1"); k.Leave(k.Row(1))
    eq(page.byName.add.count:GetText(), "6 of 6 on", "the Add panel without a route")

    k.Hover(page.band.plan)
    eq(k.TipTitle(), "Plan route"); eq(k.TipGrey(1), "Orders these stops from where you stand.")
    k.Leave(page.band.plan)

    local before = Calls(fx)
    ns.Hub.Refresh(); fx.Flush()
    local d = Diff(before, Calls(fx))
    local n = 0
    for key, c in pairs(d.preview) do n = n + 1; eq(c, 1, key .. " preview once") end
    eq(n, 4, "the sources Plan route would add are previewed")
    for key, c in pairs(d.count) do eq(c, 1, key .. " count once without a route") end

    fx.env.Fire(page.band.plan, "OnClick")
    eq(table.concat(fx.calls.add[#fx.calls.add].keys, ","), "quests,repgivers,repitems,books-here", "Plan route adds every ready source")

    fx.place.combat = true
    k.Hover(page.band.plan)
    eq(k.TipGrey(2), "Runs after combat.", "in combat the tooltip says when it runs")
    k.Leave(page.band.plan)
    fx.place.combat = false

    fx.SetState("notReady")
    eq(page.band.plan:IsEnabled(), false, "without the planner Plan route is inactive")
    k.Hover(page.band.plan); eq(k.TipGrey(1), "Needs Questie."); k.Leave(page.band.plan)
    fx.env.Fire(page.band.plan, "OnClick")
    eq(#fx.calls.add, 1, "an inactive Plan route plans nothing")
    ok(stops.empty:IsShown(), "nothing ready: the empty state"); eq(stops.empty.heading:GetText(), "Nothing to route yet.")
    eq(stops.footerText:GetText(), "Needs Questie.", "the footer gives the reason, not a promise")
    eq(k.Summary(), "No route yet" .. k.SEP .. "needs Questie")
    eq(cur.head.note:GetText(), "Planning a route needs Questie.", "the Start card says why")
    fx.Done()
end

do
    local fx = Build({ state = "typical", realWidths = true })
    local page = fx.page
    local stops = page.byName.stops
    eq(page.stopRows[1]:GetWidth(), stops:BodyWidth(), "real widths: rows at the body width on the first draw")
    for i, row in ipairs(page.stopRows) do
        ok(not ns.UI.IsCut(row.title), "real widths: row " .. i .. " title fits: " .. row.title:GetText())
    end
    ok(not ns.UI.IsCut(stops.footerText), "real widths: the footer fits")
    fx.Done()
end

do
    local fx = Build({ state = "mixed" })
    local k, page = Kit(fx), fx.page
    local stops, add = page.byName.stops, page.byName.add
    eq(k.Summary(), "Stop 3 of 25" .. k.SEP .. "about 1h 55m left", "a full route with done stops")
    eq(stops.count:GetText(), "25"); eq(stops.note:GetText(), "2 done")
    eq(add.count:GetText(), "+14 new", "two free slots: the Add panel is not full")
    eq(#page.stopRows, 25)
    ok(page.stopRows[1].done and page.stopRows[2].done and not page.stopRows[3].done, "the done rows lead")

    fx.SetState("untimed")
    eq(k.Summary(), "Stop 3 of 9" .. k.SEP .. "7 stops left", "without times the band counts the stops")
    eq(stops.footerText:GetText(), "3 flights" .. k.SEP .. "1 boat", "and the footer leaves the time out")
    fx.Done()
end

for _, case in ipairs({
    { "long", "24 flights" .. "%s" .. "10 boats", "grey" },
    { "capOne", "25-stop limit" .. "%s" .. "1 stop left out", "warn" },
}) do
    local fx = Build({ state = case[1], realWidths = true })
    local k, stops = Kit(fx), fx.page.byName.stops
    eq(stops.footerText:GetText(), case[2]:format(k.SEP, k.SEP), case[1] .. ": the longest footer")
    ok(k.Colour(stops.footerText, case[3]), case[1] .. ": in " .. case[3])
    ok(not ns.UI.IsCut(stops.footerText), case[1] .. ": real widths: the footer fits " .. stops.footerText:GetWidth() .. " px")
    fx.Done()
end
