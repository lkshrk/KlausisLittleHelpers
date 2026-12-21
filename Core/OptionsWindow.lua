local _, ns = ...
local UI = ns.UI

local PAD = 16
local PAGE_TITLE_H = 28
local SIDE_W = 160
local MARK_SECONDS = 3
local WHEEL_STEP, SCROLL_INSET, CLIP_PAD = 40, 6, 2

local WIDGET = { toggle = "Checkbox", select = "Dropdown", range = "Slider", execute = "Action",
    input = "Input", list = "List", header = "Header", description = "Paragraph" }

local GRID = { toggle = true, action = true }

local Win = { entries = {}, placed = {}, dividers = {}, renders = 0 }
ns.OptionsWindow = Win
Win.PAGE_TITLE_H = PAGE_TITLE_H

local pool = {}
local lastPage, dragging, pendingRebuild, timerQueued
local focusSerial = 0

local function Shown()
    return Win.frame ~= nil and Win.frame:IsShown()
end

local Render

local function Busy()
    if dragging or UI.IsMenuOpen() then return true end
    for _, p in ipairs(Win.placed) do
        if p.widget:HasFocus() then return true end
    end
    return false
end

local function Flush()
    timerQueued = nil
    if not pendingRebuild or Busy() then return end
    pendingRebuild = nil
    if Shown() then Render(Win.pageId, true) end
end

local function ScheduleRebuild()
    pendingRebuild = true
    if timerQueued or Busy() then return end
    timerQueued = true
    if _G.C_Timer and _G.C_Timer.After then _G.C_Timer.After(0, Flush) else Flush() end
end

local function Resume()
    if pendingRebuild then ScheduleRebuild() end
end

local function ApplyStates()
    local off, owner = false, nil
    for _, p in ipairs(Win.placed) do
        local control = p.control
        p.widget:SetEnabled(not control.disabled())
        if control.kind == "header" and control.feature then
            off, owner = false, control.label
        elseif control.switch then
            p.widget:SetDim(false)
            off = not control.get()
            owner = owner or Win.title:GetText()
        else
            p.widget:SetDim(off, off and owner and ("Switch on " .. owner .. " first.") or nil)
        end
    end
end

local function RefreshInPlace()
    for _, p in ipairs(Win.placed) do
        if not p.widget:HasFocus() then p.widget:Refresh() end
    end
    ApplyStates()
end

local function Changed()
    if not Shown() then return end
    RefreshInPlace()
    ScheduleRebuild()
end

ns.NotifyOptionsChanged = Changed

function Win.DropPending()
    for _, p in ipairs(Win.placed) do
        if p.widget.editBox then p.widget.editBox:ClearFocus() end
    end
    ns.Widgets.Kit.Pending = {}
end

local function Notify(f)
    return function(...)
        local done = f(...)
        if done then Changed() end
        return done
    end
end

local function Opts(control)
    local opts = setmetatable({}, { __index = control })
    if control.set then opts.set = function(value) control.set(value); Changed() end end
    if control.run then opts.run = function() control.run(); Changed() end end
    if control.add then
        opts.add, opts.remove = Notify(control.add), Notify(control.remove)
        if control.setMode then opts.setMode = Notify(control.setMode) end
    end
    return opts
end

local function Acquire(control)
    local key = WIDGET[control.kind]
    local free = pool[key] or {}
    local at = #free
    for i, w in ipairs(free) do
        if w.opts.id == control.id then at = i end
    end
    local widget = free[at] and table.remove(free, at)
    local opts = Opts(control)
    if widget then
        widget.opts = opts
        widget.frame:Show()
        return widget
    end
    widget = ns.Widgets[key](Win.content, opts)
    widget.poolKey = key
    if widget.slider then
        widget.slider:HookScript("OnMouseDown", function() dragging = widget end)
        widget.slider:HookScript("OnMouseUp", function()
            dragging = nil
            Resume()
        end)
    end
    if widget.editBox then widget.editBox:HookScript("OnEditFocusLost", Resume) end
    return widget
end

local function ReleaseAll()
    UI.CloseMenus()
    for _, p in ipairs(Win.placed) do
        p.widget.frame:Hide()
        local key = p.widget.poolKey
        pool[key] = pool[key] or {}
        table.insert(pool[key], p.widget)
    end
    Win.placed = {}
end

local function FocusRow()
    for _, p in ipairs(Win.placed) do
        local key = p.control.key
        if p.control.kind == "header" and (key == Win.focus or key == Win.focus .. "_header") then return p end
    end
end

local function Mark(p)
    Win.mark:ClearAllPoints()
    Win.mark:SetShown(p ~= nil)
    if p then Win.mark:SetAllPoints(p.widget.frame) end
end

local function CellX(col, cell)
    local L = UI.Layout
    return L.LABEL_X + (col - 1) * (cell + L.GROUP_GAP)
end

local function Indent(control)
    return control.kind == "description" and UI.Layout.LABEL_X or 0
end

local function Wide(widget)
    return widget.label ~= nil and UI.IsCut(widget.label)
end

local function Measure(visible)
    local K, width = ns.Widgets.Kit, Win.contentWidth
    local items = {}
    for i, control in ipairs(visible) do
        local widget = Acquire(control)
        local grid = GRID[control.class]
        widget:Layout(grid and K.CellWidth(width, 3) or width - Indent(control))
        widget:Refresh()
        items[i] = { class = control.class, alone = control.switch, wide = grid and Wide(widget) }
        Win.placed[i] = { widget = widget, control = control }
    end
    return items
end

local function Place(p, row)
    local x = Indent(p.control)
    if GRID[p.control.class] then
        local cell = ns.Widgets.Kit.CellWidth(Win.contentWidth, p.cell.columns == 2 and 2 or 3)
        x = CellX(p.cell.col, cell)
    end
    p.top = row.top
    p.widget.frame:ClearAllPoints()
    p.widget.frame:SetPoint("TOPLEFT", Win.content, "TOPLEFT", CLIP_PAD + x, -row.top)
end

local function RenderPage(page, keepScroll)
    local offset = keepScroll and Win.contentArea:GetScroll() or 0
    ReleaseAll()
    Win.title:SetText(page and page.title or "")
    local visible = {}
    for _, control in ipairs(page and page.controls or {}) do
        if WIDGET[control.kind] and not control.hidden() then visible[#visible + 1] = control end
    end
    local rows = {}
    for i, cell in ipairs(ns.OptionsGrid(Measure(visible))) do
        local p = Win.placed[i]
        p.cell = cell
        if cell.columns == 2 then
            p.widget:Layout(ns.Widgets.Kit.CellWidth(Win.contentWidth, 2))
            p.widget:Refresh()
        end
        local row = rows[cell.row] or { height = 0 }
        rows[cell.row] = row
        row.height = math.max(row.height, p.widget:Height())
        row.kind = row.kind or ns.OptionsModel.RowKind(p.control)
    end
    local bottom = ns.OptionsModel.Stack(rows, PAGE_TITLE_H)
    for _, p in ipairs(Win.placed) do Place(p, rows[p.cell.row]) end
    ApplyStates()
    local focused = Win.focus and FocusRow()
    Mark(focused)
    if focused and not keepScroll then offset = focused.cell.row > 1 and focused.top or 0 end
    Win.contentArea:SetContentHeight(math.max(1, bottom))
    Win.contentArea:SetScroll(offset)
    Win.renders = Win.renders + 1
end

local function Pick(id)
    Win.focus = nil
    Render(id, false)
end

local function PickPage(entries, id)
    for _, entry in ipairs(entries) do
        if entry.id == id then return id end
    end
    return entries[1] and entries[1].id
end

Render = function(id, keepScroll)
    local root = ns.OptionsRoot()
    local entries = ns.OptionsModel.Entries(root)
    id = PickPage(entries, id)
    pendingRebuild = nil
    Win.pageId, lastPage = id, id
    ns.OptionsSidebar.Render(Win, entries, Pick)
    RenderPage(id and ns.OptionsModel.Page(root, id), keepScroll)
end

function Win.Build(host, width, height)
    local f = CreateFrame("Frame", nil, host)
    f:SetAllPoints(host)
    f:SetSize(width, height)
    f:SetScript("OnHide", function()
        Win.hidden = true
        dragging = nil
        ns.Widgets.Kit.Pending = {}
        UI.CloseMenus()
    end)

    local sidebar = CreateFrame("Frame", nil, f)
    sidebar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -PAD)
    sidebar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, PAD)
    sidebar:SetWidth(SIDE_W)
    local sidebarArea = UI.ScrollArea(sidebar, { gutter = SCROLL_INSET, step = WHEEL_STEP })
    sidebarArea:SetPoint("TOPLEFT")
    sidebarArea:SetPoint("BOTTOMRIGHT")
    local sidebarScroll, sidebarContent = sidebarArea.scroll, sidebarArea.content
    sidebarContent:SetWidth(SIDE_W - SCROLL_INSET)
    local divider = f:CreateTexture(nil, "ARTWORK")
    divider:SetWidth(1)
    divider:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 0, 0)
    divider:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMRIGHT", 0, 0)
    UI.PaintRule(divider)
    local contentArea = UI.ScrollArea(f, { gutter = SCROLL_INSET, step = WHEEL_STEP })
    contentArea:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE_W + PAD, -PAD)
    contentArea:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, PAD)
    local scroll, content = contentArea.scroll, contentArea.content
    for _, pane in ipairs({ sidebarArea, contentArea }) do
        local wheel = pane.scroll:GetScript("OnMouseWheel")
        pane.scroll:SetScript("OnMouseWheel", function(frame, delta)
            UI.CloseMenus()
            wheel(frame, delta)
        end)
    end
    local contentWidth = width - SIDE_W - PAD * 2 - SCROLL_INSET - CLIP_PAD * 2
    content:SetWidth(contentWidth + CLIP_PAD * 2)
    local title = UI.Style.Text(content, "heading", "gold")
    title:SetPoint("TOPLEFT", content, "TOPLEFT", CLIP_PAD + UI.Layout.LABEL_X, 0)
    local mark = content:CreateTexture(nil, "BACKGROUND")
    mark:Hide()

    Win.frame, Win.sidebar, Win.scroll, Win.content, Win.title = f, sidebar, scroll, content, title
    Win.sidebarScroll, Win.sidebarContent = sidebarScroll, sidebarContent
    Win.sidebarArea, Win.contentArea, Win.divider, Win.mark = sidebarArea, contentArea, divider, mark
    Win.contentWidth = contentWidth
    UI.OnLooksChanged(function()
        UI.PaintRule(divider)
        for _, rule in ipairs(Win.dividers) do UI.PaintRule(rule) end
        for _, entry in ipairs(Win.entries) do ns.OptionsSidebar.PaintEntry(Win, entry) end
        if Win.pageId and Shown() then ScheduleRebuild() end
    end)
    UI.OnMenuClosed(Resume)
    return f
end

local function Focus(key)
    focusSerial = focusSerial + 1
    Win.focus = key
    if not key then return end
    local serial = focusSerial
    local r, g, b = UI.Accent()
    Win.mark:SetColorTexture(r, g, b, UI.SELECTED_ALPHA)
    if not (_G.C_Timer and _G.C_Timer.After) then return end
    _G.C_Timer.After(MARK_SECONDS, function()
        if serial ~= focusSerial then return end
        Win.focus = nil
        Win.mark:Hide()
    end)
end

function Win.Show(_, target)
    local page = target and type(target.page) == "string" and target.page or nil
    if page then Focus(type(target.feature) == "string" and target.feature or nil) end
    local reopen = page == nil and Win.hidden
    if reopen then
        focusSerial = focusSerial + 1
        Win.focus = nil
    end
    Win.hidden = false
    Render(page or lastPage, page == nil and not reopen)
    if Win.focus and not (_G.C_Timer and _G.C_Timer.After) then Win.focus = nil end
end

function ns.OpenOptions(pageId, featureKey)
    if ns.Hub then ns.Hub.Open("settings", { page = pageId, feature = featureKey }) end
end

function ns.CloseOptions()
    if ns.Hub and ns.Hub.Current() == "settings" then ns.Hub.Toggle("settings") end
    local panel = _G.SettingsPanel
    if panel and panel:IsShown() then
        if panel.Close then panel:Close(true) elseif _G.HideUIPanel then _G.HideUIPanel(panel) else panel:Hide() end
    end
end
