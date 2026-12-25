local Build = setfenv(assert(loadfile(".tools/tests/books_window_fixture.lua")), getfenv(1))()

do
    local fx = Build({ atlases = "none" })
    local B, ns = fx.B, fx.ns
    eq(B.HubSection.id, "books"); eq(B.HubSection.group, "quests"); eq(B.HubSection.order, 30); eq(B.HubSection.title, "Books"); eq(B.HubSection.icon, "hubBooks")
    eq(ns.HubContract.Validate({ section = B.HubSection }), true)
    eq(B.HubCount(), "0/" .. B.model.progress.total)
    local live = fx.Live()
    fx.game.completed[live[1].quest] = true
    fx.Refresh()
    eq(B.HubCount(), "1/" .. B.model.progress.total)
    eq(select(2, B.HubCount()), nil, "no style until every book is in")
    for _, book in ipairs(live) do fx.game.completed[book.quest] = true end
    fx.Refresh()
    local total = B.model.progress.total
    local text, style = B.HubCount()
    eq(text, total .. "/" .. total); eq(style, "done", "every live book handed in is done")
    fx.env.RunTimers(0)
    local railLine
    for _, line in ipairs(fx.hub.rail.lines) do
        if line:IsShown() and line.title.text == "Books" then railLine = line end
    end
    ok(railLine and railLine.doneIcon:IsShown(), "the rail's Books line shows the done check")
    eq(railLine.count:IsShown(), false)
    fx.Done()

    fx = Build({ atlases = "none" })
    fx.env.FireEvent("QUEST_LOG_UPDATE")
    local data = fx.ns.Data.Books
    fx.ns.Data.Books = nil
    eq(fx.B.Progress(), nil, "no data, no progress")
    eq(fx.B.HubCount(), nil, "no progress, no count")
    fx.ns.Data.Books = data
    fx.Done()

    fx = Build({ atlases = "none" })
    local item = fx.ns.Data.Books.list[1].item
    fx.env.FireEvent("GET_ITEM_INFO_RECEIVED", item)
    fx.env.RunTimers(0)
    fx.ns.Data.Books.list, fx.ns.Data.Books.milestones = {}, {}
    fx.env.FireEvent("GET_ITEM_INFO_RECEIVED", item)
    fx.env.RunTimers(0)
    eq(fx.B.HubCount(), nil, "without live books there is no count")
    fx.Done()

    fx = Build({ atlases = "none" })
    B, ns = fx.B, fx.ns
    local win = fx.win
    fx.hubfx.Open(fx.hubfx.Other())
    eq(win.shown, false, "another page hides the books page")
    B.Toggle()
    eq(ns.Hub.Current(), "books"); eq(fx.hub.shown, true)
    B.Toggle()
    eq(fx.hub.shown, false); eq(win.shown, false)
    B.Toggle()
    eq(ns.Hub.Current(), "books")

    fx.Mixed()
    local hubWin = fx.hub
    win.list:SetScroll(40)
    local offset = win.list:GetScroll()
    ok(offset > 0, "the list scrolls in the fixture: " .. offset)
    local open = win.hint and win.hint.shown
    ok(open, "a hint block is open")
    local selected = win.selected
    local collapsedHeader = win.headers[1]
    fx.env.Fire(collapsedHeader, "OnClick")
    local collapsed = {}
    for k, v in pairs(B.View().collapsed) do collapsed[k] = v end
    ok(next(collapsed), "a continent is collapsed")
    win.list:SetScroll(offset)
    local paneShown, paneTitle = win.detail.shown, win.hint.title.text
    local function Kept(what)
        eq(win.detail.shown, paneShown, what .. ": the pane is kept")
        eq(win.hint.title.text, paneTitle, what .. ": the pane title is kept")
        eq(win.selected, selected, what .. ": the open hint is kept")
        eq(win.list:GetScroll(), offset, what .. ": the scroll offset is kept")
        for k, v in pairs(collapsed) do eq(B.View().collapsed[k], v, what .. ": the collapsed continent is kept") end
    end
    eq(fx.hubfx.Open("books"), true)
    Kept("a second Open")
    for _, line in ipairs(hubWin.rail.lines) do
        if line.id == "books" then fx.env.Fire(line, "OnClick") end
    end
    Kept("a rail reselect")

    fx.env.Fire(win.header.route, "OnClick")
    eq(ns.UI.IsMenuOpen(win.header.route), true)
    fx.hubfx.Open(fx.hubfx.Other())
    eq(ns.UI.IsMenuOpen(), false, "switching section closes the Route menu")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local quest = fx.Book("Rumi of Gnomeregan: The Collected Works").quest
    fx.hubfx.Open(fx.hubfx.Other())
    fx.game.completed[quest] = true
    fx.env.FireEvent("QUEST_TURNED_IN")
    fx.env.RunTimers(0)
    fx.hubfx.Open("books")
    eq(fx.Row("Rumi of Gnomeregan: The Collected Works").icon.iconName, "done", "switching back shows the hand-in")
    ok(fx.win.band.summary:GetText():find("1/" .. fx.B.model.progress.total, 1, true), "and its count")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win, env, B, game = fx.win, fx.env, fx.B, fx.game
    local RUMI = "Rumi of Gnomeregan: The Collected Works"
    local rumi = fx.Book(RUMI)
    local function Texts()
        local out = {}
        for _, fs in ipairs(win.hint.texts) do if fs.shown then out[fs.text] = true end end
        return out
    end
    local function Pane(what, shown, quest)
        eq(win.detail.shown, shown, what .. ": the pane")
        eq(win.hint.shown, shown, what .. ": the hint")
        if shown then eq(win.hint.title.text, quest, what .. ": the pane title") end
    end
    env.Fire(fx.Row(RUMI), "OnClick")
    Pane("selected", true, RUMI)

    B.View().hideDone = false
    game.completed[rumi.quest] = true
    fx.Refresh()
    Pane("handed in, still shown", true, RUMI)
    B.View().hideDone = true
    fx.Refresh()
    eq(fx.Row(RUMI), nil, "a handed-in book is hidden by Hide handed in")
    Pane("hidden by Hide handed in", false)
    eq(win.selected, rumi.quest, "a hidden row keeps the selection")
    B.View().hideDone = false
    fx.Refresh()
    Pane("un-hidden", true, RUMI)
    eq(fx.Row(RUMI).selected, true, "un-hidden: the row is selected again")
    game.completed[rumi.quest] = nil
    fx.Refresh()

    ok(not Texts()["Use it from your bags."], "missing: no bag line")
    game.counts[rumi.item] = 1
    fx.Refresh()
    ok(Texts()["Use it from your bags."], "found: the pane follows the new state")
    game.completed[rumi.quest] = true
    game.counts[rumi.item] = nil
    fx.Refresh()
    ok(not Texts()["Use it from your bags."], "handed in: the bag line is gone")
    Pane("handed in", true, RUMI)
    game.completed[rumi.quest] = nil
    fx.Refresh()

    local header = win.headers[2]
    env.Fire(header, "OnClick")
    Pane("continent collapsed", false)
    eq(win.selected, rumi.quest, "a collapsed continent keeps the selection")
    env.Fire(win.headers[2], "OnClick")
    Pane("continent expanded", true, RUMI)

    for _, book in ipairs(fx.Live()) do game.completed[book.quest] = true end
    B.View().hideDone = true
    fx.Refresh()
    eq(win.empty.shown, true, "every book handed in and hidden: the empty state shows")
    Pane("empty state", false)
    eq(win.list.shown, false)
    eq(win.selected, rumi.quest, "the empty state keeps the selection")
    B.View().hideDone = false
    fx.Refresh()
    eq(win.empty.shown, false, "leaving the empty state")
    Pane("left the empty state", true, RUMI)

    game.completed = {}
    fx.Refresh()
    local realItems = B.UI.HintItems
    B.UI.HintItems = function()
        local items = {}
        for i = 1, 40 do items[i] = { text = "Line " .. i } end
        return items
    end
    win.detail:SetHeight(300)
    fx.Refresh()
    ok(win.detail.contentHeight > 300, "a long hint grows the pane's scroll content: " .. win.detail.contentHeight)
    win.detail:SetScroll(60)
    eq(win.detail:GetScroll(), 60, "the pane scrolls")
    fx.Refresh()
    eq(win.detail:GetScroll(), 60, "a redraw of the same book keeps the scroll")
    fx.hubfx.Open("books")
    eq(win.detail:GetScroll(), 60, "a repeated show keeps the scroll")
    env.Fire(fx.Row("Secrets of the Dreamers"), "OnClick")
    eq(win.detail:GetScroll(), 0, "another book starts at the top")
    B.UI.HintItems = realItems
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win, env, B, game = fx.win, fx.env, fx.B, fx.game
    local RUMI = "Rumi of Gnomeregan: The Collected Works"
    local rumi = fx.Book(RUMI)
    local realItems = B.UI.HintItems
    B.UI.HintItems = function()
        local items = {}
        for i = 1, 40 do items[i] = { text = "Line " .. i } end
        return items
    end
    win.detail:SetHeight(300)
    env.Fire(fx.Row(RUMI), "OnClick")
    win.detail:SetScroll(60)
    eq(win.detail:GetScroll(), 60, "the pane scrolls")
    env.Fire(win.headers[2], "OnClick")
    eq(win.detail.shown, false)
    env.Fire(win.headers[2], "OnClick")
    eq(win.detail:GetScroll(), 60, "a collapsed and expanded continent keeps the pane scroll")

    game.completed[rumi.quest] = true
    fx.Refresh()
    B.View().hideDone = true
    fx.Refresh()
    eq(fx.Row(RUMI), nil)
    B.View().hideDone = false
    fx.Refresh()
    eq(win.detail:GetScroll(), 60, "Hide handed in off and on keeps it")

    for _, book in ipairs(fx.Live()) do game.completed[book.quest] = true end
    B.View().hideDone = true
    fx.Refresh()
    eq(win.empty.shown, true)
    B.View().hideDone = false
    fx.Refresh()
    eq(win.detail:GetScroll(), 60, "the empty state and back keeps it")

    env.Fire(fx.Row("Secrets of the Dreamers"), "OnClick")
    eq(win.detail:GetScroll(), 0, "another book resets it")
    B.UI.HintItems = realItems
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win, env, ns = fx.win, fx.env, fx.ns
    local function OpenMenu()
        env.Fire(win.header.route, "OnClick")
        eq(ns.UI.IsMenuOpen(win.header.route), true, "the Route menu opens")
    end
    OpenMenu()
    ns.Hub.Toggle("books")
    eq(fx.hub.shown, false, "the toggle closes the hub")
    eq(ns.UI.IsMenuOpen(), false, "closing the hub closes the Route menu")

    ns.Hub.Open("books")
    OpenMenu()
    fx.hub:Hide()
    eq(ns.UI.IsMenuOpen(), false, "hiding the hub window alone closes the Route menu")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local ns, B, game = fx.ns, fx.B, fx.game
    local refreshes = 0
    local realRefresh = ns.Hub.Refresh
    ns.Hub.Refresh = function(...) refreshes = refreshes + 1; return realRefresh(...) end
    fx.env.RunTimers(0)
    refreshes = 0
    fx.hubfx.Open(fx.hubfx.Other())
    fx.hubfx.Open("books")
    eq(refreshes, 0, "opening the page with unchanged data does not refresh the hub")
    fx.hubfx.Open("books", { quest = fx.Book("Rumi of Gnomeregan: The Collected Works").quest })
    eq(refreshes, 0, "nor does a deep link")
    game.completed[fx.Live()[1].quest] = true
    B.Rebuild()
    eq(refreshes, 1, "a changed book state does")
    ns.Hub.Refresh = realRefresh
    fx.Done()
end

do
    local fx = Build({ atlases = "all", realWidths = true })
    local win, milestones = fx.win, fx.ns.Data.Books.milestones
    eq(#win.rewardsPanel.rows, #milestones, "all reward milestones are shown")
    eq(win.rewardsPanel.columns, 1, "rewards use the full width to show their names")
    for i, milestone in ipairs(milestones) do
        eq(win.rewardLines[i].title.text, milestone.name, "reward name is shown")
        eq(win.rewardLines[i].detail.text, milestone.books .. " books", "reward threshold is shown")
        ok(not fx.ns.UI.IsCut(win.rewardLines[i].title), "full milestone name fits at real font widths")
    end
    fx.game.completed[milestones[#milestones].quest] = true
    fx.env.FireEvent("QUEST_TURNED_IN")
    fx.env.RunTimers(0)
    eq(win.rewardLines[#milestones].value.text, "Complete", "a later reward updates independently of the first unclaimed reward")
    fx.game.level = 1
    fx.Refresh()
    eq(win.rewardLines[2].value.text, "20 more", "level only matters once enough books are handed in")
    for i = 1, 20 do fx.game.completed[fx.Live()[i].quest] = true end
    fx.game.completed[milestones[1].quest] = true
    fx.Refresh()
    eq(win.rewardLines[2].value.text, "Level 20", "level gate shown after reaching threshold")
    ok(win.rewardLines[1].icon:IsShown(), "claimed reward shows completion icon")
    local check = fx.ns.UI.Textures
    local probe = win:CreateTexture()
    check.ApplyDone(probe, win.rewardLines[1].iconSize)
    eq(win.rewardLines[1].icon.file, probe.file, "the icon is the shared completion file")
    eq(win.rewardLines[1].icon.atlas, probe.atlas, "the icon is the shared completion atlas")
    eq(win.rewardLines[1].value.text, "Complete", "claimed reward is complete")
    eq(#win.collectionPanel.rows, #win.rows + #win.headers, "collection is managed by Panel:Stack")
    fx.Done()
end
