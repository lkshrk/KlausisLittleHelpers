local _, ns = ...
local UI = ns.UI

local ICON_X, ICON, EDGE, GAP, INLINE, INLINE_GAP = 6, 20, 6, 8, 12, 4

local function HasText(fs)
    return (fs:GetText() or "") ~= ""
end

local function Paint(row)
    row.hl:SetShown(row.hover and true or false)
end

local function PlaceText(row, col, x, w)
    local fs, mark = col.text, col.mark
    local room = w
    if mark:IsShown() then room = math.max(1, w - INLINE - INLINE_GAP) end
    fs:ClearAllPoints()
    fs:SetJustifyH(col.align)
    fs:SetWidth(math.max(1, math.min(UI.TextWidth(fs), room)))
    if col.align == "RIGHT" then
        fs:SetPoint("RIGHT", row, "LEFT", x + room, 0)
    else
        fs:SetPoint("LEFT", row, "LEFT", x, 0)
    end
    col.room = room
end

local function CellTip(row, col)
    local tip = col.iconTip
    if type(tip) == "function" then tip = tip(row) end
    if type(tip) == "table" and #tip > 0 then UI.ShowLinesTooltip(col.hit, tip) else UI.HideTooltip() end
end

local function Hit(row, col)
    if col.hit then return col.hit end
    local hit = CreateFrame("Frame", nil, row)
    hit:SetFrameLevel(row.content:GetFrameLevel() + 1)
    hit:SetSize(INLINE, INLINE)
    hit:SetPoint("CENTER", col.mark, "CENTER", 0, 0)
    hit.cellHit = true
    hit:SetScript("OnEnter", function(self)
        self.klhHover = true
        row.hover, row.toolHover = true, true
        Paint(row)
        CellTip(row, col)
    end)
    hit:SetScript("OnLeave", function(self)
        self.klhHover = false
        row.hover, row.toolHover = false, false
        Paint(row)
        UI.HideTooltip()
    end)
    col.hit = hit
    return hit
end

local function SyncHit(row, col)
    local show = not col.hidden and col.iconTip ~= nil and col.mark:IsShown()
    if not show and not col.hit then return end
    local hit = Hit(row, col)
    if not show and hit.klhHover then
        hit.klhHover = false
        row.hover, row.toolHover = false, false
        Paint(row)
        UI.HideTooltip()
    end
    hit:SetShown(show)
    hit:EnableMouse(show)
    if show and hit.SetMouseClickEnabled then hit:SetMouseClickEnabled(false) end
end

local function Layout(row)
    local fixed, shown, flex = 0, 0, nil
    for _, col in ipairs(row.columns) do
        if not col.hidden then
            shown = shown + 1
            if col.flex then flex = col else fixed = fixed + col.width end
        end
    end
    local free = row.rowWidth - row.textX - EDGE - fixed - math.max(0, shown - 1) * GAP
    local x = row.textX
    for _, col in ipairs(row.columns) do
        local w = col == flex and math.max(1, free) or col.width
        col.x, col.w = x, w
        if col.hidden then
            if col.text then col.text:Hide(); col.mark:Hide(); SyncHit(row, col) end
            if col.done then col.done:Hide() end
            if col.tool then col.tool:Hide() end
        elseif col.text then
            col.text:Show()
            PlaceText(row, col, x, w)
            SyncHit(row, col)
            x = x + w + GAP
        else
            col.done:ClearAllPoints()
            col.done:SetPoint("CENTER", row, "LEFT", x + w / 2, 0)
            if col.tool then
                col.tool:ClearAllPoints()
                col.tool:SetPoint("CENTER", row, "LEFT", x + w / 2, 0)
            end
            x = x + w + GAP
        end
    end
end

local function IsCut(col)
    return not col.hidden and col.text ~= nil and HasText(col.text) and UI.TextWidth(col.text) > col.room
end

local function Tip(row)
    local tip = row.tooltip
    if type(tip) == "function" then tip = tip() end
    if type(tip) == "table" and #tip > 0 then return tip end
    if row.tooltip ~= nil then return nil end
    local lines, cut = {}, false
    for _, col in ipairs(row.columns) do
        if col.text and not col.hidden and HasText(col.text) then
            local isCut = IsCut(col)
            cut = cut or isCut
            if #lines == 0 then
                lines[1] = { left = col.text:GetText(), gold = true }
            elseif isCut then
                lines[#lines + 1] = { left = col.text:GetText() }
            end
        end
    end
    return cut and lines or nil
end

local function ShowTip(row)
    local tip = Tip(row)
    if tip then UI.ShowLinesTooltip(row, tip) else UI.HideTooltip() end
end

local function Unhover(row)
    for _, col in ipairs(row.columns) do
        if col.tool then col.tool.klhHover = false end
        if col.hit then col.hit.klhHover = false end
    end
    if not row.hover then return end
    row.hover, row.toolHover = false, false
    Paint(row)
    UI.HideTooltip()
end

local function PaintIcon(row, o)
    local icon = row.icon
    icon:SetVertexColor(1, 1, 1)
    icon:SetDesaturated(false)
    icon:SetTexCoord(0, 1, 0, 1)
    icon:SetSize(ICON, ICON)
    if o.icon then
        UI.Textures.ApplyOrDot(icon, o.icon, ICON)
    elseif o.iconFile then
        icon:SetTexture(o.iconFile)
        UI.Textures.CropIcon(icon)
    else
        icon:Hide()
        return
    end
    icon:Show()
end

local function SetCell(row, col, cell)
    cell = type(cell) == "table" and cell or {}
    if col.text then
        if col.small then UI.Style.SetText(col.text, "small", "white") else UI.Style.SetText(col.text, "body", "white") end
        local own = cell.color
        if type(own) == "table" and type(own[1]) == "number" and type(own[2]) == "number" and type(own[3]) == "number" then
            col.text:SetTextColor(own[1], own[2], own[3])
        else
            col.text:SetTextColor(UI.Style.Color(type(own) == "string" and own or col.color))
        end
        col.text:SetText(cell.text ~= nil and tostring(cell.text) or "")
        col.iconTip = cell.icon and cell.iconTip or nil
        if cell.icon then
            UI.Textures.ApplyOrDot(col.mark, cell.icon, INLINE)
            col.mark:Show()
        else
            col.mark:Hide()
        end
        return
    end
    if cell.done then
        local w, h = UI.Textures.ApplyDone(col.done, UI.Layout.SMALL_ICON)
        col.done:SetSize(w, h)
    end
    col.done:SetShown(cell.done and true or false)
    if col.tool then
        local show = cell.tool and not cell.done and not col.hidden
        if not show and col.tool.klhHover then
            col.tool.klhHover = false
            row.hover, row.toolHover = false, false
            Paint(row)
            UI.HideTooltip()
        end
        col.tool:SetShown(show and true or false)
    end
end

local function Column(row, spec)
    local col = { key = spec.key, width = spec.width or 0, flex = spec.flex and true or false }
    if spec.kind == "tool" then
        col.done = row.content:CreateTexture(nil, "ARTWORK")
        col.done:Hide()
    else
        col.align = spec.align == "RIGHT" and "RIGHT" or "LEFT"
        assert(spec.role == nil or spec.role == "body" or spec.role == "small", "a table column is body or small text")
        col.small, col.color = spec.role == "small", spec.color or "white"
        col.text = col.small and UI.Style.Text(row.content, "small", "white") or UI.Style.Text(row.content, "body", "white")
        col.text:SetTextColor(UI.Style.Color(col.color))
        col.text:SetWordWrap(false)
        col.mark = row.content:CreateTexture(nil, "ARTWORK")
        col.mark:SetPoint("LEFT", col.text, "RIGHT", INLINE_GAP, 0)
        col.mark:Hide()
        col.room = 0
    end
    return col
end

function UI.TableRights(columns)
    local out, right = {}, EDGE
    for i = #columns, 1, -1 do
        local spec = columns[i]
        if spec.flex then break end
        out[spec.key] = right
        right = right + spec.width + GAP
    end
    return out
end

function UI.TableRow(parent, opts)
    opts = opts or {}
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(UI.Layout.HEADER_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.rowWidth, row.textX, row.columns, row.byKey = 0, ICON_X + ICON + ICON_X, {}, {}
    row.hl = UI.HoverWash(row, { manual = true })
    row.content = CreateFrame("Frame", nil, row)
    row.content:SetAllPoints(row)
    row.icon = row.content:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("CENTER", row, "LEFT", ICON_X + ICON / 2, 0)
    row.icon:Hide()
    local flex = 0
    for i, spec in ipairs(opts.columns or {}) do
        assert(type(spec.key) == "string" and not row.byKey[spec.key], "a table column needs its own key")
        assert(spec.flex or (type(spec.width) == "number" and spec.width > 0), "a table column is flex or has a width")
        flex = flex + (spec.flex and 1 or 0)
        row.columns[i] = Column(row, spec)
        row.byKey[spec.key] = row.columns[i]
        if row.columns[i].done and not row.doneIcon then row.doneIcon = row.columns[i].done end
    end
    assert(flex <= 1, "a table row has at most one flex column")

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
    row:SetScript("OnClick", function(self, button)
        if opts.onClick then opts.onClick(self, button) end
    end)

    function row:Set(o)
        o = o or {}
        PaintIcon(self, o)
        local cells = type(o.cells) == "table" and o.cells or {}
        for _, col in ipairs(self.columns) do SetCell(self, col, cells[col.key]) end
        self.tooltip = o.tooltip
        self:SetDim(o.dim)
        Layout(self)
        if self.hover and not self.toolHover then ShowTip(self) end
        self:Retip()
    end

    function row:Retip()
        for _, col in ipairs(self.columns) do
            if col.hit and col.hit.klhHover then CellTip(self, col) end
        end
    end

    function row:Cell(key)
        local col = self.byKey[key]
        return col and (col.text or col.done), col
    end

    function row:SetTool(key, tool)
        local col = assert(self.byKey[key], "unknown table column " .. tostring(key))
        assert(col.done and not col.tool, "a tool goes into an empty tool column")
        col.tool = tool
        tool:SetParent(self)
        tool:SetFrameLevel(self.content:GetFrameLevel() + 1)
        tool:Hide()
        tool:HookScript("OnEnter", function(t)
            t.klhHover = true
            self.hover, self.toolHover = true, true
            Paint(self)
        end)
        tool:HookScript("OnLeave", function(t)
            t.klhHover = false
            self.hover, self.toolHover = false, false
            Paint(self)
        end)
        Layout(self)
    end

    function row:ShowColumn(key, on)
        local col = self.byKey[key]
        if not col or col.hidden == not on then return end
        col.hidden = not on
        if col.hidden then SetCell(self, col, nil) end
        Layout(self)
    end

    function row:IsCut(key)
        local col = self.byKey[key]
        return col ~= nil and IsCut(col)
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
