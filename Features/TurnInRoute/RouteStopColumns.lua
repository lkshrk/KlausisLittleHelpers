local _, ns = ...
local UI = ns.UI

local Cols = {}
ns.RouteStopColumns = Cols

local LINE_H, LINE_ICON, LINE_TEXT_X, LABEL_H, VALUE_GAP = 16, 14, 18, 14, 8
local NAME_H, HEAD_H, NOTE_LINES, NOTE_LINE_H = 20, 36, 4, 14

Cols.HEAD_H, Cols.LABEL_H = HEAD_H, LABEL_H

local function NoWrap(fs)
    fs:SetWordWrap(false)
    fs:SetJustifyH("LEFT")
    return fs
end

local function SetIcon(line, name, dim)
    local icon = line.icon
    icon:SetVertexColor(1, 1, 1)
    if icon.SetDesaturated then icon:SetDesaturated(false) end
    icon:SetAlpha(dim and UI.IDLE_ALPHA or 1)
    line.iconName = nil
    if name == "done" then
        local w, h = UI.Textures.ApplyDone(icon, LINE_ICON)
        icon:SetSize(w, h)
        line.iconName = "done"
    elseif type(name) == "string" and UI.Textures.ApplyOrDot(icon, name, LINE_ICON) then
        line.iconName = name
    elseif type(name) == "number" then
        icon:SetTexture(name)
        UI.Textures.CropIcon(icon)
        icon:SetSize(LINE_ICON, LINE_ICON)
        line.iconName = "file"
    end
    icon:SetShown(line.iconName ~= nil)
end

local function LineTip(line)
    if line.item then
        UI.ShowItemTooltip(line, line.item, UI.IsCut(line.text) and line.text:GetText() or nil)
    elseif line.moreTip or line.tip then
        UI.ShowLinesTooltip(line, line.moreTip or line.tip)
    elseif UI.IsCut(line.text) then
        UI.ShowTooltip(line, line.long or line.text:GetText())
    else
        UI.HideTooltip()
    end
end

local function Unhover(self)
    if not self.hover then return end
    self.hover = false
    UI.HideTooltip()
end

local function Line(parent)
    local line = CreateFrame("Frame", nil, parent)
    line:SetHeight(LINE_H)
    line:EnableMouse(true)
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetPoint("CENTER", line, "LEFT", LINE_ICON / 2, 0)
    line.text = NoWrap(UI.Style.Text(line, "body", "white"))
    line.value = UI.Style.Text(line, "body", "white")
    line.value:SetWordWrap(false)
    line.value:SetJustifyH("RIGHT")
    line.value:SetPoint("RIGHT", line, "RIGHT", 0, 0)
    line:SetScript("OnEnter", function(self) self.hover = true; LineTip(self) end)
    line:SetScript("OnLeave", function(self) self.hover = false; UI.HideTooltip() end)
    line:SetScript("OnHide", Unhover)
    function line:GetText() return self.text:GetText() end
    function line:Set(spec, width)
        if spec.small then
            UI.Style.SetText(self.text, "small", "grey")
        elseif spec.grey then
            UI.Style.SetText(self.text, "body", "grey")
        else
            UI.Style.SetText(self.text, "body", "white")
        end
        self.text:SetText(spec.text)
        SetIcon(self, spec.icon, spec.dim)
        if spec.valueGreen then
            UI.Style.SetText(self.value, "body", "green")
        else
            UI.Style.SetText(self.value, "body", "white")
        end
        self.value:SetText(spec.value or "")
        self.value:SetShown(spec.value ~= nil)
        local valueW = spec.value and UI.TextWidth(self.value) or 0
        self.value:SetWidth(math.max(1, valueW))
        local x = self.iconName and LINE_TEXT_X or 0
        self.text:ClearAllPoints()
        self.text:SetPoint("LEFT", self, "LEFT", x, 0)
        self.text:SetWidth(math.max(1, width - x - (spec.value and (valueW + VALUE_GAP) or 0)))
        self:SetWidth(width)
        self.moreTip, self.tip, self.item, self.long = spec.moreTip, spec.tip, spec.item, spec.long
        self:Show()
        if self.hover then LineTip(self) end
    end
    return line
end

local function HeadTip(head)
    local parts = {}
    if UI.IsCut(head.name) then parts[#parts + 1] = head.name:GetText() end
    if UI.IsCut(head.line2) then parts[#parts + 1] = head.plain end
    if head.note:IsShown() and UI.TextWidth(head.note) > head.note:GetWidth() * NOTE_LINES then parts[#parts + 1] = head.note:GetText() end
    if #parts > 0 then UI.ShowTooltip(head, table.concat(parts, "\n")) else UI.HideTooltip() end
end

local function Head(parent)
    local head = CreateFrame("Frame", nil, parent)
    head:EnableMouse(true)
    head:SetScript("OnEnter", function(self) self.hover = true; HeadTip(self) end)
    head:SetScript("OnLeave", function(self) self.hover = false; UI.HideTooltip() end)
    head:SetScript("OnHide", Unhover)
    head.name = NoWrap(UI.Style.Text(head, "heading", "white"))
    head.name:SetPoint("TOPLEFT", head, "TOPLEFT", 0, 0)
    head.line2 = NoWrap(UI.Style.Text(head, "body", "white"))
    head.line2:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -NAME_H)
    head.note = UI.Style.Text(head, "body", "grey")
    head.note:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -(HEAD_H + UI.Layout.ROW_GAP))
    head.note:SetJustifyH("LEFT")
    head.note:SetJustifyV("TOP")
    head.note:SetWordWrap(true)
    head.note:SetHeight(NOTE_LINES * NOTE_LINE_H)
    head:Hide()
    function head:Set(spec, width)
        self.name:SetText(spec.name or "")
        self.name:SetWidth(width)
        local main, rest = spec.main or "", spec.rest
        if rest and rest ~= "" then
            local sep = main ~= "" and UI.Style.SEP or ""
            self.plain = main .. sep .. rest
            self.line2:SetText(main .. "|cff" .. UI.HexCode(UI.Style.Color("grey")) .. sep .. rest .. "|r")
        else
            self.plain = main
            self.line2:SetText(main)
        end
        self.line2:SetWidth(width)
        self.note:SetText(spec.note or "")
        self.note:SetWidth(width)
        self.note:SetShown(spec.note ~= nil)
        self:SetSize(width, HEAD_H + (spec.note and (UI.Layout.ROW_GAP + NOTE_LINES * NOTE_LINE_H) or 0))
        self:Show()
        if self.hover then HeadTip(self) end
    end
    return head
end

function Cols.Room(height, used)
    local gap = UI.Layout.ROW_GAP
    return math.max(1, math.floor((height - used + gap) / (LINE_H + gap)))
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

function Cols.Folded(label, entries, room, anchor)
    local list = {}
    for i, e in ipairs(Cols.Fold(entries, room, anchor)) do
        list[i] = e
        if e.hidden then
            local tip = { { left = label, gold = true } }
            for _, h in ipairs(e.hidden) do tip[#tip + 1] = { left = h.long or h.text } end
            list[i] = { text = e.text, small = true, moreTip = tip, hidden = e.hidden }
        end
    end
    return list
end

local function Column(parent, inset)
    local col = CreateFrame("Frame", nil, parent)
    col.inset = inset
    col.head = Head(col)
    col.labels, col.lines, col.shown, col.frames, col.sections = {}, {}, {}, {}, {}

    local function Label(i)
        local fs = col.labels[i]
        if not fs then
            fs = NoWrap(UI.Style.Text(col, "small", "grey"))
            fs:SetHeight(LABEL_H)
            col.labels[i] = fs
        end
        return fs
    end

    local function LineAt(i)
        col.lines[i] = col.lines[i] or Line(col)
        return col.lines[i]
    end

    function col:Layout()
        local Lay = UI.Layout
        local x, w = self.inset, math.max(1, self:GetWidth() - self.inset)
        local y, labels, lines, kept = 0, 0, 0, {}
        local head = false
        self.shown = {}
        for i, s in ipairs(self.sections) do
            if i > 1 then y = y + Lay.GROUP_GAP end
            if s.head then
                head = true
                self.head:ClearAllPoints()
                self.head:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
                self.head:Set(s.head, w)
                y = y + self.head:GetHeight()
            end
            if s.label then
                labels = labels + 1
                local fs = Label(labels)
                fs:ClearAllPoints()
                fs:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
                fs:SetWidth(w)
                fs:SetText(s.label)
                fs:Show()
                y = y + LABEL_H + Lay.ROW_GAP
            end
            for _, spec in ipairs(s.lines or {}) do
                lines = lines + 1
                local line = LineAt(lines)
                line:ClearAllPoints()
                line:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
                line:Set(spec, w)
                self.shown[lines] = spec
                y = y + LINE_H + Lay.ROW_GAP
            end
            for _, f in ipairs(s.frames or {}) do
                kept[f] = true
                f:SetParent(self)
                f:ClearAllPoints()
                f:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
                f:SetRowWidth(w)
                f:Show()
                y = y + f:GetHeight() + Lay.ROW_GAP
            end
            if s.lines or s.frames then y = y - Lay.ROW_GAP end
        end
        if not head then self.head:Hide() end
        for i = labels + 1, #self.labels do self.labels[i]:Hide() end
        for i = lines + 1, #self.lines do self.lines[i]:Hide() end
        for f in pairs(self.frames) do
            if not kept[f] and f:GetParent() == self then f:Hide() end
        end
        self.frames, self.used = kept, y
    end

    function col:SetColumnWidth(w)
        self:SetWidth(w)
        self:Layout()
    end

    function col:Fill(sections)
        self.sections = sections or {}
        self:Layout()
    end

    return col
end

function Cols.Columns(parent)
    local cols = CreateFrame("Frame", nil, parent)
    cols.left, cols.right = Column(cols, UI.Layout.LABEL_X - UI.Grid.INSET), Column(cols, 0)
    function cols:SetRowWidth(w)
        self:SetWidth(w)
        local colW = math.floor((w - UI.Grid.GUTTER) / 2)
        local h = self:GetHeight()
        self.left:ClearAllPoints()
        self.left:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
        self.left:SetHeight(h)
        self.left:SetColumnWidth(colW)
        self.right:ClearAllPoints()
        self.right:SetPoint("TOPLEFT", self, "TOPLEFT", colW + UI.Grid.GUTTER, 0)
        self.right:SetHeight(h)
        self.right:SetColumnWidth(colW)
    end
    return cols
end
