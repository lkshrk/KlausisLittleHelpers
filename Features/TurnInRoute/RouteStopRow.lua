local _, ns = ...
local UI = ns.UI

local ROW_H, EDGE, NUM_X, NUM_W, ICON, TEXT_X, PLAIN_X, VALUE_GAP, BAR_W = 36, 6, 6, 18, 16, 44, 26, 8, 2
local TITLE_TOP, SUB_TOP, LINE1_Y = -4, -20, -10

local function Paint(row)
    row.hl:SetShown(row.hover and true or false)
    row.bar:SetShown(row.arrowed and true or false)
    if row.arrowed then
        local r, g, b = UI.Accent()
        row.bar:SetColorTexture(r, g, b, 1)
    end
end

local function PaintIcon(row)
    local name = row.iconName
    if not name then
        row.icon:Hide()
        return
    end
    row.icon.iconName = name
    UI.Textures.ApplyOrDot(row.icon, name, ICON)
    row.icon:Show()
end

local function PaintDone(row)
    local size = UI.Layout.SMALL_ICON
    local w, h = UI.Textures.ApplyDone(row.doneIcon, size)
    row.doneIcon:SetSize(w, h)
end

local function Layout(row)
    local hasValue = (row.value:GetText() or "") ~= ""
    local valueW = hasValue and UI.TextWidth(row.value) or 0
    row.value:SetWidth(math.max(1, valueW))
    row.value:SetShown(hasValue)
    local x = row.iconName and TEXT_X or PLAIN_X
    row.title:ClearAllPoints()
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", x, TITLE_TOP)
    row.detail:ClearAllPoints()
    row.detail:SetPoint("TOPLEFT", row, "TOPLEFT", x, SUB_TOP)
    local room = math.max(1, row.width - x - EDGE)
    row.title:SetWidth(math.max(1, room - (hasValue and (valueW + VALUE_GAP) or 0)))
    row.detail:SetWidth(room)
end

local function Tip(row)
    local tip = row.tooltip
    if type(tip) == "function" then tip = tip() end
    if type(tip) == "table" and #tip > 0 then return tip end
    if row.tooltip ~= nil or not (UI.IsCut(row.title) or UI.IsCut(row.detail)) then return nil end
    local lines = { { left = row.title:GetText(), gold = true } }
    if (row.detail:GetText() or "") ~= "" then lines[2] = { left = row.detail:GetText() } end
    return lines
end

local function ShowTip(row)
    local tip = Tip(row)
    if tip then UI.ShowLinesTooltip(row, tip) else UI.HideTooltip() end
end

local function Create(parent, handlers)
    local S, Lay = UI.Style, UI.Layout
    local row = CreateFrame("Button", nil, parent)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.width = 0
    row:SetHeight(ROW_H)
    row.hl = UI.HoverWash(row, { manual = true })
    row.bar = row:CreateTexture(nil, "ARTWORK")
    row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.bar:SetWidth(BAR_W)
    row.bar:Hide()

    row.content = CreateFrame("Frame", nil, row)
    row.content:SetAllPoints(row)
    row.number = S.Text(row.content, "body", "grey")
    row.number:SetPoint("TOPLEFT", row, "TOPLEFT", NUM_X, TITLE_TOP)
    row.doneIcon = row.content:CreateTexture(nil, "ARTWORK")
    row.doneIcon:SetPoint("CENTER", row, "TOPLEFT", NUM_X + Lay.SMALL_ICON / 2, LINE1_Y)
    row.doneIcon:Hide()
    row.icon = row.content:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("CENTER", row, "TOPLEFT", NUM_X + NUM_W + ICON / 2, LINE1_Y)
    row.icon:Hide()
    row.title = S.Text(row.content, "body", "white")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_X, TITLE_TOP)
    row.title:SetWordWrap(false)
    row.title:SetJustifyH("LEFT")
    row.detail = S.Text(row.content, "small", "grey")
    row.detail:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_X, SUB_TOP)
    row.detail:SetWordWrap(false)
    row.detail:SetJustifyH("LEFT")
    row.value = S.Text(row.content, "body", "grey")
    row.value:SetPoint("TOPRIGHT", row, "TOPRIGHT", -EDGE, TITLE_TOP)
    row.value:SetWordWrap(false)
    row.value:SetJustifyH("RIGHT")

    row:SetScript("OnEnter", function(self)
        self.hover = true
        Paint(self)
        ShowTip(self)
    end)
    row:SetScript("OnLeave", function(self)
        self.hover = false
        Paint(self)
        UI.HideTooltip()
    end)
    row:SetScript("OnHide", function(self)
        if not self.hover then return end
        self.hover = false
        Paint(self)
        UI.HideTooltip()
    end)
    row:SetScript("OnSizeChanged", function(self, w)
        if w and w ~= self.width then
            self.width = w
            Layout(self)
        end
    end)
    row:SetScript("OnClick", function(self, button)
        local leg = self.leg
        if not leg or self.done or self.preview then return end
        if button == "RightButton" then handlers.onSkip(leg) else handlers.onArrow(leg) end
    end)

    function row:OnLooksChanged()
        PaintIcon(self)
        if self.done then PaintDone(self) end
        Paint(self)
    end
    UI.OnLooksChanged(row)

    function row:Set(o)
        o = o or {}
        self.leg, self.done, self.preview = o.leg, o.done == true, o.preview == true
        self.iconName = o.icon
        self.arrowed = o.selected == true
        self.tooltip = o.tooltip
        PaintIcon(self)
        if self.done then
            PaintDone(self)
            self.doneIcon:Show()
            self.number:SetText("")
            self.number:Hide()
        else
            self.doneIcon:Hide()
            if self.arrowed then S.SetText(self.number, "body", "white") else S.SetText(self.number, "body", "grey") end
            self.number:SetText((not self.preview and o.number ~= nil) and tostring(o.number) or "")
            self.number:Show()
        end
        self.title:SetText(o.title or "")
        self.detail:SetText(o.detail or "")
        S.SetText(self.value, "body", "grey")
        if type(o.valueColor) == "string" then self.value:SetTextColor(S.Color(o.valueColor)) end
        self.value:SetJustifyH("RIGHT")
        self.value:SetText(o.value ~= nil and tostring(o.value) or "")
        self.content:SetAlpha(self.done and UI.IDLE_ALPHA or 1)
        Layout(self)
        Paint(self)
        if self.hover then ShowTip(self) end
    end

    function row:SetRowWidth(w)
        self.width = w
        self:SetWidth(w)
        Layout(self)
        if self.hover then ShowTip(self) end
    end

    return row
end

ns.RouteStopRow = Create
