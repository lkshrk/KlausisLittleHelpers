local _, ns = ...
local UI = ns.UI
local WP = ns.WritPage

local function Paint(row)
    local lit = row.selected or row.hover
    row.hl:SetShown(lit and true or false)
    if not lit then return end
    if row.selected then
        local r, g, b = UI.Accent()
        row.hl:SetColorTexture(r, g, b, UI.SELECTED_ALPHA)
    else
        row.hl:SetColorTexture(1, 1, 1, UI.HOVER_ALPHA)
    end
end

local function PaintTier(row, tier)
    local name = ns.WritHistory.TIER_ICON[tier]
    row.icon.iconName = name
    if not name then
        row.icon:Hide()
        return 0
    end
    UI.Textures.ApplyOrDot(row.icon, name, UI.Layout.STATUS_ICON)
    local c = ns.WritHistory.TIER_COLOR[tier]
    row.icon:SetVertexColor(c[1], c[2], c[3])
    row.icon:Show()
    return row.icon:GetWidth()
end

local function Place(row, entry)
    local Lay = UI.Layout
    local x = -Lay.LABEL_X
    local rightW, extraW = row.rightW, row.extraW
    if not rightW then
        rightW = (entry.right or "") ~= "" and UI.TextWidth(row.right) or 0
        extraW = (entry.extra or "") ~= "" and UI.TextWidth(row.extra) or 0
    end
    row.extra:ClearAllPoints()
    row.extra:SetPoint("RIGHT", row, "RIGHT", x, 0)
    if extraW > 0 then x = x - extraW - Lay.GROUP_GAP end
    row.right:ClearAllPoints()
    row.right:SetPoint("RIGHT", row, "RIGHT", x, 0)
    if rightW > 0 then x = x - rightW - Lay.GROUP_GAP end
    local iconW = PaintTier(row, entry.tier)
    if iconW > 0 then
        row.icon:ClearAllPoints()
        row.icon:SetPoint("RIGHT", row, "RIGHT", x, 0)
        x = x - iconW - Lay.GROUP_GAP
    end
    row.label:SetWidth(math.max(1, row.width + x - Lay.LABEL_X))
end

local function Create(parent, width, onClick)
    local S, Lay = UI.Style, UI.Layout
    local row = CreateFrame("Button", nil, parent)
    row.width = width
    row:SetSize(width, WP.UI.Layout.OPTION_H)
    row:RegisterForClicks("LeftButtonUp")
    row.hl = UI.HoverWash(row, { manual = true })
    row.label = S.Text(row, "body", "white")
    row.label:SetPoint("LEFT", row, "LEFT", Lay.LABEL_X, 0)
    row.label:SetWordWrap(false)
    row.right = S.Text(row, "body", "white")
    row.right:SetJustifyH("RIGHT")
    row.right:SetWordWrap(false)
    row.extra = S.Text(row, "body", "grey")
    row.extra:SetJustifyH("RIGHT")
    row.extra:SetWordWrap(false)
    row.icon = row:CreateTexture(nil, "ARTWORK")

    row:SetScript("OnEnter", function(self)
        self.hover = true
        Paint(self)
        local lines = self.entry and self.entry.tooltipLines
        if lines then
            UI.ShowLinesTooltip(self, lines)
        elseif UI.IsCut(self.label, self.label:GetWidth()) then
            UI.ShowTooltip(self, self.label:GetText())
        end
    end)
    row:SetScript("OnLeave", function(self)
        self.hover = false
        Paint(self)
        UI.HideTooltip()
    end)
    row:SetScript("OnClick", function(self)
        if onClick and self.entry and self.entry.data ~= nil then onClick(self.entry.data, self.entry) end
    end)
    UI.OnLooksChanged(function() Paint(row) end)

    function row:SetColumns(rightW, extraW)
        self.rightW, self.extraW = rightW or 0, extraW or 0
    end

    function row:Set(entry)
        self.entry = entry
        self.selected = entry.selected == true
        self.label:SetText(entry.label or entry.text or "")
        self.right:SetText(entry.right or "")
        self.extra:SetText(entry.extra or "")
        Place(self, entry)
        Paint(self)
    end

    return row
end

WP.UI.OptionRow = Create
