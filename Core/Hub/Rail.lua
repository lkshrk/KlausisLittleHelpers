local _, ns = ...
local UI = ns.UI

local TITLE_X, ICON_X, ICON_SIZE, DONE_SIZE = 32, 18, 16, 12
local ENTRY_H, MAX_RUNNING = 36, 2

local function Paint(line)
    local lit = line.current or line.hover
    line.hl:SetShown(lit and true or false)
    if line.bar then
        line.bar:SetShown(line.current and true or false)
        if line.current then line.bar:SetColorTexture(UI.Accent()) end
    end
    if not lit then return end
    if line.current then
        local r, g, b = UI.Accent()
        line.hl:SetColorTexture(r, g, b, UI.SELECTED_ALPHA)
    else
        line.hl:SetColorTexture(1, 1, 1, UI.HOVER_ALPHA)
    end
end

local function Retire(line)
    if GameTooltip:IsOwned(line) then UI.HideTooltip() end
end

local function NewLine(rail, titleX, height)
    local line = CreateFrame("Button", nil, rail)
    line:SetSize(rail.lineWidth, height or UI.Layout.HEADER_H)
    line.hl = UI.HoverWash(line, { manual = true })
    line.title = UI.Style.Text(line, "body")
    line.title:SetWordWrap(false)
    line.title:SetPoint("LEFT", line, "LEFT", titleX, 0)
    line.text = line.title
    line:SetScript("OnEnter", function(self)
        self.hover = true
        Paint(self)
        if UI.IsCut(self.title) then UI.ShowTooltip(self, self.title:GetText()) end
    end)
    line:SetScript("OnLeave", function(self)
        self.hover = false
        Paint(self)
        Retire(self)
    end)
    line:SetScript("OnHide", Retire)
    return line
end

local function Label(rail, text)
    local fs = UI.Style.Text(rail, "small", "grey")
    fs:SetText(text)
    return fs
end

local function SectionLine(rail, handlers)
    local line = NewLine(rail, TITLE_X)
    line.count = UI.Style.Text(line, "small", "grey")
    line.count:SetJustifyH("RIGHT")
    line.count:SetPoint("RIGHT", line, "RIGHT", -UI.Layout.LABEL_X, 0)
    line.doneIcon = line:CreateTexture(nil, "ARTWORK")
    line.doneIcon:SetPoint("RIGHT", line, "RIGHT", -UI.Layout.LABEL_X, 0)
    line.doneIcon:Hide()
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetPoint("CENTER", line, "LEFT", ICON_X, 0)
    line.bar = line:CreateTexture(nil, "OVERLAY")
    line.bar:SetWidth(2)
    line.bar:SetPoint("TOPLEFT", line, "TOPLEFT", 0, 0)
    line.bar:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", 0, 0)
    line.bar:Hide()
    line:SetScript("OnClick", function(self) handlers.onSelect(self.id) end)
    return line
end

local function PaintEntryIcon(icon, entry)
    icon:SetVertexColor(1, 1, 1)
    icon.klhTinted = nil
    icon:SetDesaturated(false)
    icon:SetRotation(0)
    icon.klhRotated = nil
    icon:SetTexCoord(0, 1, 0, 1)
    icon.iconName = nil
    if entry.icon and UI.Textures.Apply(icon, entry.icon) then
        icon:SetSize(UI.Textures.DrawDims(entry.icon, ICON_SIZE))
        icon.iconName = entry.icon
        icon:Show()
    elseif entry.iconFile then
        icon:SetTexture(entry.iconFile)
        UI.Textures.CropIcon(icon)
        icon:SetSize(ICON_SIZE, ICON_SIZE)
        icon:Show()
    else
        icon:Hide()
    end
end

local EntryTip

local function SetEntry(line, entry)
    Retire(line)
    line.entry, line.hover = entry, line:IsMouseOver()
    local detail = entry.detail
    line.text:ClearAllPoints()
    if detail then
        line.text:SetPoint("TOPLEFT", line, "TOPLEFT", TITLE_X, -4)
    else
        line.text:SetPoint("LEFT", line, "LEFT", TITLE_X, 0)
    end
    local room = line:GetWidth() - TITLE_X - UI.Layout.LABEL_X
    line.text:SetText(entry.text)
    line.text:SetWidth(room)
    line.detail:SetText(detail or "")
    line.detail:SetWidth(room)
    line.detail:SetShown(detail ~= nil)
    PaintEntryIcon(line.icon, entry)
    Paint(line)
    if line.hover then EntryTip(line) end
end

function EntryTip(line)
    local lines = { { left = line.entry.text, gold = true } }
    if line.entry.detail then lines[2] = { left = line.entry.detail } end
    UI.ShowLinesTooltip(line, lines)
end

local function RunningLine(rail, handlers)
    local line = NewLine(rail, TITLE_X, ENTRY_H)
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetPoint("CENTER", line, "LEFT", ICON_X, 0)
    line.text:SetJustifyH("LEFT")
    line.detail = UI.Style.Text(line, "small", "grey")
    line.detail:SetWordWrap(false)
    line.detail:SetJustifyH("LEFT")
    line.detail:SetPoint("TOPLEFT", line, "TOPLEFT", TITLE_X, -20)
    line.SetEntry = SetEntry
    line:SetScript("OnEnter", function(self)
        self.hover = true
        Paint(self)
        EntryTip(self)
    end)
    local function Unhover(self)
        self.hover = false
        Paint(self)
        Retire(self)
    end
    line:SetScript("OnLeave", Unhover)
    line:SetScript("OnHide", Unhover)
    line:SetScript("OnClick", function(self) handlers.onRunning(self.entry) end)
    return line
end

local function MoreTip(slot)
    local lines = { { left = "Active", gold = true } }
    for _, entry in ipairs(slot.hidden) do lines[#lines + 1] = { left = entry.text } end
    UI.ShowLinesTooltip(slot, lines)
end

local function MoreSlot(rail, handlers)
    local slot = CreateFrame("Button", nil, rail)
    slot.isMore, slot.hidden = true, {}
    slot:SetSize(rail.lineWidth, UI.Layout.HEADER_H)
    slot:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 0, UI.Layout.BOTTOM)
    slot.hl = UI.HoverWash(slot, { manual = true })
    slot:SetScript("OnEnter", function(self)
        self.hover = true
        self.hl:Show()
        MoreTip(self)
    end)
    local function Unhover(self)
        self.hover = false
        self.hl:Hide()
        Retire(self)
    end
    slot:SetScript("OnLeave", Unhover)
    slot:SetScript("OnHide", Unhover)
    slot:SetScript("OnClick", function() if handlers.onMore then handlers.onMore() end end)
    slot:Hide()
    return slot
end

local function Pooled(pool, i, make)
    pool[i] = pool[i] or make()
    return pool[i]
end

local function HideFrom(pool, from)
    for i = from, #pool do pool[i]:Hide() end
end

local function SetSection(line, section, current, count)
    local L = UI.Layout
    Retire(line)
    line.id, line.current = section.id, section.id == current
    line.hover = line:IsMouseOver()
    line.title:SetText(section.title)
    local room = line:GetWidth() - TITLE_X - L.LABEL_X
    if section.icon and UI.Textures.Apply(line.icon, section.icon) then
        line.icon:SetSize(UI.Textures.DrawDims(section.icon, ICON_SIZE))
        line.icon.iconName = section.icon
        line.icon:Show()
    else
        line.icon.iconName = nil
        line.icon:Hide()
    end
    line.doneIcon:Hide()
    line.count:SetText("")
    line.count:Hide()
    local text = count and count.text
    if text and text ~= "" then
        if count.style == "done" then
            local w, h = UI.Textures.ApplyDone(line.doneIcon, DONE_SIZE)
            line.doneIcon:SetSize(w, h)
            line.doneIcon:Show()
            room = room - w - L.ROW_GAP
        else
            line.count:SetText(text)
            line.count:SetTextColor(UI.Style.Color(ns.HubContract.CountColor(count.style)))
            line.count:SetWidth(UI.TextWidth(line.count))
            line.count:Show()
            room = room - line.count:GetWidth() - L.ROW_GAP
        end
    end
    line.title:SetWidth(math.max(0, room))
    Paint(line)
    if line.hover and UI.IsCut(line.title) then UI.ShowTooltip(line, line.title:GetText()) end
end

local function Layout(rail, sections, current, counts)
    local L = UI.Layout
    local y, linesUsed, fixed = L.PAD, 0, nil
    for _, s in ipairs(sections) do
        linesUsed = linesUsed + 1
        local line = Pooled(rail.lines, linesUsed, function() return SectionLine(rail, rail.handlers) end)
        line:ClearAllPoints()
        if s.id == "settings" then
            line:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 0, L.BOTTOM)
            fixed = line
        else
            line:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, -y)
            y = y + L.HEADER_H
        end
        SetSection(line, s, current, counts and counts[s.id])
        line:Show()
    end
    HideFrom(rail.labels, 1)
    HideFrom(rail.lines, linesUsed + 1)
    rail.bottomInset = L.BOTTOM + (fixed and L.HEADER_H + L.GROUP_GAP or 0)
    return y
end

local function LayoutRunning(rail, running, top)
    local L = UI.Layout
    local heading = rail.runHeading
    heading:SetText("Active")
    local room = rail:GetHeight() - top - L.GROUP_GAP - rail.bottomInset - heading:GetStringHeight() - L.ROW_GAP
    local shown, more = #running, 0
    if shown > math.min(MAX_RUNNING, math.floor(room / ENTRY_H)) then
        shown = math.min(MAX_RUNNING, math.max(0, math.floor((room - L.HEADER_H) / ENTRY_H)))
        more = #running - shown
        if room < L.HEADER_H then shown, more = 0, 0 end
    end
    local slot = more > 0 and L.HEADER_H or 0
    for i = 1, shown do
        local line = Pooled(rail.runLines, i, function() return RunningLine(rail, rail.handlers) end)
        line:ClearAllPoints()
        line:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 0, rail.bottomInset + slot + (shown - i) * ENTRY_H)
        line:SetEntry(running[i])
        line:Show()
    end
    HideFrom(rail.runLines, shown + 1)
    rail.more:SetText(more > 0 and ("+" .. more .. " more") or "")
    rail.more:ClearAllPoints()
    rail.more:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", L.LABEL_X, rail.bottomInset + (L.HEADER_H - rail.more:GetStringHeight()) / 2)
    rail.more:SetShown(more > 0)
    local slotFrame = rail.moreSlot
    slotFrame:ClearAllPoints()
    slotFrame:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 0, rail.bottomInset)
    Retire(slotFrame)
    slotFrame.hidden = { unpack(running, shown + 1) }
    slotFrame:SetShown(more > 0)
    slotFrame.hover = more > 0 and slotFrame:IsMouseOver()
    slotFrame.hl:SetShown(slotFrame.hover)
    if slotFrame.hover then MoreTip(slotFrame) end
    heading:ClearAllPoints()
    heading:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", L.LABEL_X, rail.bottomInset + slot + shown * ENTRY_H + L.ROW_GAP)
    heading:SetShown(shown + more > 0)
end

local function Repaint(rail)
    UI.PaintRule(rail.rule)
    for _, line in ipairs(rail.lines) do
        local name = line.icon.iconName
        if name and UI.Textures.Apply(line.icon, name) then
            line.icon:SetSize(UI.Textures.DrawDims(name, ICON_SIZE))
        end
        if line.doneIcon:IsShown() then
            local w, h = UI.Textures.ApplyDone(line.doneIcon, DONE_SIZE)
            line.doneIcon:SetSize(w, h)
        end
    end
    for _, line in ipairs(rail.runLines) do
        if line:IsShown() and line.icon.iconName then PaintEntryIcon(line.icon, line.entry) end
    end
    for _, pool in ipairs({ rail.lines, rail.runLines }) do
        for _, line in ipairs(pool) do Paint(line) end
    end
end

function ns.Hub.UI.Rail(parent, handlers)
    local rail = CreateFrame("Frame", nil, parent)
    rail:SetSize(parent:GetWidth(), parent:GetHeight())
    rail:SetAllPoints(parent)
    rail.handlers = handlers
    rail.lineWidth = parent:GetWidth() - 1
    rail.labels, rail.lines, rail.runLines = {}, {}, {}
    rail.runHeading = Label(rail, "Active")
    rail.runHeading:Hide()
    rail.moreSlot = MoreSlot(rail, handlers)
    rail.more = Label(rail, "")
    rail.more:Hide()
    rail.rule = rail:CreateTexture(nil, "ARTWORK")
    rail.rule:SetWidth(1)
    rail.rule:SetPoint("TOPRIGHT", rail, "TOPRIGHT", 0, 0)
    rail.rule:SetPoint("BOTTOMRIGHT", rail, "BOTTOMRIGHT", 0, 0)
    UI.PaintRule(rail.rule)

    function rail:Update(sections, current, counts, running)
        LayoutRunning(self, running or {}, Layout(self, sections, current, counts))
    end

    UI.OnLooksChanged(function() Repaint(rail) end)
    return rail
end
