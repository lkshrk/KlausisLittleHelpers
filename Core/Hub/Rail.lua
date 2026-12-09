local _, ns = ...
local UI = ns.UI

local function Paint(line)
    local lit = line.current or line.hover
    line.hl:SetShown(lit and true or false)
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

local function NewLine(rail)
    local line = CreateFrame("Button", nil, rail)
    line:SetSize(rail.lineWidth, UI.Layout.HEADER_H)
    line.hl = UI.HoverWash(line, { manual = true })
    line.title = UI.Style.Text(line, "body")
    line.title:SetWordWrap(false)
    line.title:SetPoint("LEFT", line, "LEFT", UI.Layout.LABEL_X, 0)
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
    local line = NewLine(rail)
    line.count = UI.Style.Text(line, "small", "grey")
    line.count:SetJustifyH("RIGHT")
    line.count:SetPoint("RIGHT", line, "RIGHT", -UI.Layout.LABEL_X, 0)
    line:SetScript("OnClick", function(self) handlers.onSelect(self.id) end)
    return line
end

local function RunningLine(rail, handlers)
    local line = NewLine(rail)
    line:SetScript("OnClick", function(self) handlers.onRunning(self.entry) end)
    return line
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
    local room = line:GetWidth() - 2 * L.LABEL_X
    if count and count ~= "" then
        line.count:SetText(count)
        line.count:SetWidth(UI.TextWidth(line.count))
        line.count:Show()
        room = room - line.count:GetWidth() - L.ROW_GAP
    else
        line.count:SetText("")
        line.count:Hide()
    end
    line.title:SetWidth(math.max(0, room))
    Paint(line)
end

local function Layout(rail, sections, current, counts)
    local L = UI.Layout
    local y, labelsUsed, linesUsed = L.PAD, 0, 0
    for _, group in ipairs(ns.HubContract.GROUPS) do
        local members = {}
        for _, s in ipairs(sections) do
            if s.group == group.id then members[#members + 1] = s end
        end
        if members[1] then
            if linesUsed > 0 then y = y + L.GROUP_GAP end
            labelsUsed = labelsUsed + 1
            local label = Pooled(rail.labels, labelsUsed, function() return Label(rail, "") end)
            label:SetText(group.label)
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", rail, "TOPLEFT", L.LABEL_X, -y)
            label:Show()
            y = y + label:GetStringHeight() + L.ROW_GAP
            for _, s in ipairs(members) do
                linesUsed = linesUsed + 1
                local line = Pooled(rail.lines, linesUsed, function() return SectionLine(rail, rail.handlers) end)
                line:ClearAllPoints()
                line:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, -y)
                SetSection(line, s, current, counts and counts[s.id])
                line:Show()
                y = y + L.HEADER_H
            end
        end
    end
    HideFrom(rail.labels, labelsUsed + 1)
    HideFrom(rail.lines, linesUsed + 1)
    return y
end

local function LayoutRunning(rail, running, top)
    local L = UI.Layout
    local heading = rail.runHeading
    heading:SetText("Running")
    local room = rail:GetHeight() - top - L.GROUP_GAP - L.BOTTOM - heading:GetStringHeight() - L.ROW_GAP
    local slots = math.max(0, math.floor(room / L.HEADER_H))
    local shown, more = #running, 0
    if shown > slots then
        shown = math.max(0, slots - 1)
        more = #running - shown
    end
    local n = shown + (more > 0 and 1 or 0)
    for i = 1, shown do
        local line = Pooled(rail.runLines, i, function() return RunningLine(rail, rail.handlers) end)
        Retire(line)
        line.entry, line.hover = running[i], line:IsMouseOver()
        line.text:SetText(running[i].text)
        line.text:SetWidth(line:GetWidth() - 2 * L.LABEL_X)
        line:ClearAllPoints()
        line:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 0, L.BOTTOM + (n - i) * L.HEADER_H)
        Paint(line)
        line:Show()
    end
    HideFrom(rail.runLines, shown + 1)
    rail.more:SetText(more > 0 and ("+" .. more .. " more") or "")
    rail.more:ClearAllPoints()
    rail.more:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", L.LABEL_X, L.BOTTOM + (L.HEADER_H - rail.more:GetStringHeight()) / 2)
    rail.more:SetShown(more > 0)
    heading:ClearAllPoints()
    heading:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", L.LABEL_X, L.BOTTOM + n * L.HEADER_H + L.ROW_GAP)
    heading:SetShown(n > 0)
end

local function Repaint(rail)
    UI.PaintRule(rail.rule)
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
    rail.runHeading = Label(rail, "Running")
    rail.runHeading:Hide()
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
