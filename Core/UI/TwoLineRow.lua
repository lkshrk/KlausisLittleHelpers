local _, ns = ...
local UI = ns.UI

local ICON_X, VALUE_GAP, NOTE_GAP, BAR_W, MAX_TOOLS = 6, 8, 8, 2, 3
local EDGE, BAR_Y, PROGRESS_H, TOOL_W = 6, -32, 4, 16

local function HasText(fs)
    return (fs:GetText() or "") ~= ""
end

local function Paint(row)
    local lit = row.selected or row.hover
    row.hl:SetShown(lit and true or false)
    if row.selected then
        local r, g, b = UI.Accent()
        row.hl:SetColorTexture(r, g, b, UI.SELECTED_ALPHA)
    elseif lit then
        row.hl:SetColorTexture(1, 1, 1, UI.HOVER_ALPHA)
    end
    row.bar:SetShown(row.selected and true or false)
    if row.selected then
        local r, g, b = UI.Accent()
        row.bar:SetColorTexture(r, g, b, 1)
    end
end

local function Layout(row)
    local gap = UI.Layout.ROW_GAP
    local prev
    local right = EDGE
    for _, t in ipairs(row.tools) do
        if t.klhRow == row then t:ClearAllPoints() end
        if t.klhRow == row and t:IsShown() then
            if prev then
                t:SetPoint("RIGHT", prev, "LEFT", -gap, 0)
                right = right + gap
            else
                t:SetPoint("RIGHT", row, "RIGHT", -EDGE, 0)
            end
            right = right + t:GetWidth()
            prev = t
        end
    end
    if prev then right = right + gap end
    if row.toolSlots then
        local slot = TOOL_W + gap
        for i, t in ipairs(row.tools) do
            if t.klhRow == row then
                t:ClearAllPoints()
                t:SetPoint("RIGHT", row, "RIGHT", -(EDGE + (i - 1) * slot), 0)
            end
        end
        right, prev = EDGE + row.toolSlots * slot, nil
    end

    row.value:ClearAllPoints()
    if row.toolSlots then
        row.value:SetPoint("RIGHT", row, "RIGHT", -right, 0)
    elseif prev then
        row.value:SetPoint("RIGHT", prev, "LEFT", -gap, 0)
    else
        row.value:SetPoint("RIGHT", row, "RIGHT", -EDGE, 0)
    end
    local hasValue = HasText(row.value)
    local valueW = hasValue and UI.TextWidth(row.value) or 0
    row.value:SetWidth(math.max(1, valueW))
    row.value:SetShown(hasValue)

    local avail = math.max(1, row.rowWidth - row.textX - right - (hasValue and (valueW + VALUE_GAP) or 0))
    if row.detail then
        row.title:ClearAllPoints()
        if HasText(row.detail) then
            row.title:SetPoint("TOPLEFT", row, "TOPLEFT", row.textX, -4)
        else
            row.title:SetPoint("LEFT", row, "LEFT", row.textX, 0)
        end
        row.title:SetWidth(avail)
        row.detail:SetWidth(avail)
        if row.progress then row.progress:SetBarWidth(avail) end
    else
        local titleW = math.max(1, math.min(UI.TextWidth(row.title), avail))
        row.title:SetWidth(titleW)
        local room = avail - titleW - NOTE_GAP
        if HasText(row.note) and room > 0 then
            row.note:SetWidth(math.min(UI.TextWidth(row.note), room))
            row.note:Show()
        else
            row.note:Hide()
        end
    end
end

local function Line2(row)
    return row.detail or row.note
end

local function Cut(row)
    local second = Line2(row)
    return UI.IsCut(row.title) or UI.IsCut(second) or (row.note ~= nil and HasText(row.note) and not row.note:IsShown())
end

local function Tip(row)
    local tip = row.tooltip
    if type(tip) == "function" then tip = tip() end
    if type(tip) == "table" and #tip > 0 then return tip end
    if row.tooltip ~= nil or not Cut(row) then return nil end
    local lines = { { left = row.title:GetText(), gold = true } }
    local second = Line2(row)
    if HasText(second) then lines[2] = { left = second:GetText() } end
    return lines
end

local function ShowTip(row)
    local tip = Tip(row)
    if tip then UI.ShowLinesTooltip(row, tip) else UI.HideTooltip() end
end

local function Unhover(row)
    for _, t in ipairs(row.tools or {}) do t.klhHover = false end
    if not row.hover then return end
    row.hover, row.toolHover = false, false
    Paint(row)
    UI.HideTooltip()
end

local function Rgb(c)
    if type(c) == "string" then return UI.Style.Color(c) end
    return UI.Style.Unpack(c)
end

local function ResetIcon(icon, size)
    icon:SetVertexColor(1, 1, 1)
    icon.klhTinted = nil
    icon:SetDesaturated(false)
    icon:SetRotation(0)
    icon.klhRotated = nil
    icon:SetTexCoord(0, 1, 0, 1)
    icon:SetSize(size, size)
end

local function PaintIcon(row, o)
    local icon, size = row.icon, row.iconSize
    ResetIcon(icon, size)
    if o.done then
        local w, h = UI.Textures.ApplyDone(icon, size)
        icon:SetSize(w, h)
    elseif o.icon then
        UI.Textures.ApplyOrDot(icon, o.icon, size)
    elseif o.iconFile then
        icon:SetTexture(o.iconFile)
        UI.Textures.CropIcon(icon)
    else
        icon:Hide()
        return
    end
    local r, g, b = Rgb(o.iconColor)
    if r then icon:SetVertexColor(r, g, b) end
    icon:Show()
end

local function PaintBar(row, bar)
    if not bar then
        if row.progress then row.progress:Hide() end
        return
    end
    assert(row.detail, "a 26 px row has no bar")
    if not row.progress then
        row.progress = UI.ProgressBar(row.content, { width = 1, height = PROGRESS_H })
        row.progress:SetPoint("TOPLEFT", row, "TOPLEFT", row.textX, BAR_Y)
    end
    local p = row.progress
    local r, g, b = Rgb(bar.color)
    local rep = ns.Reputation
    if not r and bar.reaction ~= nil and rep and rep.Color then r, g, b = rep.Color(bar.reaction) end
    if r then p:SetColor(r, g, b) else p.color = nil end
    p:SetValue(bar.cur, bar.max)
    p:Show()
end

function UI.TwoLineRow(parent, opts)
    opts = opts or {}
    local S = UI.Style
    local height = opts.height == 26 and 26 or 36
    local size = opts.iconSize or 16
    assert(size == 14 or size == 16 or size == 20, "TwoLineRow iconSize is 14, 16 or 20")

    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(height)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    assert(opts.toolSlots == nil or (type(opts.toolSlots) == "number" and opts.toolSlots >= 1 and opts.toolSlots <= MAX_TOOLS), "a row reserves 1 to 3 tool slots")
    row.rowWidth, row.iconSize, row.tools, row.toolSlots = 0, size, {}, opts.toolSlots
    row.textX = ICON_X + size + ICON_X

    row.hl = UI.HoverWash(row, { manual = true })
    row.bar = row:CreateTexture(nil, "ARTWORK")
    row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.bar:SetWidth(BAR_W)
    row.bar:Hide()

    row.content = CreateFrame("Frame", nil, row)
    row.content:SetAllPoints(row)
    row.icon = row.content:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("CENTER", row, "TOPLEFT", ICON_X + size / 2, -height / 2)
    row.icon:Hide()

    row.title = S.Text(row.content, "body", "gold")
    row.title:SetWordWrap(false)
    row.title:SetJustifyH("LEFT")
    if height == 36 then
        row.title:SetPoint("TOPLEFT", row, "TOPLEFT", row.textX, -4)
        row.detail = S.Text(row.content, "small", "grey")
        row.detail:SetPoint("TOPLEFT", row, "TOPLEFT", row.textX, -20)
        row.detail:SetWordWrap(false)
        row.detail:SetJustifyH("LEFT")
    else
        row.title:SetPoint("LEFT", row, "LEFT", row.textX, 0)
        row.note = S.Text(row.content, "small", "grey")
        row.note:SetPoint("LEFT", row.title, "RIGHT", NOTE_GAP, 0)
        row.note:SetWordWrap(false)
        row.note:SetJustifyH("LEFT")
    end
    row.value = S.Text(row.content, "body", "white")
    row.value:SetPoint("RIGHT", row, "RIGHT", -EDGE, 0)
    row.value:SetWordWrap(false)
    row.value:SetJustifyH("RIGHT")

    row:SetScript("OnEnter", function(self)
        self.hover, self.toolHover = true, false
        Paint(self)
        ShowTip(self)
    end)
    row:SetScript("OnLeave", function(self)
        self.hover, self.toolHover = false, false
        Paint(self)
        UI.HideTooltip()
    end)
    row:SetScript("OnHide", Unhover)
    row:SetScript("OnSizeChanged", function(self, w)
        if w and w ~= self.rowWidth then
            self.rowWidth = w
            Layout(self)
        end
    end)
    row:SetScript("OnClick", function(self, button)
        if opts.onClick then opts.onClick(self, button) end
    end)

    function row:OnLooksChanged()
        Paint(self)
    end
    UI.OnLooksChanged(row)

    function row:Layout()
        Layout(self)
    end

    function row:Set(o)
        o = o or {}
        PaintIcon(self, o)
        UI.Style.SetText(self.title, "body", "gold")
        if type(o.titleColor) == "string" then self.title:SetTextColor(UI.Style.Color(o.titleColor)) end
        self.title:SetText(o.title or "")
        if self.detail then
            UI.Style.SetText(self.detail, "small", "grey")
            if type(o.detailColor) == "string" then self.detail:SetTextColor(UI.Style.Color(o.detailColor)) end
            self.detail:SetText(o.detail or "")
        end
        if self.note then self.note:SetText(o.note or "") end
        PaintBar(self, o.bar)
        UI.Style.SetText(self.value, "body", "white")
        if type(o.valueColor) == "string" then self.value:SetTextColor(UI.Style.Color(o.valueColor)) end
        self.value:SetJustifyH("RIGHT")
        self.value:SetText(o.value ~= nil and tostring(o.value) or "")
        self.tooltip = o.tooltip
        self:SetDim(o.dim)
        Layout(self)
        if self.hover and not self.toolHover then ShowTip(self) end
    end

    function row:SetTools(list)
        list = list or {}
        assert(#list <= (self.toolSlots or MAX_TOOLS), "a row holds at most 3 tools, or its reserved slots")
        local keep = {}
        for _, t in ipairs(list) do
            keep[t] = true
            local owner = t.klhRow
            if owner and owner ~= self then
                local hovered = t.klhHover
                Unhover(owner)
                t.klhHover = hovered
                local rest = {}
                for _, o in ipairs(owner.tools) do
                    if o ~= t then rest[#rest + 1] = o end
                end
                owner.tools = rest
                t.klhRow = nil
                Layout(owner)
            end
            t.klhRow = self
            if t.klhHover then
                self.hover, self.toolHover = true, true
                Paint(self)
            end
            t:SetParent(self)
            t:SetFrameLevel(self.content:GetFrameLevel() + 1)
            if not t.klhRowHooked then
                t.klhRowHooked = true
                t:HookScript("OnEnter", function(tool)
                    local r = tool.klhRow
                    tool.klhHover = true
                    if r then r.hover, r.toolHover = true, true; Paint(r) end
                end)
                t:HookScript("OnLeave", function(tool)
                    local r = tool.klhRow
                    tool.klhHover = false
                    if r then r.hover, r.toolHover = false, false; Paint(r) end
                end)
            end
            if t.klhRowHidden then
                t.klhRowHidden = nil
                t:Show()
            end
        end
        for _, t in ipairs(self.tools) do
            if not keep[t] and t.klhRow == self then
                if t.klhHover then
                    t.klhHover = false
                    self.hover, self.toolHover = false, false
                    Paint(self)
                    UI.HideTooltip()
                end
                t:ClearAllPoints()
                t:Hide()
                t.klhRowHidden = true
                t.klhRow = nil
            end
        end
        self.tools = list
        Layout(self)
    end

    function row:SetSelected(on)
        self.selected = on and true or false
        Paint(self)
    end

    function row:SetDim(on)
        self.content:SetAlpha(on and UI.IDLE_ALPHA or 1)
    end

    function row:SetRowWidth(w)
        self.rowWidth = w
        self:SetWidth(w)
        Layout(self)
    end

    return row
end
