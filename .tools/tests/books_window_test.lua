local Build = setfenv(assert(loadfile(".tools/tests/books_window_fixture.lua")), getfenv(1))()

local function Lines(frame, env)
    env.Fire(frame, "OnEnter")
    local out = {}
    for _, l in ipairs(env.tooltip.lines) do out[#out + 1] = l.left end
    env.Fire(frame, "OnLeave")
    return out
end

local function Has(lines, text)
    for _, l in ipairs(lines) do if l == text then return true end end
    return false
end

local function Each(atlases, skinned)
    local fx = Build({ atlases = atlases, skinned = skinned })
    local win, env, UI = fx.win, fx.env, fx.ns.UI
    local tag = " (" .. atlases .. (skinned and ", skinned" or "") .. ")"
    eq(win:GetName(), "KLHBookWindow"); eq(win.width, 420); eq(win.height, 496); eq(win.titleBar.height, 26)
    eq(win.title.text, "Library Books"); eq(win.settings, nil, "no settings gear")
    eq(win.shown, true, "Toggle opens the window" .. tag)

    eq(win.headers[1].label.text, "Kalimdor", "the player's continent first" .. tag)
    eq(win.headers[2].label.text, "Eastern Kingdoms")
    eq(win.header.count.text, "0/" .. fx.B.model.progress.total)

    local rumi = fx.Row("Rumi of Gnomeregan: The Collected Works")
    eq(rumi.icon.iconName, "loreBook", "a missing book shows the lore book")
    eq(rumi.height, 36); eq(rumi.title.text, "Rumi of Gnomeregan: The Collected Works")
    ok(rumi.sub.text:find("^Loch Modan"), "line 2 starts with the zone")

    env.Fire(rumi, "OnClick")
    ok(win.hint and win.hint.shown, "a row click opens its hint block" .. tag)
    eq(fx.Row("Rumi of Gnomeregan: The Collected Works").selected, true)
    local also
    for _, line in ipairs(win.hint.lines) do if line.shown and line.text.text == "Also reported at Westfall." then also = line end end
    ok(also, "Rumi's hint names the reported Westfall copy")
    eq(also.mouse, true, "the reported spot line is routable")

    env.Fire(fx.Row("Secrets of the Dreamers"), "OnClick")
    local open = 0
    for _, row in ipairs(win.rows) do if row.selected then open = open + 1 end end
    eq(open, 1, "opening another row closes the first")
    local path = win.hint.lines[1]
    eq(path.text.text, "Cave mouth: Cavern of Mists"); eq(path.status.atlas ~= nil or path.status.file ~= nil or path.status.colorTexture ~= nil, true)
    local tip = Lines(path, env)
    eq(tip[1], "Mark on the map"); eq(tip[2], "Cave mouth: Cavern of Mists (The Barrens)")
    env.Fire(path, "OnMouseUp", "LeftButton")
    local shown = fx.shows[#fx.shows]
    eq(shown.point.x, 0.460); eq(shown.point.y, 0.365); eq(shown.opts.deferKey, "KLH_BooksMap")
    env.Fire(fx.Row("Secrets of the Dreamers"), "OnClick")
    eq(win.hint, nil, "a click on the open row closes it")

    local codex = fx.Row("Conjurer's Codex")
    eq(codex.openable, false, "no hint text: nothing to open")
    eq(codex.pin.shown, true); eq(codex.pin:IsEnabled(), true, "but the pin still marks it")
    env.Fire(codex, "OnClick")
    eq(win.hint, nil)

    for _, g in ipairs(win.headers) do ok(g.height == 26, "headers are 26 px") end
    local lastLive, firstDead = 0, nil
    for i, row in ipairs(win.rows) do
        if row.book.notLive then
            firstDead = firstDead or i
            eq(row.content.alpha, UI.IDLE_ALPHA, row.book.name .. " is dimmed")
            eq(row.pin.shown, false, "no pin for a book not in Forever")
            eq(row.icon.shown, false, "no state icon for a book not in Forever")
            eq(row.sub.text, "Not in WoW Forever yet.")
            local nextRow = win.rows[i + 1]
            ok(not nextRow or nextRow.book.notLive or nextRow.book.spots[1] and fx.ns.Data.Books.zones[nextRow.book.spots[1].mapID].continent
                ~= fx.ns.Data.Books.zones[row.book.spots[1].mapID].continent, "not-live rows sit last in their group")
        else
            lastLive = i
        end
    end
    ok(firstDead, "some books are not in Forever")
    ok(lastLive > 0)

    rumi = fx.Row("Rumi of Gnomeregan: The Collected Works")
    tip = Lines(rumi.pin, env)
    eq(tip[1], "Mark on the map"); eq(tip[2], "Rumi of Gnomeregan: The Collected Works (Loch Modan)")
    env.Fire(rumi.pin, "OnClick")
    shown = fx.shows[#fx.shows]
    eq(shown.point.mapID, 1432); eq(shown.opts.deferKey, "KLH_BooksMap")
    local westfall = fx.tomtom.added[#fx.tomtom.added]
    eq(westfall.mapID, 1436, "with TomTom the pin also marks the reported spot")
    eq(westfall.opts.from, "KlausisLittleHelpers"); eq(westfall.opts.crazy, false)

    fx.Done()
end

for _, atlases in ipairs({ "all", "none" }) do
    Each(atlases, false)
    Each(atlases, true)
end

do
    local fx = Build({ atlases = "all" })
    local win, env, UI = fx.win, fx.env, fx.ns.UI
    local book = fx.Book("Bewitchments and Glamours")
    fx.game.names[book.item] = "Bewitchments (client)"
    env.FireEvent("GET_ITEM_INFO_RECEIVED", book.item)
    env.RunTimers(0)
    ok(fx.Row("Bewitchments (client)"), "the client's item name once it arrives")
    ok(fx.Row("Archmage Theocritus' Research Journal"), "else the data name")

    local mark = win.header.markAll
    local tip = Lines(mark, env)
    eq(tip[1], "Mark all on the map"); ok(tip[2]:find("^%d+ books to mark$"), "active: the count to mark")
    eq(mark:IsEnabled(), true)
    env.Fire(mark, "OnClick")
    ok(#fx.tomtom.added > 10, "Mark all adds a waypoint per located book")
    for _, w in ipairs(fx.tomtom.added) do fx.tomtom.marked[w.mapID .. ":" .. w.x .. ":" .. w.y] = true end
    fx.Refresh()
    eq(mark:IsEnabled(), false); eq(Lines(mark, env)[2], "Every book is already marked.")

    local route = win.header.route
    eq(route.width, 88); eq(route:GetText(), "Route"); eq(route.height, 22)
    tip = Lines(route, env)
    eq(tip[1], "Plan a route"); eq(tip[2], "To every book left on this continent or on all.")
    ok(not Has(tip, "Replaces the current route."))
    fx.route.active = true
    ok(Has(Lines(route, env), "Replaces the current route."), "a running route is replaced")
    env.combat = true
    ok(Has(Lines(route, env), "Runs after combat."))
    env.combat = false
    local menus = {}
    local realDropdown = UI.DropdownMenu
    UI.DropdownMenu = function(_, items) menus[#menus + 1] = items end
    env.Fire(route, "OnClick")
    UI.DropdownMenu = realDropdown
    local items = menus[1]
    eq(items[1].text, "This continent"); eq(items[2].text, "All continents")
    eq(items[1].disabled, false); eq(items[2].disabled, false)
    ok(tonumber(items[1].right) > 0 and tonumber(items[2].right) > tonumber(items[1].right), "counts as right text")
    items[2].onClick()
    eq(fx.route.planned[1], "all")

    local p = fx.B.model.progress
    tip = Lines(win.header.countHit, env)
    eq(tip[1], "Library Books"); eq(tip[2], "0 handed in"); eq(tip[3], "0 found, not handed in")
    eq(tip[4], p.next.need .. " more for Friend of the Library")
    ok(not Has(tip, "Route turn-ins hands them in."))

    local zones = fx.ns.Data.Books.zones
    local function ContinentOf(b) return zones[b.spots[1].mapID].continent end
    local quests, live, nK = {}, {}, 0
    for _, b in ipairs(fx.ns.Data.Books.list) do
        if not b.notLive then
            live[#live + 1] = b
            if ContinentOf(b) == 1415 then quests[#quests + 1] = b else nK = nK + 1 end
        end
    end
    local nEK = #quests
    for i = 1, 10 do fx.game.completed[quests[i].quest] = true end
    fx.game.inLog[quests[11].quest] = true; fx.game.complete[quests[11].quest] = true
    fx.game.counts[quests[12].item] = 1
    fx.Refresh()
    tip = Lines(win.header.countHit, env)
    eq(tip[2], "10 handed in"); eq(tip[3], "2 found, not handed in")
    eq(tip[4], "Reward ready: Friend of the Library")
    ok(Has(tip, "1 ready to hand in")); ok(Has(tip, "Route turn-ins hands them in."))
    for _, l in ipairs(fx.B.UI.CountLines(fx.B.model.progress)) do
        if l.left == "Route turn-ins hands them in." then eq(l.grey, true, "the turn-in hint is a grey secondary line") end
        if l.left == "1 ready to hand in" then ok(not l.grey, "the ready count is a white data line") end
    end
    eq(win.header.count.text, "10/" .. p.total)
    local inBags = fx.Row(quests[12].name)
    eq(inBags.icon.iconName, "questActive", "found books show the gold ?")
    env.Fire(inBags, "OnClick")
    local found = false
    for _, fs in ipairs(win.hint.texts) do if fs.shown and fs.text == "Use it from your bags." then found = true end end
    ok(found, "a book in the bags says to use it")
    env.Fire(fx.Row(quests[11].name), "OnClick")
    found = false
    for _, fs in ipairs(win.hint.texts) do if fs.shown and fs.text == "Hand in at the librarian in your capital." then found = true end end
    ok(found, "a book in the log says where to hand it in")
    local done = fx.Row(quests[1].name)
    eq(done.content.alpha, UI.IDLE_ALPHA, "handed-in rows are dimmed"); eq(done.icon.iconName, "done")
    eq(done.pin:GetParent(), done, "the pin is outside the dimmed content")

    local function Header(name)
        for _, h in ipairs(win.headers) do if h.label.text == name then return h end end
    end
    eq(Header("Eastern Kingdoms").count.text, "10/" .. nEK, "done/total while handed-in books show")
    eq(Header("Kalimdor").count.text, "0/" .. nK)
    local rowsBefore = #win.rows
    env.Fire(win.header.hide, "OnClick")
    eq(fx.charData.books.hideDone, true, "the toggle is kept per character")
    eq(win.header.hide.on, true)
    eq(#win.rows, rowsBefore - 10, "hiding drops the handed-in rows")
    eq(Header("Eastern Kingdoms").count.text, (nEK - 10) .. "/" .. nEK, "shown/total while hiding")
    eq(Header("Kalimdor").count.text, "0/" .. nK, "nothing handed in, nothing hidden: done/total")
    tip = Lines(win.header.hide, env)
    eq(tip[1], "Hide handed in"); eq(tip[2], "Handed-in books are hidden.")

    env.Fire(Header("Kalimdor"), "OnClick")
    eq(fx.charData.books.collapsed[1414], true, "collapsed by continent id")
    for _, row in ipairs(win.rows) do
        local z = fx.ns.Data.Books.zones[row.book.spots[1].mapID]
        ok(not (z and z.continent == 1414), "a collapsed continent shows no rows")
    end

    for _, b in ipairs(quests) do fx.game.completed[b.quest] = true end
    fx.game.inLog, fx.game.counts = {}, {}
    fx.Refresh()
    eq(Header("Eastern Kingdoms").count.text, "0/" .. nEK, "a fully handed-in group shows 0/n while hidden")
    eq(Header("Eastern Kingdoms").status.iconName, "done")
    for _, b in ipairs(live) do fx.game.completed[b.quest] = true end
    fx.Refresh()
    eq(win.empty.shown, true, "everything handed in and hidden: the empty state")
    eq(win.empty.heading.text, "Every book is handed in.")
    eq(win.empty.icon.file, fx.ns.UI.Textures.NAMES.loreBook.file, "the empty state shows the lore book file")
    eq(win.empty.icon.shown, true); eq(win.empty.icon.desaturated, true); eq(win.empty.icon.alpha, UI.DISABLED_ALPHA)
    eq(win.list.shown, false)
    eq(win.header.markAll:IsEnabled(), false); eq(Lines(win.header.markAll, env)[2], "Every book is found.")
    eq(route:IsEnabled(), false); eq(Lines(route, env)[2], "Every book is found.")
    env.Fire(win.header.hide, "OnClick")
    eq(win.empty.shown, false); eq(win.list.shown, true)
    for _, h in ipairs(win.headers) do
        if h.label.text == "Eastern Kingdoms" then eq(h.status.iconName, "done", "an all handed-in group shows the done status") end
    end
    fx.Done()
end

do
    local GAME_ROUTE = "Game waypoint shows one stop at a time."
    local fx = Build({ atlases = "none", tomtom = false })
    local win, env = fx.win, fx.env
    eq(fx.ns.Waypoints.Provider().key, "game", "without TomTom the game provider resolves")
    eq(win.header.markAll:IsEnabled(), false)
    eq(Lines(win.header.markAll, env)[2], "Install TomTom to mark many places.")
    ok(Has(Lines(win.header.route, env), GAME_ROUTE))
    env.Fire(win.header.markAll, "OnClick")
    eq(#fx.adds, 0, "a click on the inactive Mark all adds nothing")
    local rumi = fx.Row("Rumi of Gnomeregan: The Collected Works")
    eq(rumi.pin:IsEnabled(), true, "the pin works without TomTom")
    env.Fire(rumi.pin, "OnClick")
    eq(#fx.shows, 1); eq(#fx.tomtom.added, 0); eq(#fx.adds, 0, "the pin marks no extra points without marks")
    local dreamers = fx.Book("Secrets of the Dreamers")
    dreamers.spots[2] = { mapID = 1413, x = 0.5, y = 0.5 }
    for _, b in ipairs(fx.ns.Data.Books.list) do
        if b ~= dreamers then fx.game.completed[b.quest] = true end
    end
    fx.Refresh()
    eq(win.header.markAll.count.text, "1", "without TomTom a path and two spots still count one book")
    fx.Done()
end

do
    local fx = Build({ atlases = "none", provider = "game" })
    local win, env = fx.win, fx.env
    eq(Lines(win.header.markAll, env)[2], "Game waypoint shows one waypoint at a time. Choose TomTom in the Waypoints options.")
    ok(Has(Lines(win.header.route, env), "Game waypoint shows one stop at a time."))
    local rumi = fx.Row("Rumi of Gnomeregan: The Collected Works")
    env.Fire(rumi.pin, "OnClick")
    eq(#fx.shows, 1); eq(#fx.adds, 0, "the pin adds no extra points while the game provider is chosen")
    fx.ns.Waypoints.ProviderChanged()
    fx.settings.Guidance.provider = "tomtom"
    fx.ns.Waypoints.ProviderChanged()
    ok(Lines(win.header.markAll, env)[2]:find("books to mark$"), "a provider change redraws the shown window")
    ok(not Has(Lines(win.header.route, env), "Game waypoint shows one stop at a time."))
    fx.Done()
end

do
    local fx = Build({ atlases = "none", oldTomTom = true })
    local win, env = fx.win, fx.env
    eq(fx.ns.Waypoints.Provider().key, "game", "an old TomTom falls back to the game provider")
    eq(Lines(win.header.markAll, env)[2], "Update TomTom to 4.4.0 or newer.", "an old TomTom is not reported missing")
    fx.Done()
end

do
    local fx = Build({ atlases = "none", tomtom = false, noGame = true })
    local win, env = fx.win, fx.env
    eq(fx.ns.Waypoints.Provider(), nil, "no provider at all")
    eq(Lines(win.header.markAll, env)[2], "Install TomTom to mark many places.")
    ok(Has(Lines(win.header.route, env), "No waypoint addon: the route shows on the map only."))
    local rumi = fx.Row("Rumi of Gnomeregan: The Collected Works")
    ok(Has(Lines(rumi.pin, env), "No waypoint addon: the map opens without a marker."), "the pin says what it does without a provider")
    env.Fire(rumi.pin, "OnClick")
    eq(#fx.shows, 1, "the pin still calls Wp.Show"); eq(#fx.adds, 0)
    fx.Done()
end

do
    local fx = Build({ atlases = "all", noContinent = true })
    local win, env, UI = fx.win, fx.env, fx.ns.UI
    local menus = {}
    local realDropdown = UI.DropdownMenu
    UI.DropdownMenu = function(_, items) menus[#menus + 1] = items end
    env.Fire(win.header.route, "OnClick")
    UI.DropdownMenu = realDropdown
    eq(menus[1][1].disabled, true, "no continent: This continent is disabled")
    eq(menus[1][2].disabled, false, "All continents still works")
    ok(Has(Lines(win.header.route, env), "This continent: your zone is on no known continent."),
        "the tooltip says why This continent is off")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", inInstance = true })
    local tip = Lines(fx.win.header.route, fx.env)
    ok(Has(tip, "This continent: not available inside an instance."), "inside an instance the tooltip says so")
    ok(not Has(tip, "This continent: your zone is on no known continent."))
    fx.Done()
end

do
    local fx = Build({ atlases = "all", planner = false })
    local win, env, UI = fx.win, fx.env, fx.ns.UI
    eq(win.header.route:IsEnabled(), false, "no planner: Route is inactive")
    local tip = Lines(win.header.route, env)
    eq(tip[1], "Plan a route"); eq(tip[2], "Needs the Turn-in Route, which needs Questie.")
    local menus = {}
    local realDropdown = UI.DropdownMenu
    UI.DropdownMenu = function(_, items) menus[#menus + 1] = items end
    env.Fire(win.header.route, "OnClick")
    UI.DropdownMenu = realDropdown
    eq(#menus, 0, "an inactive Route opens no menu")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win = fx.win
    local unknown = fx.Book("Conjurer's Codex")
    fx.game.unknownMaps[unknown.spots[1].mapID] = true
    fx.Refresh()
    local row = fx.Row("Conjurer's Codex")
    eq(row.pin:IsEnabled(), false, "no map point: the pin is disabled")
    eq(Lines(row.pin, fx.env)[2], "No map location known.")
    eq(row.pin.icon.alpha, fx.ns.UI.DISABLED_ALPHA)
    win:Hide()
    eq(win.shown, false)
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win, env = fx.win, fx.env
    local live = 0
    for _, b in ipairs(fx.ns.Data.Books.list) do if not b.notLive then live = live + 1 end end
    eq(Lines(win.header.markAll, env)[2], live .. " books to mark", "Mark all counts books, not points")
    for _, w in ipairs(fx.ns.BooksLogic.MarkTargets(fx.B.model.books, fx.B.model.states)) do
        fx.tomtom.marked[w.mapID .. ":" .. w.x .. ":" .. w.y] = true
    end
    local dreamers = fx.Book("Secrets of the Dreamers")
    dreamers.spots[2] = { mapID = 1413, x = 0.5, y = 0.5 }
    fx.Refresh()
    eq(Lines(win.header.markAll, env)[2], "1 book to mark", "one new spot of one book")
    fx.tomtom.marked["1413:" .. dreamers.path.x .. ":" .. dreamers.path.y] = nil
    fx.tomtom.marked["1413:" .. dreamers.spots[1].x .. ":" .. dreamers.spots[1].y] = nil
    fx.Refresh()
    eq(Lines(win.header.markAll, env)[2], "1 book to mark", "a path and two spots are still one book")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win, env = fx.win, fx.env
    local row = fx.Row("Stonewrought Design")
    env.Fire(row.pin, "OnClick")
    local shown = fx.shows[#fx.shows]
    eq(shown.point.x, row.book.spots[1].x, "the pin shows the book's spot")
    local add = fx.adds[#fx.adds]
    eq(add.key, "KLH_BooksPin", "the pin adds under its own defer key")
    local path = false
    for _, t in ipairs(add.targets) do if t.x == row.book.path.x and t.y == row.book.path.y then path = true end end
    ok(path, "with TomTom the pin also marks the path")
    local reportedFirst = { quest = 99999, name = "Probe", spots = { { mapID = 1413, x = 0.1, y = 0.1, maybe = true } },
        path = { mapID = 1413, x = 0.5, y = 0.6, name = "Cave mouth" } }
    local primary, others = fx.B.UI.Points(reportedFirst)
    eq(primary.x, 0.5, "the pin prefers the path over a reported spot"); eq(primary.y, 0.6)
    eq(#others, 1); eq(others[1].x, 0.1, "the reported spot is one of the others")

    local rumi = fx.Book("Rumi of Gnomeregan: The Collected Works")
    rumi.spots[2].mapID = 9999
    fx.Refresh()
    env.Fire(fx.Row(rumi.name), "OnClick")
    local another = false
    for _, line in ipairs(win.hint.lines) do if line.shown and line.text.text == "Also reported at another spot." then another = true end end
    ok(another, "an unknown zone reads another spot")

    local book = fx.Book("Bewitchments and Glamours")
    fx.game.inLog[book.quest] = true
    fx.B.HandIn = function() return "Hand in to Ann (Stormwind)", { mapID = 1453, x = 0.1, y = 0.2, title = "Librarian Ann" } end
    fx.Refresh()
    env.Fire(fx.Row(book.name), "OnClick")
    local handIn = false
    for _, fs in ipairs(win.hint.texts) do if fs.shown and fs.text == "Hand it in at Librarian Ann." then handIn = true end end
    ok(handIn, "an inLog book names the NPC to hand it in at")

    local other = fx.Book("Rumi of Gnomeregan: The Collected Works")
    fx.game.inLog[other.quest] = true
    local asked = {}
    fx.B.HandIn = function(quest) asked[#asked + 1] = quest; return "Hand in to Ann (Stormwind)" end
    fx.Refresh()
    eq(#asked, 1, "a rebuild asks for the hand-in of the open row only"); eq(asked[1], book.quest)
    eq(fx.Row(other.name).openable, true, "an inLog row stays openable without asking")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win, env = fx.win, fx.env
    for id in pairs(fx.ns.Data.Books.zones) do fx.game.unknownMaps[id] = true end
    fx.Refresh()
    eq(win.header.route:IsEnabled(), false, "no known map: Route is inactive")
    eq(Lines(win.header.route, env)[2], "No map location known.")
    eq(Lines(win.header.markAll, env)[2], "No map location known.")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win, env, L = fx.win, fx.env, fx.ns.BooksLogic
    local stops, marks = 0, 0
    local realStops, realMarks = L.RouteStops, L.MarkTargets
    L.RouteStops = function(...) stops = stops + 1; return realStops(...) end
    L.MarkTargets = function(...) marks = marks + 1; return realMarks(...) end
    fx.Refresh()
    local afterUpdate, marksAfter = stops, marks
    ok(afterUpdate > 0 and marksAfter > 0, "an update computes the route counts and mark targets")
    Lines(win.header.route, env); Lines(win.header.markAll, env)
    local realDropdown = fx.ns.UI.DropdownMenu
    fx.ns.UI.DropdownMenu = function() end
    env.Fire(win.header.route, "OnClick")
    fx.ns.UI.DropdownMenu = realDropdown
    eq(stops, afterUpdate, "the tooltip and the menu reuse the route counts")
    eq(marks, marksAfter, "the mark control reuses the targets")
    L.RouteStops, L.MarkTargets = realStops, realMarks
    fx.Done()
end
