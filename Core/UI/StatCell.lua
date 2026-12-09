local _, ns = ...
local UI = ns.UI

local BAR_H = 6

local function HasText(fs)
    return (fs:GetText() or "") ~= ""
end

local function Place(fs, parent, y, width)
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.Layout.LABEL_X, y)
    fs:SetWidth(width)
    fs:SetWordWrap(false)
    fs:SetJustifyH("LEFT")
    return fs
end

local function CutText(cell)
    local parts = {}
    for _, fs in ipairs({ cell.label, cell.value, cell.line1, cell.line2 }) do
        if HasText(fs) and UI.IsCut(fs) then parts[#parts + 1] = fs:GetText() end
    end
    return #parts > 0 and table.concat(parts, "\n") or nil
end

local function DataLines(cell)
    local white = HasText(cell.value) or HasText(cell.line1)
    if not white or not HasText(cell.label) then return nil end
    local lines = { { left = cell.label:GetText(), gold = true } }
    if HasText(cell.value) then lines[#lines + 1] = { left = cell.value:GetText() } end
    if HasText(cell.line1) then lines[#lines + 1] = { left = cell.line1:GetText() } end
    if HasText(cell.line2) then lines[#lines + 1] = { left = cell.line2:GetText(), grey = true } end
    if cell.tip then lines[#lines + 1] = { left = cell.tip, grey = true } end
    return lines
end

local function Paint(cell)
    cell.hl:SetShown(cell.hover and not cell.inert and true or false)
end

local function Tip(cell)
    local lines = not cell.inert and DataLines(cell)
    if lines then
        UI.ShowLinesTooltip(cell, lines)
        return
    end
    local cut = CutText(cell)
    if cut then UI.ShowTooltip(cell, cut) else UI.HideTooltip() end
end

function UI.StatCell(parent, opts)
    opts = opts or {}
    local S, L = UI.Style, UI.Layout
    local width, height = opts.width or 0, opts.height or 0
    local textW = math.max(1, width - 2 * L.LABEL_X)

    local cell = CreateFrame("Button", nil, parent)
    cell:SetSize(width, height)
    cell.inert = true

    cell.hl = UI.HoverWash(cell, { manual = true })
    cell.rule = cell:CreateTexture(nil, "ARTWORK")
    cell.rule:SetSize(1, height)
    cell.rule:SetPoint("TOPLEFT", cell, "TOPLEFT", -4, 0)
    UI.PaintRule(cell.rule)
    cell.rule:SetShown(not opts.first)

    cell.label = Place(S.Text(cell, "small", "grey"), cell, -8, textW)
    cell.value = Place(S.Text(cell, "heading", "white"), cell, -22, textW)
    cell.bar = UI.ProgressBar(cell, { width = textW, height = BAR_H })
    cell.bar:SetPoint("TOPLEFT", cell, "TOPLEFT", L.LABEL_X, -44)
    cell.bar:Hide()
    cell.line1 = Place(S.Text(cell, "small", "white"), cell, -56, textW)
    cell.line2 = Place(S.Text(cell, "small", "grey"), cell, -70, textW)

    cell:SetScript("OnEnter", function(self)
        self.hover = true
        Paint(self)
        Tip(self)
    end)
    cell:SetScript("OnLeave", function(self)
        self.hover = false
        Paint(self)
        UI.HideTooltip()
    end)
    cell:SetScript("OnHide", function(self)
        if not self.hover then return end
        self.hover = false
        Paint(self)
        UI.HideTooltip()
    end)
    cell:SetScript("OnClick", function(self)
        if self.inert then return end
        local hub = ns.Hub
        if hub and hub.Open then hub.Open(self.section, self.target) end
    end)

    function cell:OnLooksChanged()
        UI.PaintRule(self.rule)
    end
    UI.OnLooksChanged(cell)

    function cell:SetCellSize(w, h)
        local tw = math.max(1, w - 2 * L.LABEL_X)
        self:SetSize(w, h)
        self.rule:SetHeight(h)
        for _, fs in ipairs({ self.label, self.value, self.line1, self.line2 }) do fs:SetWidth(tw) end
        self.bar:SetBarWidth(tw)
        if self.hover then Tip(self) end
    end

    function cell:SetFirst(on)
        self.rule:SetShown(not on)
    end

    function cell:SetCell(c)
        c = c or {}
        self.label:SetText(c.title or "")
        S.SetText(self.value, "heading", "white")
        if type(c.valueColor) == "string" then self.value:SetTextColor(S.Color(c.valueColor)) end
        self.value:SetText(c.value ~= nil and tostring(c.value) or "")
        self.line1:SetText(c.detail or "")
        self.line2:SetText(c.detail2 or "")
        self.tip = type(c.tip) == "string" and c.tip ~= "" and c.tip or nil

        local hasBar = type(c.cur) == "number" and type(c.max) == "number"
        self.bar:SetShown(hasBar)
        if hasBar then
            self.bar:SetValue(c.cur, c.max)
            self.bar:SetTicks(type(c.ticks) == "table" and c.ticks or nil)
        else
            self.bar:SetTicks(nil)
        end

        local linked = type(c.section) == "string" and c.section ~= ""
        self.inert = not linked
        self.section, self.target = linked and c.section or nil, linked and c.target or nil
        Paint(self)
        if self.hover then Tip(self) end
    end

    return cell
end
