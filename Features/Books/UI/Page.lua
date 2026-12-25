local _, ns = ...
local UI = ns.UI

ns.Books = ns.Books or {}
local B = ns.Books
B.UI = B.UI or {}

local MAP_KEY, MARKS_KEY, PIN_KEY = "KLH_BooksMap", "KLH_BooksMarks", "KLH_BooksPin"
local ALL_DONE = "Every book is handed in."

local function GroupCount(g, view)
    if view.hideDone and g.shown < g.total then return g.shown .. "/" .. g.total end
    return g.done .. "/" .. g.total
end

local function AllHidden(model, view)
    local p = model.progress or {}
    return view.hideDone and (p.total or 0) > 0 and p.handedIn == p.total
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

local function List(win, handlers)
    local area = win.collectionPanel.area
    local function NewHeader(parent) return UI.ZoneHeader(parent, handlers.onCollapse) end
    local function NewRow(parent) return B.UI.BookRow(parent, handlers) end

    function area:Build(model, view, groups, open)
        self:ReleaseAll()
        win.rows, win.headers, win.rowTops = {}, {}, {}
        local frames = {}
        for _, g in ipairs(groups) do
            if g.total > 0 or #g.rows > 0 then
                local h = self:Acquire("header", NewHeader)
                h:Set(g.id, g.name, GroupCount(g, view), g.collapsed)
                h:SetStatus(g.total > 0 and g.done == g.total and "done" or nil)
                win.headers[#win.headers + 1] = h
                frames[#frames + 1] = h
                if not g.collapsed then
                    for _, book in ipairs(g.rows) do
                        local bookState = model.states[book.quest]
                        local row = self:Acquire("row", NewRow)
                        row:Update(book, bookState, { openable = B.UI.Openable(book, bookState),
                            selected = open ~= nil and open.book.quest == book.quest })
                        win.rows[#win.rows + 1] = row
                        frames[#frames + 1] = row
                    end
                end
            end
        end
        win.collectionPanel:Stack(frames)
        for _, row in ipairs(win.rows) do
            local _, _, _, _, y = row:GetPoint()
            win.rowTops[row.book.quest] = -y
        end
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
            if Wp.Can("marks") and others and #others > 0 then Wp.AddAll(others, PIN_KEY .. "_" .. book.quest) end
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
    win.band = UI.TitleBand(win.body)
    win.band:SetTitle("Books")
    win.header = B.UI.Header(win.band, handlers)
    win.band:SetActions({ win.header.hide, win.header.route, win.header.markAll })
    win.collectionPanel = UI.Panel(win.body, { slot = { 0, 6, 0, 6 }, title = "Collection", scroll = true })
    win.detailPanel = UI.Panel(win.body, { slot = { 6, 6, 0, 3 }, title = "Selected book", scroll = true })
    win.rewardsPanel = UI.Panel(win.body, { slot = { 6, 6, 3, 3 }, title = "Rewards" })
    win.rewardLines = {}
    for i = 1, 4 do win.rewardLines[i] = UI.TwoLineRow(win.rewardsPanel:Body(), { height = 36 }) end
    local Lay = UI.Layout
    win.list = List(win, handlers)
    win.rows, win.headers, win.rowTops = {}, {}, {}
    win.detail = win.detailPanel.area
    win.hint = B.UI.HintBlock(win.detail.content, handlers)
    win.hint:SetPoint("TOPLEFT", win.detail.content, "TOPLEFT", 0, 0)
    win.hint:Hide()
    win.detail:Hide()
    win.emptyArea = win.collectionPanel.body
    win.empty = UI.EmptyState(win.emptyArea)
    win.empty:SetPoint("CENTER", win.emptyArea, "CENTER", 0, 0)
    win:SetScript("OnHide", function()
        if UI.IsMenuOpen(win.header.route) then UI.CloseMenus() end
    end)

    function win:Render(model)
        self.model = model
        local view = B.View()
        self.header:Update(model, view)
        local p = model.progress or {}
        self.band:SetSummary((p.handedIn or 0) .. "/" .. (p.total or 0) .. " handed in", (p.found or 0) .. " found")
        self.band:SetSummaryTip(B.UI.CountLines(p))
        self.collectionPanel:SetCount(tostring(p.total or 0))
        local milestones = (ns.Data.Books and ns.Data.Books.milestones) or {}
        local rewards = {}
        for i, milestone in ipairs(milestones) do
            local row = self.rewardLines[i]
            if row then
                local done = model.facts.completed and model.facts.completed[milestone.quest]
                local value = done and "Complete" or (p.handedIn or 0) >= milestone.books and "Ready" or
                    tostring(milestone.books - (p.handedIn or 0)) .. " more"
                if not done and (p.handedIn or 0) >= milestone.books and milestone.level and (model.facts.level or 0) < milestone.level then
                    value = "Level " .. milestone.level
                end
                row:Set({ title = milestone.name, detail = milestone.books .. " books", value = value, done = done,
                    tooltip = { { text = milestone.name, gold = true }, { text = milestone.books .. " books" }, { text = value } } })
                rewards[#rewards + 1] = row
            end
        end
        self.rewardsPanel:Stack(rewards)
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
        self.detailPanel:SetEmpty(not open and { icon = UI.Textures.NAMES.loreBook.file, heading = "Select a book to see its hints." } or nil)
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
    id = "books", group = "quests", order = 30, title = "Books", icon = "hubBooks",
    build = function(h, w, ht)
        B.window = B.CreatePage(h, w, ht)
        return B.window
    end,
    show = function(_, target) B.ShowPage(target) end,
    count = function() return B.HubCount() end,
}
