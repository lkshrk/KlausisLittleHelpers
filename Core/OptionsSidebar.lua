local _, ns = ...
local UI = ns.UI

local DIVIDER_ROOM = 9
local LABEL_END, BAR_W = 8, 2

local S = {}
ns.OptionsSidebar = S

local entryButtons = {}

function S.PaintEntry(win, b)
    local selected = b.entry.id == win.pageId
    UI.Style.SetColor(b.label, selected and "white" or "grey")
    b.label:SetAlpha(b.entry.gated and UI.DISABLED_ALPHA or 1)
    local r, g, bl = UI.Accent()
    b.bar:SetColorTexture(r, g, bl, 1)
    b.bar:SetShown(selected)
end

local function EntryTip(b)
    if b.hovered and UI.IsCut(b.label, b.labelWidth) then UI.ShowTooltip(b, b.entry.label) end
end

local function EntryButton(win, i, pick)
    local b = entryButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, win.sidebarContent)
    b.hover = UI.HoverWash(b)
    b.label = UI.Style.Text(b, "body", "grey")
    b.label:SetWordWrap(false)
    b.bar = b:CreateTexture(nil, "ARTWORK")
    b.bar:SetWidth(BAR_W)
    b.bar:SetPoint("TOPLEFT")
    b.bar:SetPoint("BOTTOMLEFT")
    b:SetScript("OnClick", function(self) pick(self.entry.id) end)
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

local function Divider(win, i, y)
    local rule = win.dividers[i]
    if not rule then
        rule = win.sidebarContent:CreateTexture(nil, "ARTWORK")
        rule:SetHeight(1)
        win.dividers[i] = rule
    end
    y = y + (DIVIDER_ROOM - 1) / 2
    UI.PaintRule(rule)
    rule:ClearAllPoints()
    rule:SetPoint("TOPLEFT", win.sidebarContent, "TOPLEFT", 0, -y)
    rule:SetPoint("TOPRIGHT", win.sidebarContent, "TOPRIGHT", 0, -y)
    rule:Show()
end

local function DividerBefore(entries, i)
    local id = entries[i].id
    if i == 1 then return false end
    return entries[i - 1].id == "general" or id == "profiles" or (id == "about" and entries[i - 1].id ~= "profiles")
end

function S.Render(win, entries, pick)
    local L = UI.Layout
    local width, height = win.sidebarContent:GetWidth(), L.HEADER_H
    local selectedY, y, rules = 0, 0, 0
    win.entries = {}
    for i, entry in ipairs(entries) do
        local b = EntryButton(win, i, pick)
        if DividerBefore(entries, i) then
            rules = rules + 1
            Divider(win, rules, y)
            y = y + DIVIDER_ROOM
        end
        win.entries[i] = b
        b.entry = entry
        b.labelWidth = width - L.LABEL_X - LABEL_END
        b.label:SetText(entry.label)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", win.sidebarContent, "TOPLEFT", 0, -y)
        b:SetSize(width, height)
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", b, "LEFT", L.LABEL_X, 0)
        b.label:SetWidth(b.labelWidth)
        S.PaintEntry(win, b)
        b:Show()
        if entry.id == win.pageId then selectedY = y end
        y = y + height
    end
    for j = #entries + 1, #entryButtons do entryButtons[j]:Hide() end
    for j = rules + 1, #win.dividers do win.dividers[j]:Hide() end
    win.sidebarArea:SetContentHeight(math.max(height, y))
    local shown = win.sidebarArea:GetHeight()
    local offset = win.sidebarArea:GetScroll()
    if selectedY < offset then offset = selectedY
    elseif shown > 0 and selectedY + height > offset + shown then offset = selectedY + height - shown end
    win.sidebarArea:SetScroll(offset)
end
