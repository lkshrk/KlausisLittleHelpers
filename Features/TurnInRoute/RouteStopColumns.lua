local _, ns = ...
local UI = ns.UI

local Cols = {}
ns.RouteStopColumns = Cols

local COLS_H, LINE_H, LINE_ICON, LINE_TEXT_X, HEADING_H, SLOTS = 96, 16, 14, 18, 16, 4

local function NoWrap(fs)
    fs:SetWordWrap(false)
    fs:SetJustifyH("LEFT")
    return fs
end

local function SetIcon(line, name, size)
    local icon = line.icon
    icon:SetVertexColor(1, 1, 1)
    if icon.SetDesaturated then icon:SetDesaturated(false) end
    line.iconName = nil
    if name == "done" then
        local w, h = UI.Textures.ApplyDone(icon, size)
        icon:SetSize(w, h)
        line.iconName = "done"
    elseif type(name) == "string" and UI.Textures.ApplyOrDot(icon, name, size) then
        line.iconName = name
    elseif type(name) == "number" then
        icon:SetTexture(name)
        UI.Textures.CropIcon(icon)
        icon:SetSize(size, size)
        line.iconName = "file"
    end
    icon:SetShown(line.iconName ~= nil)
end

local function LineTip(line)
    if line.moreTip or line.tip then
        UI.ShowLinesTooltip(line, line.moreTip or line.tip)
    elseif UI.IsCut(line.text) then
        UI.ShowTooltip(line, line.text:GetText())
    else
        UI.HideTooltip()
    end
end

local function Line(parent)
    local line = CreateFrame("Frame", nil, parent)
    line:SetHeight(LINE_H)
    line:EnableMouse(true)
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetPoint("CENTER", line, "LEFT", LINE_ICON / 2, 0)
    line.text = NoWrap(UI.Style.Text(line, "body", "white"))
    line.text:SetPoint("LEFT", line, "LEFT", LINE_TEXT_X, 0)
    line:SetScript("OnEnter", function(self) self.hover = true; LineTip(self) end)
    line:SetScript("OnLeave", function(self) self.hover = false; UI.HideTooltip() end)
    line:SetScript("OnHide", function(self)
        if not self.hover then return end
        self.hover = false
        UI.HideTooltip()
    end)
    function line:GetText() return self.text:GetText() end
    function line:Set(spec, width)
        if spec.grey then
            UI.Style.SetText(self.text, "body", "grey")
        else
            UI.Style.SetText(self.text, "body", "white")
        end
        self.text:SetText(spec.text)
        SetIcon(self, spec.icon, LINE_ICON)
        local x = self.iconName and LINE_TEXT_X or 0
        self.text:ClearAllPoints()
        self.text:SetPoint("LEFT", self, "LEFT", x, 0)
        self.text:SetWidth(math.max(1, width - x))
        self:SetWidth(width)
        self.moreTip, self.tip = spec.moreTip, spec.tip
        self:Show()
        if self.hover then LineTip(self) end
    end
    return line
end

function Cols.Fold(entries, room, anchor)
    local n = #entries
    if n <= room then return entries end
    anchor = math.min(anchor or 1, n + 1)
    local keep, slots = {}, room - 1
    for i = anchor, n do
        if slots == 0 then break end
        keep[i], slots = true, slots - 1
    end
    for i = anchor - 1, 1, -1 do
        if slots == 0 then break end
        keep[i], slots = true, slots - 1
    end
    local shown, hidden, later = {}, {}, false
    local last = 0
    for i = 1, n do
        if keep[i] then shown[#shown + 1], last = entries[i], i end
    end
    for i = 1, n do
        if not keep[i] then
            hidden[#hidden + 1] = entries[i]
            if i > last then later = true end
        end
    end
    local more = { text = "+" .. #hidden .. " more", grey = true, hidden = hidden }
    if later then shown[#shown + 1] = more else table.insert(shown, 1, more) end
    return shown
end

local function Column(parent)
    local col = CreateFrame("Frame", nil, parent)
    col:SetHeight(COLS_H)
    col.heading = NoWrap(UI.Style.Text(col, "body", "gold"))
    col.heading:SetPoint("TOPLEFT", col, "TOPLEFT", 0, 0)
    col.heading:SetHeight(HEADING_H)
    col.lines, col.shown = {}, {}
    for i = 1, SLOTS do
        local line = Line(col)
        line:SetPoint("TOPLEFT", col, "TOPLEFT", 0, -(HEADING_H + UI.Layout.ROW_GAP + (i - 1) * (LINE_H + UI.Layout.ROW_GAP)))
        line:Hide()
        col.lines[i] = line
    end
    function col:Layout()
        local w = self:GetWidth()
        self.heading:SetWidth(math.max(1, w))
        for i, line in ipairs(self.lines) do
            if self.shown[i] then line:Set(self.shown[i], w) else line:Hide() end
        end
    end
    function col:SetColumnWidth(w)
        self:SetWidth(w)
        self:Layout()
    end
    function col:Fill(heading, entries, anchor, tail)
        self.heading:SetText(heading)
        local shown = Cols.Fold(entries, SLOTS - #(tail or {}), anchor)
        local list = {}
        for i, e in ipairs(shown) do
            list[i] = e
            if e.hidden then
                local tip = { { left = heading, gold = true } }
                for _, h in ipairs(e.hidden) do tip[#tip + 1] = { left = h.long or h.text } end
                list[i] = { text = e.text, grey = true, moreTip = tip }
            end
        end
        for _, t in ipairs(tail or {}) do list[#list + 1] = t end
        self.shown = list
        self:Layout()
    end
    return col
end

function Cols.Columns(parent)
    local cols = CreateFrame("Frame", nil, parent)
    cols:SetHeight(COLS_H)
    cols.left, cols.right = Column(cols), Column(cols)
    function cols:SetRowWidth(w)
        self:SetWidth(w)
        local colW = math.floor((w - UI.Grid.GUTTER) / 2)
        self.left:ClearAllPoints()
        self.left:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
        self.left:SetColumnWidth(colW)
        self.right:ClearAllPoints()
        self.right:SetPoint("TOPLEFT", self, "TOPLEFT", colW + UI.Grid.GUTTER, 0)
        self.right:SetColumnWidth(colW)
    end
    return cols
end
