local _, ns = ...
local UI = ns.UI

local COUNT_GAP, NOTE_GAP, MAX_TOOLS = 6, 8, 3

local function HasText(fs)
    return (fs:GetText() or "") ~= ""
end

local function Cut(fs)
    return HasText(fs) and (not fs:IsShown() or UI.IsCut(fs))
end

local function TitleTip(panel)
    local hit = panel.titleHit
    local parts = {}
    if Cut(panel.title) then parts[#parts + 1] = panel.title:GetText() end
    if panel.countCut then parts[#parts + 1] = panel.count:GetText() end
    if Cut(panel.note) then parts[#parts + 1] = panel.note:GetText() end
    if #parts > 0 then UI.ShowTooltip(hit, table.concat(parts, "\n")) else UI.HideTooltip() end
end

local function PlaceColumns(panel)
    local edge, left = UI.Grid.INSET + panel:BodyWidth(), nil
    local kept = {}
    for i, fs in ipairs(panel.columnLabels) do
        local spec, head = panel.columnSpecs[i], fs.columnHead
        local frame = spec and spec.frame
        head:SetShown(spec ~= nil and not frame)
        local x
        if frame then
            x = UI.Grid.INSET + (spec.left or 0)
            if frame:GetParent() ~= panel.header then frame:SetParent(panel.header) end
            frame:ClearAllPoints()
            frame:SetPoint("LEFT", panel.header, "LEFT", x, 0)
            frame:SetWidth(spec.width)
            frame:Show()
            kept[frame] = true
        elseif spec then
            x = head:SetColumn(spec, UI.Grid.INSET, edge)
        end
        if x then left = left and math.min(left, x) or x end
    end
    for frame in pairs(panel.columnFrames) do
        if not kept[frame] then frame:Hide() end
    end
    panel.columnFrames = kept
    return left
end

local function Layout(panel)
    local L = UI.Layout
    local prev, toolsW = nil, 0
    for _, t in ipairs(panel.tools) do
        t.button:ClearAllPoints()
        if t.hidden then
            t.button:Hide()
        else
            if prev then
                t.button:SetPoint("RIGHT", prev, "LEFT", -L.ROW_GAP, 0)
                toolsW = toolsW + L.ROW_GAP
            else
                t.button:SetPoint("RIGHT", panel.header, "RIGHT", -L.LABEL_X, 0)
            end
            toolsW = toolsW + t.button:GetWidth()
            t.button:Show()
            prev = t.button
        end
    end

    local limit = panel:GetWidth() - L.LABEL_X
    if prev then limit = limit - toolsW - L.ROW_GAP end
    local columnsLeft = PlaceColumns(panel)
    if columnsLeft then limit = math.min(limit, columnsLeft - NOTE_GAP) end
    local room = limit - L.LABEL_X

    local hasCount = HasText(panel.count)
    local countTextW = hasCount and math.max(1, math.min(UI.TextWidth(panel.count), math.floor(room / 2) - COUNT_GAP)) or 0
    local countW = hasCount and (COUNT_GAP + countTextW) or 0
    local titleW = math.max(1, math.min(UI.TextWidth(panel.title), room - countW))
    panel.title:SetWidth(titleW)
    local hitW = titleW
    local x, last = L.LABEL_X + titleW, panel.title

    if hasCount then
        panel.count:ClearAllPoints()
        panel.count:SetPoint("LEFT", panel.title, "RIGHT", COUNT_GAP, 0)
        panel.count:SetWidth(countTextW)
        panel.countCut = countTextW < UI.TextWidth(panel.count)
        panel.count:Show()
        x, last = x + countW, panel.count
        hitW = hitW + countW
    else
        panel.count:Hide()
        panel.countCut = false
    end

    local noteRoom = limit - (x + NOTE_GAP)
    if HasText(panel.note) and noteRoom > 0 then
        panel.note:ClearAllPoints()
        panel.note:SetPoint("LEFT", last, "RIGHT", NOTE_GAP, 0)
        panel.note:SetWidth(math.min(UI.TextWidth(panel.note), noteRoom))
        panel.note:Show()
        hitW = hitW + NOTE_GAP + panel.note:GetWidth()
    else
        panel.note:Hide()
    end
    panel.titleHit:SetSize(hitW, L.HEADER_H)
    if panel.titleHit.hover then TitleTip(panel) end
end

local function FindTool(panel, key)
    for _, t in ipairs(panel.tools) do
        if t.key == key then return t end
    end
end

local function Methods(panel)
    function panel:SetTitle(text)
        self.title:SetText(text or "")
        Layout(self)
    end

    function panel:SetCount(text, colorName)
        UI.Style.SetText(self.count, "body", "grey")
        if colorName then UI.Style.SetColor(self.count, colorName) end
        self.count:SetText(text or "")
        Layout(self)
    end

    function panel:SetNote(text)
        self.note:SetText(text or "")
        Layout(self)
    end

    function panel:SetColumns(list)
        self.columnSpecs = list or {}
        for i = #self.columnLabels + 1, #self.columnSpecs do
            self.columnLabels[i] = UI.ColumnHeader(self.header).label
        end
        Layout(self)
    end

    function panel:AddTool(key, button)
        assert(#self.tools < MAX_TOOLS, "a panel header holds at most 3 tools")
        assert(not FindTool(self, key), "duplicate panel tool " .. tostring(key))
        button:SetParent(self.header)
        self.tools[#self.tools + 1] = { key = key, button = button, hidden = not button:IsShown() }
        Layout(self)
    end

    function panel:ShowTool(key, on)
        local t = FindTool(self, key)
        if not t then return end
        t.hidden = not on
        Layout(self)
    end

    function panel:SetFooter(text, colorName)
        assert(self.footer, "panel was built without a footer")
        UI.Style.SetText(self.footerText, "small", "grey")
        if colorName then self.footerText:SetTextColor(UI.Style.Color(colorName)) end
        self.footerText:SetText(text or "")
    end

    function panel:Place(c, span, r, n)
        local slot = self.gridSlot
        if slot[1] == c and slot[2] == span and slot[3] == r and slot[4] == n then return end
        local G, L = UI.Grid, UI.Layout
        G.Place(self, self:GetParent(), c, span, r, n)
        local w, h = self:GetWidth(), self:BodyHeight()
        self.header:SetWidth(w)
        self.body:SetSize(w, h)
        if self.footer then
            self.footer:SetWidth(w)
            self.footerText:SetWidth(w - 2 * L.LABEL_X)
        end
        if self.area then
            self.area:SetSize(w - G.INSET, h)
            self.area.content:SetWidth(self:BodyWidth())
            self.area:SetScroll(self.area:GetScroll())
        end
        self.empty:SetWidth(self:BodyWidth())
        self.empty.heading:SetWidth(self:BodyWidth())
        Layout(self)
    end

    function panel:Body()
        return self.area and self.area.content or self.body
    end

    function panel:BodyWidth()
        if self.area then return self:GetWidth() - UI.Grid.INSET - self.area.gutter end
        return self:GetWidth() - 2 * UI.Grid.INSET
    end

    function panel:BodyHeight()
        return self:GetHeight() - UI.Layout.HEADER_H - (self.footer and UI.Layout.HEADER_H or 0)
    end

    function panel:Stack(frames, opts)
        local L, G = UI.Layout, UI.Grid
        frames = frames or {}
        local n = math.max(1, math.floor((opts and opts.columns) or 1))
        local body = self:Body()
        local colW = math.floor((self:BodyWidth() - (n - 1) * G.GUTTER) / n)
        local base = self.area and 0 or G.INSET
        local keep, rows, heights, tallest, slot = {}, {}, {}, 0, 0
        for i, f in ipairs(frames) do
            keep[f], rows[i] = true, f
            local span = f.stackSpan == "all"
            local col = span and 0 or slot % n
            local y = span and (i > 1 and tallest or nil) or heights[col]
            if y then y = y + (f.zoneHeader and L.GROUP_GAP or L.ROW_GAP) else y = 0 end
            local dx = f.stackX or 0
            local width = (span and self:BodyWidth() or colW) - dx
            if f:GetParent() ~= body then f:SetParent(body) end
            f:ClearAllPoints()
            f:Show()
            f:SetPoint("TOPLEFT", body, "TOPLEFT", base + col * (colW + G.GUTTER) + dx, -y)
            if f.SetRowWidth then f:SetRowWidth(width) else f:SetWidth(width) end
            local bottom = y + f:GetHeight()
            tallest = math.max(tallest, bottom)
            if span then
                for c = 0, n - 1 do heights[c] = bottom end
                tallest, slot = bottom, 0
            else
                heights[col] = bottom
                slot = slot + 1
            end
        end
        for _, f in ipairs(self.rows) do
            if not keep[f] then
                if f:GetParent() == body then
                    f:ClearAllPoints()
                    f:Hide()
                end
            end
        end
        self.rows, self.columns = rows, n
        if self.area then self.area:SetContentHeight(tallest) end
        return tallest
    end

    function panel:Cells(cells)
        local G = UI.Grid
        cells = cells or {}
        local n = math.max(1, #cells)
        local body = self:Body()
        local w = math.floor((self:BodyWidth() - (n - 1) * G.GUTTER) / n)
        local base = self.area and 0 or G.INSET
        local keep = {}
        for i, cell in ipairs(cells) do
            keep[cell] = true
            if cell:GetParent() ~= body then cell:SetParent(body) end
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", body, "TOPLEFT", base + (i - 1) * (w + G.GUTTER), 0)
            cell:SetCellSize(w, self:BodyHeight())
            cell:SetFirst(i == 1)
            cell:Show()
        end
        for _, cell in ipairs(self.cells or {}) do
            if not keep[cell] then
                if cell:GetParent() == body then
                    cell:ClearAllPoints()
                    cell:Hide()
                end
            end
        end
        self.cells = { unpack(cells) }
    end

    function panel:SetEmpty(spec)
        if spec then
            self.empty:Set(spec)
            self.empty:Show()
            self.body:Hide()
        else
            self.empty:Hide()
            self.body:Show()
        end
    end

    function panel:OnLooksChanged()
        UI.PaintRule(self.rule)
        if self.footerRule then UI.PaintRule(self.footerRule) end
        Layout(self)
    end
end

function UI.Panel(page, opts)
    local S, G, L = UI.Style, UI.Grid, UI.Layout
    local panel = CreateFrame("Frame", nil, page)
    local slot = opts.slot
    assert(slot, "panel needs a grid slot")
    G.Place(panel, page, slot[1], slot[2], slot[3], slot[4])
    local w = panel:GetWidth()
    panel.tools, panel.rows, panel.columnLabels, panel.columnSpecs, panel.columnFrames = {}, {}, {}, {}, {}
    Methods(panel)

    panel.fill = UI.PanelFill(panel, "BACKGROUND", UI.Palette.raise, UI.TILE_ALPHA)
    panel.fill:SetAllPoints(panel)

    panel.header = CreateFrame("Frame", nil, panel)
    panel.header:SetSize(w, L.HEADER_H)
    panel.header:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
    panel.title = S.Text(panel.header, "body", "gold")
    panel.title:SetPoint("LEFT", panel.header, "LEFT", L.LABEL_X, 0)
    panel.title:SetWordWrap(false)
    panel.titleHit = CreateFrame("Frame", nil, panel.header)
    panel.titleHit:EnableMouse(true)
    panel.titleHit:SetPoint("LEFT", panel.title, "LEFT", 0, 0)
    panel.count = S.Text(panel.header, "body", "grey")
    panel.count:SetWordWrap(false)
    panel.note = S.Text(panel.header, "small", "grey")
    panel.note:SetWordWrap(false)

    panel.rule = panel:CreateTexture(nil, "ARTWORK")
    panel.rule:SetHeight(1)
    panel.rule:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -(L.HEADER_H - 1))
    panel.rule:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, -(L.HEADER_H - 1))

    if opts.footer then
        panel.footer = CreateFrame("Frame", nil, panel)
        panel.footer:SetSize(w, L.HEADER_H)
        panel.footer:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0)
        panel.footerRule = panel.footer:CreateTexture(nil, "ARTWORK")
        panel.footerRule:SetHeight(1)
        panel.footerRule:SetPoint("TOPLEFT", panel.footer, "TOPLEFT", 0, 0)
        panel.footerRule:SetPoint("TOPRIGHT", panel.footer, "TOPRIGHT", 0, 0)
        panel.footerText = S.Text(panel.footer, "small", "grey")
        panel.footerText:SetPoint("LEFT", panel.footer, "LEFT", L.LABEL_X, 0)
        panel.footerText:SetWordWrap(false)
        panel.footerText:SetWidth(math.max(1, w - 2 * L.LABEL_X))
    end

    panel.body = CreateFrame("Frame", nil, panel)
    panel.body:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -L.HEADER_H)
    panel.body:SetSize(w, panel:BodyHeight())
    if opts.scroll then
        panel.area = UI.ScrollArea(panel.body)
        panel.area:SetPoint("TOPLEFT", panel.body, "TOPLEFT", G.INSET, 0)
        panel.area:SetSize(w - G.INSET, panel:BodyHeight())
        panel.area.content:SetWidth(panel:BodyWidth())
    end

    panel.empty = UI.EmptyState(panel, panel:BodyWidth())
    panel.empty:SetPoint("CENTER", panel.body, "CENTER", 0, 0)

    panel.titleHit:SetScript("OnEnter", function(self)
        self.hover = true
        TitleTip(panel)
    end)
    panel.titleHit:SetScript("OnLeave", function(self)
        self.hover = false
        UI.HideTooltip()
    end)
    panel.titleHit:SetScript("OnHide", function(self)
        if not self.hover then return end
        self.hover = false
        UI.HideTooltip()
    end)

    panel.title:SetText(opts.title or "")
    panel.count:SetText(opts.count or "")
    panel.note:SetText(opts.note or "")
    panel:OnLooksChanged()
    UI.OnLooksChanged(panel)
    return panel
end
