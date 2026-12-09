local _, ns = ...
local UI = ns.UI

ns.Books = ns.Books or {}
local B = ns.Books
B.UI = B.UI or {}

local MAP_KEY, MARKS_KEY, PIN_KEY = "KLH_BooksMap", "KLH_BooksMarks", "KLH_BooksPin"
local ALL_DONE = "Every book is handed in."
local LIST_W = 392

local function GroupCount(g, view)
    if view.hideDone and g.shown < g.total then return g.shown .. "/" .. g.total end
    return g.done .. "/" .. g.total
end

local function AllHidden(model, view)
    local p = model.progress or {}
    return view.hideDone and (p.total or 0) > 0 and p.handedIn == p.total
end

local function PaneWidth(pageWidth)
    return pageWidth - 3 * UI.Layout.PAD - LIST_W
end

local function OpenBook(selected, model, groups)
    if not selected then return nil end
    for _, g in ipairs(groups) do
        if not g.collapsed then
            for _, book in ipairs(g.rows) do
                local state = model.states[book.quest]
                if book.quest == selected and B.UI.Openable(book, state) then return { book = book, state = state } end
            end
        end
    end
    return nil
end

local function Top()
    return -(B.UI.HeaderHeight() + UI.Layout.ROW_GAP)
end

local function List(win, handlers)
    local Lay = UI.Layout
    local area = UI.ScrollArea(win.body)
    area:SetPoint("TOPLEFT", win.body, "TOPLEFT", Lay.PAD, Top())
    area:SetPoint("BOTTOMLEFT", win.body, "BOTTOMLEFT", Lay.PAD, Lay.BOTTOM)
    area:SetWidth(LIST_W)
    local function NewHeader(parent) return UI.ZoneHeader(parent, handlers.onCollapse) end
    local function NewRow(parent) return B.UI.BookRow(parent, handlers) end

    local function Place(state, frame, x, height)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", area.content, "TOPLEFT", x, -state.y)
        state.y = state.y + height
    end

    local function AddRows(state, g, model, open)
        for i, book in ipairs(g.rows) do
            if i > 1 then state.y = state.y + Lay.ROW_GAP end
            local bookState = model.states[book.quest]
            local openable = B.UI.Openable(book, bookState)
            local isOpen = open ~= nil and open.book.quest == book.quest
            local row = area:Acquire("row", NewRow)
            row:SetRowWidth(state.width)
            row:Update(book, bookState, { openable = openable, selected = isOpen })
            win.rows[#win.rows + 1] = row
            win.rowTops[book.quest] = state.y
            Place(state, row, 0, row:GetHeight())
        end
    end

    function area:Build(model, view, groups, open)
        self:ReleaseAll()
        win.rows, win.headers, win.rowTops = {}, {}, {}
        local state = { y = 0, width = self:ContentWidth() }
        for _, g in ipairs(groups) do
            if g.total > 0 or #g.rows > 0 then
                if state.y > 0 then state.y = state.y + Lay.GROUP_GAP end
                local h = self:Acquire("header", NewHeader)
                h:SetWidth(state.width)
                h:Set(g.id, g.name, GroupCount(g, view), g.collapsed)
                h:SetStatus(g.total > 0 and g.done == g.total and "done" or nil)
                win.headers[#win.headers + 1] = h
                Place(state, h, 0, h:GetHeight())
                if not g.collapsed and #g.rows > 0 then
                    state.y = state.y + Lay.ROW_GAP
                    AddRows(state, g, model, open)
                end
            end
        end
        self:SetContentHeight(state.y + Lay.BOTTOM)
    end
    return area
end

function B.CreatePage(host, width, height)
    local win = CreateFrame("Frame", nil, host)
    win:SetAllPoints(host)
    win:SetSize(width, height)
    win.body = win
    local function Redraw()
        if win.model then win:Render(win.model) end
    end
    local Wp = ns.Waypoints
    local handlers = {
        onSelect = function(book)
            win.selected = win.selected ~= book.quest and book.quest or nil
            Redraw()
        end,
        onPin = function(book, point, others)
            Wp.Show(point, point.title or book.name, { deferKey = MAP_KEY })
            if Wp.Can("marks") and others and #others > 0 then Wp.AddAll(others, PIN_KEY) end
        end,
        onPlace = function(point, title)
            Wp.Show(point, title, { deferKey = MAP_KEY })
        end,
        onMarkAll = function(targets)
            if not Wp.Can("marks") then return end
            Wp.AddAll(Wp.Unmarked(targets), MARKS_KEY, Redraw)
            Redraw()
        end,
        onRoute = function(scope) B.Plan(scope) end,
        onHideDone = function()
            local view = B.View()
            view.hideDone = not view.hideDone
            Redraw()
        end,
        onCollapse = function(key, collapsed)
            B.View().collapsed[key] = collapsed or nil
            Redraw()
        end,
    }
    win.header = B.UI.Header(win.body, handlers)
    win.header:SetPoint("TOPLEFT", win.body, "TOPLEFT", 0, 0)
    win.header:SetPoint("TOPRIGHT", win.body, "TOPRIGHT", 0, 0)
    local Lay = UI.Layout
    win.list = List(win, handlers)
    win.rows, win.headers, win.rowTops = {}, {}, {}
    win.detail = UI.ScrollArea(win.body)
    win.detail:SetPoint("TOPLEFT", win.body, "TOPLEFT", Lay.PAD + LIST_W + Lay.PAD, Top())
    win.detail:SetPoint("BOTTOMRIGHT", win.body, "BOTTOMRIGHT", -Lay.PAD, Lay.BOTTOM)
    win.detail:SetWidth(PaneWidth(width))
    win.hint = B.UI.HintBlock(win.detail.content, handlers)
    win.hint:SetPoint("TOPLEFT", win.detail.content, "TOPLEFT", 0, 0)
    win.hint:Hide()
    win.detail:Hide()
    win.emptyArea = CreateFrame("Frame", nil, win.body)
    win.emptyArea:SetPoint("TOPLEFT", win.body, "TOPLEFT", Lay.PAD, Top())
    win.emptyArea:SetPoint("BOTTOMRIGHT", win.body, "BOTTOMRIGHT", -Lay.PAD, Lay.BOTTOM)
    win.empty = UI.EmptyState(win.body)
    win.empty:SetPoint("CENTER", win.emptyArea, "CENTER", 0, 0)
    win:SetScript("OnHide", function()
        if UI.IsMenuOpen(win.header.route) then UI.CloseMenus() end
    end)

    function win:Render(model)
        self.model = model
        local view = B.View()
        self.header:Update(model, view)
        if AllHidden(model, view) then
            self.list:ReleaseAll()
            self.rows, self.headers = {}, {}
            self.list:Hide()
            self.focus = nil
            self:UpdateDetail(nil)
            self.empty:Set({ icon = UI.Textures.NAMES.loreBook.file, heading = ALL_DONE })
            self.empty:Show()
            return
        end
        self.empty:Hide()
        self.list:Show()
        local groups = ns.BooksLogic.Groups(model.books, model.states,
            { continent = model.facts.continent, hideDone = view.hideDone, collapsed = view.collapsed })
        local offset = self.list:GetScroll()
        local open = OpenBook(self.selected, model, groups)
        self.list:Build(model, view, groups, open)
        self.list:SetScroll(self.rowTops[self.focus] or offset)
        self.focus = nil
        self:UpdateDetail(open)
    end

    function win:Focus(quest)
        self.selected, self.focus = quest, quest
    end

    function win:UpdateDetail(open)
        self.detail:SetShown(open ~= nil)
        if not open then
            self.hint:Hide()
            if not self.selected then self.paneQuest = nil end
            return
        end
        local paneHeight = self.hint:Update(B.UI.HintItems(open.book, open.state), self.detail:ContentWidth(), open.book.name)
        self.hint:Show()
        self.detail:SetContentHeight(paneHeight + Lay.BOTTOM)
        if self.paneQuest ~= open.book.quest then self.detail:ScrollToTop() end
        self.paneQuest = open.book.quest
    end

    UI.OnLooksChanged(function()
        if win:IsShown() then Redraw() end
    end)
    return win
end

B.HubSection = {
    id = "books", group = "track", order = 20, title = "Books",
    build = function(h, w, ht)
        B.window = B.CreatePage(h, w, ht)
        return B.window
    end,
    show = function(_, target) B.ShowPage(target) end,
    count = function() return B.HubCount() end,
}
