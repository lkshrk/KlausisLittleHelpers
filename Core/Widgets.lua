local _, ns = ...
local UI = ns.UI

local W = {}
ns.Widgets = W

local CONFIRM_POPUP = "KLH_OPTIONS_CONFIRM"
local DEFAULT_WIDTH = 200
local TEXT_PAD = 4
local NOTE_GAP = 8

local K = { ROW_H = UI.Layout.HEADER_H, FACE_H = 22, CONTROL_X = 280, CONTROL_W = 220, TRACK_W = 164, VALUE_W = 48,
    BUTTON_W = 80, GAP = 4, INSET = 6 }
K.LABEL_W = K.CONTROL_X - UI.Layout.LABEL_X - UI.Layout.GROUP_GAP
K.Pending = {}

function K.Draft(w, box, base, onHidden)
    local function Key() return w.opts.id or w.opts.key or w end
    local draft = { Key = Key }
    function draft.Get() return K.Pending[Key()] end
    function draft.Clear() K.Pending[Key()] = nil end
    box:SetScript("OnEditFocusLost", function(self)
        if not self:IsVisible() then
            draft.Clear()
            if onHidden then onHidden() end
            return
        end
        local text = self:GetText()
        K.Pending[Key()] = text ~= base() and text or nil
    end)
    return draft
end
W.Kit = K

function K.CellWidth(contentWidth, columns)
    local L = UI.Layout
    if columns ~= 3 and columns ~= 2 then error("K.CellWidth: 3 or 2 columns, not " .. tostring(columns), 2) end
    return math.floor((contentWidth - L.LABEL_X - (columns - 1) * L.GROUP_GAP) / columns)
end

function K.Resolve(v)
    if type(v) == "function" then return v() end
    return v
end

function K.Label(opts)
    local label = K.Resolve(opts.label)
    if label == nil then return "" end
    return tostring(label)
end

function K.Desc(opts)
    local desc = K.Resolve(opts.desc)
    return type(desc) == "string" and desc ~= "" and desc or nil
end

local function ConfirmText(opts, pending)
    if type(opts.confirmText) == "function" then return opts.confirmText(pending) end
    local confirm = opts.confirm
    if type(confirm) == "function" then confirm = confirm(pending) end
    if type(confirm) == "string" then return confirm end
    if confirm then return K.Label(opts) end
end

function K.Ask(opts, pending, accept, cancel)
    local text = ConfirmText(opts, pending)
    if not text then
        accept()
        return
    end
    UI.Confirm(CONFIRM_POPUP, { text = text, accept = accept, cancel = cancel })
end

local Widget = {}
Widget.__index = Widget

function K.New(opts, frame, height)
    return setmetatable({ opts = opts or {}, frame = frame, height = height, enabled = true }, Widget)
end

function Widget:Layout(width)
    self.width = width
    self.frame:SetWidth(width)
end
K.Layout = Widget.Layout

function Widget:SetWidth(width)
    self:Layout(width)
end

function Widget:Height()
    return self.height
end

function Widget:SetEnabled(on)
    self.enabled = on and true or false
    self:Paint()
end

function Widget:SetDim(on, reason)
    self.dim = on and true or false
    self.dimReason = self.dim and reason or nil
    self:Paint()
end

function Widget:Reason()
    local reason = not self.enabled and K.Resolve(self.opts.reason) or nil
    if type(reason) ~= "string" or reason == "" then reason = self.dim and self.dimReason or nil end
    return type(reason) == "string" and reason ~= "" and reason or nil
end

function Widget:Live()
    return self.enabled and not self.dim
end

function Widget:Alpha()
    return self:Live() and 1 or UI.DISABLED_ALPHA
end

function Widget:Paint()
    if self.row then
        self.row:SetEnabled(self:Live())
    else
        self.frame:SetAlpha(self:Alpha())
    end
end
K.Paint = Widget.Paint

function Widget:Refresh() end

function Widget:OnLooksChanged()
    self:Paint()
end

function Widget:HasFocus()
    return self.editBox ~= nil and self.editBox:HasFocus() and true or false
end

function Widget:Commit(value, opts)
    opts = opts or self.opts
    K.Ask(opts, value, function()
        if opts.set then opts.set(value) end
        self:Refresh()
    end, function() self:Refresh() end)
end

function K.TipLines(opts)
    local lines = { { left = K.Label(opts), gold = true } }
    local desc = K.Desc(opts)
    if desc then lines[2] = { left = desc } end
    return lines
end

function K.CellTip(widget)
    local lines = K.TipLines(widget.opts)
    local reason = not widget:Live() and widget:Reason()
    if reason then lines[#lines + 1] = { left = reason, grey = true } end
    return lines
end

function K.AddTooltip(widget, ...)
    for i = 1, select("#", ...) do
        local region = select(i, ...)
        region:HookScript("OnEnter", function(self) UI.ShowLinesTooltip(self, K.CellTip(widget)) end)
        region:HookScript("OnLeave", function() UI.HideTooltip() end)
    end
end

local Row = {}

function Row:SetTip(fn)
    self.tip = fn
end

function Row:LabelCut()
    return UI.IsCut(self.label, K.LABEL_W)
end

function Row:TipLines()
    local lines = {}
    for i, line in ipairs(self.tip and self.tip() or {}) do lines[i] = line end
    local full = self.label:GetText() or ""
    if self:LabelCut() and not (lines[1] and lines[1].left == full) then
        table.insert(lines, 1, { left = full, gold = true })
    end
    local reason = not self.enabled and K.Resolve(self.reason)
    if type(reason) == "string" and reason ~= "" then lines[#lines + 1] = { left = reason, grey = true } end
    return lines
end

function Row:SetEnabled(on)
    self.enabled = on and true or false
    UI.Style.SetColor(self.label, self.enabled and "white" or "grey")
    self.face:SetAlpha(self.enabled and 1 or UI.DISABLED_ALPHA)
    if not self.enabled then self.wash:Hide() end
end

local function Taken(frame, key)
    local mt = getmetatable(frame)
    local index = mt and mt.__index
    return rawget(frame, key) ~= nil or (type(index) == "table" and index[key] ~= nil)
end

function K.Row(parent, opts)
    local L = UI.Layout
    local row = CreateFrame("Frame", nil, parent)
    for k, fn in pairs(Row) do
        if Taken(row, k) then error("K.Row: the frame already has " .. k, 2) end
        row[k] = fn
    end
    row:SetHeight(K.ROW_H)
    row:EnableMouse(true)
    row.reason = opts and opts.reason
    row.wash = UI.HoverWash(row, { manual = true })
    row.label = UI.Style.Text(row, "body", "white")
    row.label:SetPoint("LEFT", row, "LEFT", L.LABEL_X, 0)
    row.label:SetWidth(K.LABEL_W)
    row.label:SetWordWrap(false)
    row.face = CreateFrame("Frame", nil, row)
    row.face:SetPoint("TOPLEFT", row, "TOPLEFT", K.CONTROL_X, -(K.ROW_H - K.FACE_H) / 2)
    row.face:SetSize(K.CONTROL_W, K.FACE_H)
    row:SetScript("OnEnter", function(self)
        self.wash:SetShown(self.enabled)
        local lines = self:TipLines()
        if #lines > 0 then UI.ShowLinesTooltip(self, lines) end
    end)
    row:SetScript("OnLeave", function(self)
        self.wash:Hide()
        UI.HideTooltip()
    end)
    row:SetScript("OnHide", function(self) self.wash:Hide() end)
    row:SetEnabled(true)
    return row
end

function K.RowHover(row, ...)
    for i = 1, select("#", ...) do
        local region = select(i, ...)
        region:HookScript("OnEnter", function()
            row.wash:SetShown(row.enabled)
            local lines = row:TipLines()
            if #lines > 0 then UI.ShowLinesTooltip(row, lines) end
        end)
        region:HookScript("OnLeave", function()
            row.wash:Hide()
            UI.HideTooltip()
        end)
    end
end

function K.MouseWhileLive(widget, ...)
    for i = 1, select("#", ...) do select(i, ...):EnableMouse(widget:Live()) end
end

function K.Finish(widget)
    widget:SetWidth(DEFAULT_WIDTH)
    widget:Refresh()
    widget:Paint()
    return widget
end

function K.Surface(frame)
    local fill = UI.PanelFill(frame, "BACKGROUND", UI.Palette.raise, UI.TILE_ALPHA)
    fill:SetAllPoints()
    local edge = UI.Border(frame, UI.RuleColor())
    frame.surfaceEdge = { OnLooksChanged = function() edge:SetColor(UI.RuleColor()) end }
    UI.OnLooksChanged(frame.surfaceEdge)
    UI.SkinReplaces(frame, fill, edge)
end

function K.DropdownFace(parent, width)
    local inset, arrowSize = K.INSET, UI.Layout.SMALL_ICON
    local face = CreateFrame("Button", nil, parent)
    face:SetSize(width, K.FACE_H)
    if face.SetMotionScriptsWhileDisabled then face:SetMotionScriptsWhileDisabled(true) end
    K.Surface(face)
    local arrow = face:CreateTexture(nil, "OVERLAY")
    arrow:SetPoint("RIGHT", face, "RIGHT", -inset, 0)
    local text = UI.Style.Text(face, "body", "white")
    text:SetPoint("LEFT", face, "LEFT", inset, 0)
    text:SetWordWrap(false)
    face.room = width - inset - arrowSize - inset - inset
    UI.SkinReplaces(face, arrow)
    UI.SkinDropdown(face)
    face.text, face.arrow = text, arrow
    function face:PaintArrow()
        local own = not UI.IsSkinBordered(self)
        arrow:SetShown(UI.Textures.ApplyOrDot(arrow, "dropdownArrow", arrowSize) and own)
        arrow:SetAlpha(UI.IDLE_ALPHA)
    end
    face:SetScript("OnEnter", function(self) if self:IsEnabled() then arrow:SetAlpha(1) end end)
    face:SetScript("OnLeave", function() arrow:SetAlpha(UI.IDLE_ALPHA) end)
    return face
end

function K.EditBox(parent)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetHeight(K.FACE_H)
    box:SetAutoFocus(false)
    UI.Style.SetText(box, "body")
    box:SetTextInsets(6, 6, 0, 0)
    K.Surface(box)
    UI.SkinEditBox(box)
    return box
end

function W.Header(parent, opts)
    local L = UI.Layout
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(L.HEADER_H)
    frame:EnableMouse(true)
    local w = K.New(opts, frame, L.HEADER_H)
    local label = UI.Style.Text(frame, "body", "gold")
    label:SetPoint("LEFT", frame, "LEFT", L.LABEL_X, 0)
    label:SetWordWrap(false)
    local note = UI.Style.Text(frame, "small", "grey")
    note:SetPoint("LEFT", label, "RIGHT", NOTE_GAP, 0)
    note:SetWordWrap(false)
    local rule = frame:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    rule:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    w.label, w.note, w.rule = label, note, rule

    function w:Layout(width)
        K.Layout(self, width)
        local room = width - L.LABEL_X - L.ROW_GAP
        local used = math.min(UI.TextWidth(label), math.max(1, room))
        label:SetWidth(used)
        local left = room - used - NOTE_GAP
        self.noteCut = left < UI.TextWidth(note)
        note:SetWidth(math.max(1, left))
        note:SetShown(left > 0 and (self.opts.note or "") ~= "")
    end

    function w:Refresh()
        label:SetText(K.Label(self.opts))
        note:SetText(self.opts.note or "")
        self:Layout(self.width)
        self:Paint()
    end

    function w:Paint()
        UI.Style.SetColor(label, self.opts.note and "grey" or "gold")
        UI.PaintRule(rule)
    end

    frame:SetScript("OnEnter", function(self)
        local lines = K.TipLines(w.opts)
        if w.noteCut and w.opts.note then lines[#lines + 1] = { left = w.opts.note, grey = true } end
        if #lines > 1 or UI.IsCut(label) then UI.ShowLinesTooltip(self, lines) end
    end)
    frame:SetScript("OnLeave", function() UI.HideTooltip() end)
    UI.OnLooksChanged(w)
    return K.Finish(w)
end

function W.Paragraph(parent, opts)
    local frame = CreateFrame("Frame", nil, parent)
    local w = K.New(opts, frame, 0)
    local text = UI.Style.Text(frame, "body", "grey")
    text:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    text:SetWordWrap(true)
    w.text = text

    local function Measure()
        local shown = K.Label(w.opts):find("%S") ~= nil
        w.height = shown and math.ceil(text:GetStringHeight() or 0) + TEXT_PAD or 0
        frame:SetHeight(math.max(1, w.height))
    end

    function w:Layout(width)
        K.Layout(self, width)
        text:SetWidth(width)
        Measure()
    end

    function w:Refresh()
        local size = self.opts.fontSize
        if size == "medium" or size == "large" then
            UI.Style.SetText(text, "body", "grey")
        else
            UI.Style.SetText(text, "small", "grey")
        end
        text:SetText((K.Label(self.opts):gsub("^%s+", "")))
        Measure()
    end

    return K.Finish(w)
end
