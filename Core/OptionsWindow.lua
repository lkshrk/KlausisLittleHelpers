local _, ns = ...
local UI = ns.UI

local PAD = 16
local COLUMNS = 3
local COL_GAP = 16
local ROW_GAP = 10
local PAGE_TITLE_H = 28
local ENTRY_H = 22
local ENTRY_GAP = 2
local TAB_PAD = 12
local TAB_MAX_H = 74
local WHEEL_STEP = 40
local SCROLL_INSET = 6
local CLIP_PAD = 2

local WIDGET = { toggle = "Checkbox", select = "Dropdown", range = "Slider", execute = "Button",
    input = "Input", header = "Header", description = "Text" }

local Win = { entries = {}, placed = {}, renders = 0 }
ns.OptionsWindow = Win

local pool = {}
local lastPage, dragging, pendingRebuild, timerQueued

function ns.OptionsGrid(spans, columns)
    local cells, row, col = {}, 1, 1
    for i, span in ipairs(spans) do
        span = math.max(1, math.min(span, columns))
        if col + span - 1 > columns then
            row, col = row + 1, 1
        end
        cells[i] = { row = row, col = col, span = span }
        col = col + span
    end
    return cells
end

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

local function RefreshInPlace()
    for _, p in ipairs(Win.placed) do
        if not p.widget:HasFocus() then p.widget:Refresh() end
        p.widget:SetEnabled(not p.control.disabled())
    end
end

local function Changed()
    if not Shown() then return end
    RefreshInPlace()
    ScheduleRebuild()
end

function ns.NotifyOptionsChanged()
    Changed()
end

local function PoolKey(control)
    local name = WIDGET[control.kind]
    if name == "Text" then return name .. ":" .. tostring(control.fontSize) end
    if name == "Header" and control.desc then return name .. ":desc" end
    return name
end

local function Opts(control)
    local opts = setmetatable({}, { __index = control })
    if control.set then opts.set = function(value) control.set(value); Changed() end end
    if control.run then opts.run = function() control.run(); Changed() end end
    return opts
end

local function Acquire(control)
    local key = PoolKey(control)
    local free = pool[key]
    local widget = free and table.remove(free)
    local opts = Opts(control)
    if widget then
        widget.opts = opts
        widget.frame:Show()
        return widget
    end
    widget = ns.Widgets[WIDGET[control.kind]](Win.content, opts)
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

local function RenderPage(page, keepScroll)
    local offset = keepScroll and Win.contentArea:GetScroll() or 0
    ReleaseAll()
    Win.title:SetText(page and page.title or "")
    Win.title:SetTextColor(UI.Accent())
    local visible = {}
    for _, control in ipairs(page and page.controls or {}) do
        if WIDGET[control.kind] and not control.hidden() then visible[#visible + 1] = control end
    end
    local spans = {}
    for i, control in ipairs(visible) do
        spans[i] = (control.kind == "header" or control.kind == "description") and COLUMNS or 1
    end
    local column = math.floor((Win.contentWidth - (COLUMNS - 1) * COL_GAP) / COLUMNS)
    local rowHeights = {}
    for i, cell in ipairs(ns.OptionsGrid(spans, COLUMNS)) do
        local control = visible[i]
        local widget = Acquire(control)
        widget:SetWidth(column * cell.span + COL_GAP * (cell.span - 1))
        widget:Refresh()
        widget:SetEnabled(not control.disabled())
        rowHeights[cell.row] = math.max(rowHeights[cell.row] or 0, widget:Height())
        Win.placed[i] = { widget = widget, control = control, cell = cell }
    end
    local tops, y = {}, PAGE_TITLE_H
    for row, height in ipairs(rowHeights) do
        tops[row] = y
        y = y + height + ROW_GAP
    end
    for _, p in ipairs(Win.placed) do
        local frame, cell = p.widget.frame, p.cell
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", Win.content, "TOPLEFT", CLIP_PAD + (cell.col - 1) * (column + COL_GAP), -tops[cell.row])
    end
    Win.contentArea:SetContentHeight(math.max(1, y))
    Win.contentArea:SetScroll(offset)
    Win.renders = Win.renders + 1
end

local function PaintEntry(b)
    local selected = b.entry.id == Win.pageId
    local text = selected and UI.Palette.text or UI.Palette.text2
    b.label:SetTextColor(unpack(text))
    local r, g, bl = UI.Accent()
    b.bg:SetColorTexture(r, g, bl, selected and UI.SELECTED_ALPHA or 0)
    b.rule:SetColorTexture(r, g, bl, 1)
    b.rule:SetShown(selected)
end

local entryButtons = {}

local function EntryButton(i)
    local b = entryButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, Win.sidebarContent)
    b:SetHeight(ENTRY_H)
    b.bg = UI.Solid(b, "BACKGROUND", 0, 0, 0, 0)
    b.bg:SetAllPoints()
    b.hover = UI.HoverWash(b)
    b.hover:SetAllPoints()
    b.label = UI.Font(b, 12)
    b.label:SetJustifyH("LEFT")
    b.label:SetWordWrap(false)
    b.rule = b:CreateTexture(nil, "ARTWORK")
    b.rule:SetHeight(2)
    b.rule:SetPoint("BOTTOMLEFT")
    b.rule:SetPoint("BOTTOMRIGHT")
    b:SetScript("OnClick", function(self)
        if self.entry.heading then return end
        Render(self.entry.id, false)
    end)
    entryButtons[i] = b
    return b
end

local function RenderTabs(entries)
    local x, y, i = 0, 0, 0
    local width = Win.sidebarContent:GetWidth()
    Win.entries = {}
    for _, entry in ipairs(entries) do
        if not entry.heading then
            i = i + 1
            local b = EntryButton(i)
            Win.entries[i] = b
            b.entry = entry
            b.label:SetText(entry.label)
            local w = math.min(width, math.max(80, math.ceil(UI.TextWidth(b.label)) + 2 * TAB_PAD))
            if x > 0 and x + w > width then x, y = 0, y + ENTRY_H + ENTRY_GAP end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", Win.sidebarContent, "TOPLEFT", x, -y)
            b:SetSize(w, ENTRY_H)
            b.label:ClearAllPoints()
            b.label:SetPoint("LEFT", b, "LEFT", TAB_PAD, 0)
            b.label:SetPoint("RIGHT", b, "RIGHT", -TAB_PAD, 0)
            PaintEntry(b)
            b:Show()
            if entry.id == Win.pageId then Win.selectedTabY = y end
            x = x + w + ENTRY_GAP
        end
    end
    for j = i + 1, #entryButtons do entryButtons[j]:Hide() end
    local height = math.max(ENTRY_H, y + ENTRY_H)
    local shown = math.min(height, TAB_MAX_H)
    Win.sidebar:SetHeight(shown)
    Win.sidebarArea:SetHeight(shown)
    Win.sidebarArea:SetContentHeight(height)
    local offset = Win.sidebarArea:GetScroll()
    local selectedY = Win.selectedTabY or 0
    if selectedY < offset then offset = selectedY
    elseif selectedY + ENTRY_H > offset + shown then offset = selectedY + ENTRY_H - shown end
    Win.sidebarArea:SetScroll(offset)
    Win.contentArea:ClearAllPoints()
    Win.contentArea:SetPoint("TOPLEFT", Win.frame, "TOPLEFT", PAD, -PAD - shown - ROW_GAP)
    Win.contentArea:SetPoint("BOTTOMRIGHT", Win.frame, "BOTTOMRIGHT", -PAD, PAD)
end

local function PickPage(entries, id)
    local first
    for _, entry in ipairs(entries) do
        if not entry.heading then
            if entry.id == id then return id end
            first = first or entry.id
        end
    end
    return first
end

local function SettingsEntries(root)
    local entries, heading = {}, nil
    for _, entry in ipairs(ns.OptionsModel.Entries(root)) do
        if entry.heading then
            heading = entry
        elseif entry.id ~= "general" then
            local page = ns.OptionsModel.Page(root, entry.id)
            local useful = entry.id == "profiles"
            for _, control in ipairs(page and page.controls or {}) do
                if WIDGET[control.kind] and control.kind ~= "header"
                    and control.kind ~= "description" and not control.hidden() then
                    useful = true
                    break
                end
            end
            if useful then
                if heading then entries[#entries + 1], heading = heading, nil end
                entries[#entries + 1] = entry
            end
        end
    end
    return entries
end

Render = function(id, keepScroll)
    local root = ns.OptionsRoot()
    local entries = SettingsEntries(root)
    id = PickPage(entries, id)
    pendingRebuild = nil
    Win.pageId, lastPage = id, id
    RenderTabs(entries)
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
    sidebar:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -PAD)
    sidebar:SetWidth(width - PAD * 2)
    local sidebarArea = UI.ScrollArea(sidebar, { gutter = SCROLL_INSET, step = WHEEL_STEP })
    sidebarArea:SetPoint("TOPLEFT")
    sidebarArea:SetPoint("BOTTOMRIGHT")
    local sidebarScroll, sidebarContent = sidebarArea.scroll, sidebarArea.content
    sidebarContent:SetWidth(width - 2 * PAD - SCROLL_INSET)
    local contentArea = UI.ScrollArea(f, { gutter = SCROLL_INSET, step = WHEEL_STEP })
    contentArea:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -PAD - TAB_MAX_H - ROW_GAP)
    contentArea:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, PAD)
    local scroll, content = contentArea.scroll, contentArea.content
    for _, pane in ipairs({ sidebarArea, contentArea }) do
        local wheel = pane.scroll:GetScript("OnMouseWheel")
        pane.scroll:SetScript("OnMouseWheel", function(frame, delta)
            UI.CloseMenus()
            wheel(frame, delta)
        end)
    end
    local contentWidth = width - PAD * 2 - SCROLL_INSET - CLIP_PAD * 2
    content:SetWidth(contentWidth + CLIP_PAD * 2)
    local title = UI.Font(content, 16)
    title:SetPoint("TOPLEFT", content, "TOPLEFT", CLIP_PAD, 0)

    Win.frame, Win.sidebar, Win.scroll, Win.content, Win.title = f, sidebar, scroll, content, title
    Win.sidebarScroll, Win.sidebarContent = sidebarScroll, sidebarContent
    Win.sidebarArea, Win.contentArea = sidebarArea, contentArea
    Win.contentWidth = contentWidth
    UI.OnLooksChanged(function()
        title:SetTextColor(UI.Accent())
        for _, entry in ipairs(Win.entries) do PaintEntry(entry) end
        if Win.pageId and Shown() then ScheduleRebuild() end
    end)
    UI.OnMenuClosed(Resume)
    return f
end

function Win.Show(_, target)
    Render(target and type(target.page) == "string" and target.page or lastPage, false)
end

function ns.OpenOptions(pageId)
    if ns.Hub then ns.Hub.Open("settings", { page = pageId }) end
end

function ns.CloseOptions()
    if ns.Hub and ns.Hub.Current() == "settings" then ns.Hub.Toggle("settings") end
    local panel = _G.SettingsPanel
    if panel and panel:IsShown() then
        if panel.Close then panel:Close(true) elseif _G.HideUIPanel then _G.HideUIPanel(panel) else panel:Hide() end
    end
end
