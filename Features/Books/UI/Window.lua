local _, ns = ...
local UI = ns.UI

ns.Books = ns.Books or {}
local B = ns.Books
B.UI = B.UI or {}

local WIDTH, HEIGHT, TITLE_HEIGHT = 420, 496, 26
local MAP_KEY, MARKS_KEY, PIN_KEY = "KLH_BooksMap", "KLH_BooksMarks", "KLH_BooksPin"
local ALL_DONE = "Every book is handed in."

function B.View()
    local view = ns.CharData("books")
    if view.hideDone == nil then view.hideDone = false end
    if type(view.collapsed) ~= "table" then view.collapsed = {} end
    return view
end

local function GroupCount(g, view)
    if view.hideDone and g.shown < g.total then return g.shown .. "/" .. g.total end
    return g.done .. "/" .. g.total
end

local function AllHidden(model, view)
    local p = model.progress or {}
    return view.hideDone and (p.total or 0) > 0 and p.handedIn == p.total
end

local function List(win, handlers)
    local Lay = UI.Layout
    local area = UI.ScrollArea(win.body)
    area:SetPoint("TOPLEFT", win.body, "TOPLEFT", Lay.PAD, -(B.UI.HeaderHeight() + Lay.ROW_GAP))
    area:SetPoint("BOTTOMRIGHT", win.body, "BOTTOMRIGHT", -Lay.PAD, Lay.BOTTOM)
    local function NewHeader(parent) return UI.ZoneHeader(parent, handlers.onCollapse) end
    local function NewRow(parent) return B.UI.BookRow(parent, handlers) end
    local function NewHint(parent) return B.UI.HintBlock(parent, handlers) end

    local function Place(state, frame, x, height)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", area.content, "TOPLEFT", x, -state.y)
        state.y = state.y + height
    end

    local function AddRows(state, g, model)
        for i, book in ipairs(g.rows) do
            if i > 1 then state.y = state.y + Lay.ROW_GAP end
            local bookState = model.states[book.quest]
            local openable = B.UI.Openable(book, bookState)
            local open = win.selected == book.quest and openable
            local row = area:Acquire("row", NewRow)
            row:SetRowWidth(state.width)
            row:Update(book, bookState, { openable = openable, selected = open })
            win.rows[#win.rows + 1] = row
            Place(state, row, 0, row:GetHeight())
            if open then
                local block = area:Acquire("hint", NewHint)
                local indent = B.UI.HintIndent()
                win.hint = block
                Place(state, block, indent, block:Update(B.UI.HintItems(book, bookState), state.width - indent))
            end
        end
    end

    function area:Build(model, view, groups)
        self:ReleaseAll()
        win.rows, win.headers, win.hint = {}, {}, nil
        local width = self:ContentWidth()
        local state = { y = 0, width = width > 0 and width or WIDTH - 2 * Lay.PAD }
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
                    AddRows(state, g, model)
                end
            end
        end
        self:SetContentHeight(state.y + Lay.BOTTOM)
    end
    return area
end

function B.CreateWindow()
    local win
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
    win = UI.Window({ name = "KLHBookWindow", title = "Library Books", settingsKey = "Books",
        width = WIDTH, height = HEIGHT, titleHeight = TITLE_HEIGHT })
    win.header = B.UI.Header(win.body, handlers)
    win.header:SetPoint("TOPLEFT", win.body, "TOPLEFT", 0, 0)
    win.header:SetPoint("TOPRIGHT", win.body, "TOPRIGHT", 0, 0)
    win.list = List(win, handlers)
    win.rows, win.headers = {}, {}
    win.empty = UI.EmptyState(win.body)
    win.empty:SetPoint("CENTER", win.list, "CENTER", 0, 0)
    win:HookScript("OnHide", function()
        if UI.IsMenuOpen(win.header.route) then UI.CloseMenus() end
    end)

    function win:Render(model)
        self.model = model
        local view = B.View()
        self.header:Update(model, view)
        if AllHidden(model, view) then
            self.list:ReleaseAll()
            self.rows, self.headers, self.hint = {}, {}, nil
            self.list:Hide()
            self.empty:Set({ icon = UI.Textures.NAMES.loreBook.file, heading = ALL_DONE })
            self.empty:Show()
            return
        end
        self.empty:Hide()
        self.list:Show()
        local groups = ns.BooksLogic.Groups(model.books, model.states,
            { continent = model.facts.continent, hideDone = view.hideDone, collapsed = view.collapsed })
        local offset = self.list:GetScroll()
        self.list:Build(model, view, groups)
        self.list:SetScroll(offset)
    end

    UI.OnLooksChanged(function()
        if win:IsShown() then Redraw() end
    end)
    return win
end
