local _, ns = ...
local UI = ns.UI

local PAD = 16
local COLUMNS = 3
local COL_GAP = 16
local ACTION_SPACE = 8
local PAGE_TITLE_H = 28
local DIVIDER_ROOM = 9
local SIDE_W, LABEL_END, BAR_W = 160, 8, 2
local MARK_SECONDS = 3
local WHEEL_STEP, SCROLL_INSET, CLIP_PAD = 40, 6, 2

local WIDGET = { toggle = "Checkbox", select = "Dropdown", range = "Slider", execute = "Action",
    input = "Input", header = "Header", description = "Paragraph" }

local Win = { entries = {}, placed = {}, dividers = {}, renders = 0 }
ns.OptionsWindow = Win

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
    local off = false
    for _, p in ipairs(Win.placed) do
        local control = p.control
        p.widget:SetEnabled(not control.disabled())
        if control.kind == "header" then
            off = control.toggle ~= nil and not control.toggle.get()
        else
            p.widget:SetDim(off)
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

local function Opts(control)
    local opts = setmetatable({}, { __index = control })
    if control.set then opts.set = function(value) control.set(value); Changed() end end
    if control.run then opts.run = function() control.run(); Changed() end end
    if control.toggle then opts.toggle = Opts(control.toggle) end
    return opts
end

local function Acquire(control)
    local key = WIDGET[control.kind]
    local free = pool[key]
    local widget = free and table.remove(free)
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

local function RenderPage(page, keepScroll)
    local offset = keepScroll and Win.contentArea:GetScroll() or 0
    ReleaseAll()
    Win.title:SetText(page and page.title or "")
    local visible = {}
    for _, control in ipairs(page and page.controls or {}) do
        if WIDGET[control.kind] and not control.hidden() then visible[#visible + 1] = control end
    end
    local column = math.floor((Win.contentWidth - (COLUMNS - 1) * COL_GAP) / COLUMNS)
    local items = {}
    for i, control in ipairs(visible) do
        local widget = Acquire(control)
        local span = control.class and 1 or COLUMNS
        widget:SetWidth(column * span + COL_GAP * (span - 1))
        widget:Refresh()
        while span < COLUMNS and widget:LabelCut() do
            span = span + 1
            widget:SetWidth(column * span + COL_GAP * (span - 1))
            widget:Refresh()
        end
        items[i] = { span = span, class = control.class }
        Win.placed[i] = { widget = widget, control = control }
    end
    local rows = {}
    for i, cell in ipairs(ns.OptionsGrid(items, COLUMNS)) do
        local p = Win.placed[i]
        p.cell = cell
        local row = rows[cell.row] or { height = 0, flow = 0 }
        rows[cell.row] = row
        row.height = math.max(row.height, p.widget:Height())
        row.kind = row.kind or ns.OptionsModel.RowKind(p.control)
    end
    local bottom = ns.OptionsModel.Stack(rows, PAGE_TITLE_H)
    for _, p in ipairs(Win.placed) do
        local frame, cell = p.widget.frame, p.cell
        local row = rows[cell.row]
        local x = (cell.col - 1) * (column + COL_GAP)
        if p.control.class == "action" then
            x = row.flow
            row.flow = x + p.widget:Width() + ACTION_SPACE
        end
        p.top = row.top
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", Win.content, "TOPLEFT", CLIP_PAD + x, -row.top)
    end
    ApplyStates()
    local focused = Win.focus and FocusRow()
    Mark(focused)
    if focused and not keepScroll then offset = focused.cell.row > 1 and focused.top or 0 end
    Win.contentArea:SetContentHeight(math.max(1, bottom))
    Win.contentArea:SetScroll(offset)
    Win.renders = Win.renders + 1
end

local function PaintEntry(b)
    local selected = b.entry.id == Win.pageId
    UI.Style.SetColor(b.label, selected and "white" or "grey")
    b.label:SetAlpha(b.entry.gated and UI.DISABLED_ALPHA or 1)
    local r, g, bl = UI.Accent()
    b.bar:SetColorTexture(r, g, bl, 1)
    b.bar:SetShown(selected)
end

local entryButtons = {}

local function EntryTip(b)
    if b.hovered and UI.IsCut(b.label, b.labelWidth) then UI.ShowTooltip(b, b.entry.label) end
end

local function EntryButton(i)
    local b = entryButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, Win.sidebarContent)
    b.hover = UI.HoverWash(b)
    b.label = UI.Style.Text(b, "body", "grey")
    b.label:SetWordWrap(false)
    b.bar = b:CreateTexture(nil, "ARTWORK")
    b.bar:SetWidth(BAR_W)
    b.bar:SetPoint("TOPLEFT")
    b.bar:SetPoint("BOTTOMLEFT")
    b:SetScript("OnClick", function(self)
        Win.focus = nil
        Render(self.entry.id, false)
    end)
    b:SetScript("OnEnter", function(self)
        self.hovered = true
        EntryTip(self)
    end)
    b:SetScript("OnLeave", function(self)
        self.hovered = nil
        UI.HideTooltip()
    end)
    b:SetScript("OnHide", function(self)
        if self.hovered then UI.HideTooltip() end
        self.hovered = nil
    end)
    entryButtons[i] = b
    return b
end

local function Divider(i, y)
    local rule = Win.dividers[i]
    if not rule then
        rule = Win.sidebarContent:CreateTexture(nil, "ARTWORK")
        rule:SetHeight(1)
        Win.dividers[i] = rule
    end
    y = y + (DIVIDER_ROOM - 1) / 2
    UI.PaintRule(rule)
    rule:ClearAllPoints()
    rule:SetPoint("TOPLEFT", Win.sidebarContent, "TOPLEFT", 0, -y)
    rule:SetPoint("TOPRIGHT", Win.sidebarContent, "TOPRIGHT", 0, -y)
    rule:Show()
end

local function DividerBefore(entries, i)
    local id = entries[i].id
    if i == 1 then return false end
    return entries[i - 1].id == "general" or id == "profiles" or (id == "about" and entries[i - 1].id ~= "profiles")
end

local function RenderSidebar(entries)
    local L = UI.Layout
    local width, height = Win.sidebarContent:GetWidth(), L.HEADER_H
    local selectedY, y, rules = 0, 0, 0
    Win.entries = {}
    for i, entry in ipairs(entries) do
        local b = EntryButton(i)
        if DividerBefore(entries, i) then
            rules = rules + 1
            Divider(rules, y)
            y = y + DIVIDER_ROOM
        end
        Win.entries[i] = b
        b.entry = entry
        b.labelWidth = width - L.LABEL_X - LABEL_END
        b.label:SetText(entry.label)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", Win.sidebarContent, "TOPLEFT", 0, -y)
        b:SetSize(width, height)
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", b, "LEFT", L.LABEL_X, 0)
        b.label:SetWidth(b.labelWidth)
        PaintEntry(b)
        b:Show()
        if entry.id == Win.pageId then selectedY = y end
        y = y + height
    end
    for j = #entries + 1, #entryButtons do entryButtons[j]:Hide() end
    for j = rules + 1, #Win.dividers do Win.dividers[j]:Hide() end
    Win.sidebarArea:SetContentHeight(math.max(height, y))
    local shown = Win.sidebarArea:GetHeight()
    local offset = Win.sidebarArea:GetScroll()
    if selectedY < offset then offset = selectedY
    elseif shown > 0 and selectedY + height > offset + shown then offset = selectedY + height - shown end
    Win.sidebarArea:SetScroll(offset)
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
    RenderSidebar(entries)
    RenderPage(id and ns.OptionsModel.Page(root, id), keepScroll)
end

function Win.Build(host, width, height)
    local f = CreateFrame("Frame", nil, host)
    f:SetAllPoints(host)
    f:SetSize(width, height)
    f:SetScript("OnHide", function()
        dragging = nil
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
    title:SetPoint("TOPLEFT", content, "TOPLEFT", CLIP_PAD, 0)
    local mark = content:CreateTexture(nil, "BACKGROUND")
    mark:Hide()

    Win.frame, Win.sidebar, Win.scroll, Win.content, Win.title = f, sidebar, scroll, content, title
    Win.sidebarScroll, Win.sidebarContent = sidebarScroll, sidebarContent
    Win.sidebarArea, Win.contentArea, Win.divider, Win.mark = sidebarArea, contentArea, divider, mark
    Win.contentWidth = contentWidth
    UI.OnLooksChanged(function()
        UI.PaintRule(divider)
        for _, rule in ipairs(Win.dividers) do UI.PaintRule(rule) end
        for _, entry in ipairs(Win.entries) do PaintEntry(entry) end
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
    Render(page or lastPage, page == nil)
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
