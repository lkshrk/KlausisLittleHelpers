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
    eq(tip[1], "Add to the route"); eq(tip[2], "Needs the Turn-in Route, which needs Questie.")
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

do
    local fx = Build({ atlases = "all" })
    local win, env, UI = fx.win, fx.env, fx.ns.UI
    local off = { ["books-here"] = true }
    fx.ns.RouteMix = { Enabled = function(key) return not off[key] end }
    fx.Refresh()
    local menus = {}
    local realDropdown = UI.DropdownMenu
    UI.DropdownMenu = function(_, items) menus[#menus + 1] = items end
    env.Fire(win.header.route, "OnClick")
    eq(menus[1][1].disabled, true, "This continent is disabled while its source is switched off")
    eq(menus[1][2].disabled, false, "All continents still works")
    off["books-all"] = true
    fx.Refresh()
    eq(win.header.route:IsEnabled(), false, "both off: Route is inactive")
    eq(Lines(win.header.route, env)[2], "Books are switched off on the Route page.", "with the reason")
    UI.DropdownMenu = realDropdown
    fx.ns.RouteMix = nil
    fx.Done()
end
