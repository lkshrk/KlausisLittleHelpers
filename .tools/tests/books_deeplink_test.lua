local Build = setfenv(assert(loadfile(".tools/tests/books_window_fixture.lua")), getfenv(1))()

local RUMI = "Rumi of Gnomeregan: The Collected Works"

local function RowTop(row)
    local _, _, _, _, y = row:GetPoint(1)
    return -y
end

local function Expected(win, row)
    local max = math.max(0, (win.list.contentHeight or 0) - win.list:GetHeight())
    return math.min(RowTop(row), max)
end

do
    local fx = Build({ atlases = "all" })
    local win, B = fx.win, fx.B
    local rumi = fx.Book(RUMI).quest
    for _, h in ipairs(win.headers) do
        if h.label.text == "Eastern Kingdoms" then fx.env.Fire(h, "OnClick") end
    end
    eq(B.View().collapsed[1415], true, "Eastern Kingdoms is collapsed")
    eq(win.hint.shown, false)
    fx.hubfx.Open(fx.hubfx.Other())
    fx.hubfx.Open("books", { quest = rumi })
    eq(B.View().collapsed[1415], nil, "the deep link expands the book's continent")
    eq(win.selected, rumi)
    eq(win.hint.shown, true)
    eq(win.hint.title.text, RUMI)
    local row = fx.Row(RUMI)
    eq(row.selected, true)
    ok(RowTop(row) > 0, "the row is below the top of the list")
    eq(win.list:GetScroll(), Expected(win, row), "the list scrolls to the row")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win = fx.win
    local rumi = fx.Book(RUMI).quest
    fx.hubfx.Open("books", { quest = rumi })
    local scroll = win.list:GetScroll()
    fx.hubfx.Open("books", { quest = 999999 })
    eq(win.selected, rumi, "an unknown quest keeps the selection")
    fx.hubfx.Open("books", { quest = "x" })
    fx.hubfx.Open("books", { faction = 1 })
    fx.hubfx.Open("books", {})
    eq(win.selected, rumi)
    eq(win.hint.shown, true)
    eq(win.list:GetScroll(), scroll, "and the scroll")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win = fx.win
    win.list:SetScroll(40)
    local offset = win.list:GetScroll()
    ok(offset > 0, "the list scrolls in the fixture")
    fx.hubfx.Open(fx.hubfx.Other())
    fx.hubfx.Open("books")
    eq(win.list:GetScroll(), offset, "a plain reopen keeps the scroll")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win = fx.win
    local rumi = fx.Book(RUMI).quest
    fx.hubfx.Open("books", { quest = rumi })
    win.list:SetScroll(10)
    fx.hubfx.Open("books")
    eq(win.list:GetScroll(), 10, "the scroll target is one-shot")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win, B = fx.win, fx.B
    local rumi = fx.Book(RUMI).quest
    fx.game.completed[rumi] = true
    B.Rebuild()
    B.View().hideDone = true
    B.Rebuild(true)
    fx.hubfx.Open("books", { quest = rumi })
    eq(B.View().hideDone, true, "a deep link leaves Hide handed in alone")
    eq(win.hint.shown, false, "a hidden handed-in book opens no pane")
    eq(fx.Row(RUMI), nil)
    B.View().hideDone = false
    B.Rebuild(true)
    eq(win.selected, rumi)
    eq(win.hint.shown, true, "showing it again brings the pane back")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win, B = fx.win, fx.B
    local plain
    for _, book in ipairs(B.NamedBooks()) do
        if not B.UI.Openable(book, B.States()[book.quest]) then plain = book break end
    end
    if plain then
        fx.hubfx.Open("books", { quest = plain.quest })
        eq(win.hint.shown, false, "a book with nothing to open shows no pane")
    end
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win = fx.win
    local rumi = fx.Book(RUMI).quest
    fx.hubfx.Open("books", { quest = rumi })
    local row = fx.Row(RUMI)
    local top = Expected(win, row)
    win.list:SetScroll(0)
    win.detail:SetScroll(15)
    local paneScroll = win.detail:GetScroll()
    fx.hubfx.Open("books", { quest = rumi })
    eq(win.list:GetScroll(), Expected(win, fx.Row(RUMI)), "a second link scrolls to the row again")
    eq(win.list:GetScroll(), top)
    eq(win.detail:GetScroll(), paneScroll, "and keeps the pane's scroll")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win = fx.win
    local dead
    for _, book in ipairs(fx.ns.Data.Books.list) do
        if book.notLive then dead = book break end
    end
    ok(dead ~= nil, "the fixture has a notLive book")
    fx.hubfx.Open("books", { quest = dead.quest })
    eq(win.selected, dead.quest, "a notLive book is selected, no error")
    eq(win.hint.shown, true, "its hint opens like any book's")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win, B = fx.win, fx.B
    local book = fx.Book(RUMI)
    book.spots = { { mapID = 999999, x = 0.5, y = 0.5 } }
    fx.env.FireEvent("GET_ITEM_INFO_RECEIVED", book.item)
    fx.env.RunTimers(0)
    B.View().collapsed.other = true
    B.Rebuild(true)
    fx.hubfx.Open("books", { quest = book.quest })
    eq(B.View().collapsed.other, nil, "the Other zones group expands")
    eq(win.selected, book.quest)
    local row = fx.Row(RUMI)
    ok(row ~= nil, "its row shows")
    eq(win.list:GetScroll(), Expected(win, row), "and the list scrolls to it")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win, B = fx.win, fx.B
    local rumi = fx.Book(RUMI).quest
    win.list:SetScroll(0)
    fx.hubfx.Open(fx.hubfx.Other())
    B.window.focus = nil
    B.window:Focus(rumi)
    B.window.focus = nil
    fx.game.counts[fx.Live()[3].item] = 1
    fx.env.FireEvent("BAG_UPDATE_DELAYED")
    fx.env.RunTimers(0)
    fx.hubfx.Open("books")
    ok(win.focus == nil, "no focus survives")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win, B = fx.win, fx.B
    local rumi = fx.Book(RUMI).quest
    fx.hubfx.Open(fx.hubfx.Other())
    win.shown = false
    win.list:SetScroll(0)
    B.ShowPage({ quest = rumi })
    ok(win.focus == nil, "a link with no render leaves no focus behind")
    win.shown = true
    fx.game.counts[fx.Live()[3].item] = 1
    fx.env.FireEvent("BAG_UPDATE_DELAYED")
    fx.env.RunTimers(0)
    B.Rebuild(true)
    eq(win.list:GetScroll(), 0, "a later render does not scroll the list")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local win = fx.win
    local rumi = fx.Book(RUMI).quest
    fx.hubfx.Frame():Hide()
    eq(fx.ns.Hub.IsShown(), false)
    eq(fx.ns.Hub.Open("books", { quest = rumi }), true)
    eq(win.shown, true, "the hub shows the page")
    eq(win.selected, rumi)
    eq(win.hint.shown, true)
    eq(win.list:GetScroll(), Expected(win, fx.Row(RUMI)))
    fx.env.RunTimers(0)
    eq(win.selected, rumi, "the deferred re-show keeps it")
    eq(win.list:GetScroll(), Expected(win, fx.Row(RUMI)))
    fx.Done()
end
