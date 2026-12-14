local _, ns = ...
local UI = ns.UI

local W = {}
ns.Widgets = W

local CONFIRM_POPUP = "KLH_OPTIONS_CONFIRM"
local DEFAULT_WIDTH = 200
local TEXT_PAD = 4
local NOTE_GAP = 8
local SWITCH_GAP = 8
local PLAIN = { 1, 1, 1 }

local K = { ROW_H = 24, LABEL_H = 18 }
W.Kit = K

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

function Widget:SetWidth(width)
    self.width = width
    self.frame:SetWidth(width)
    if self.Layout then self:Layout(width) end
end

function Widget:Width()
    return self.shownWidth or self.width
end

function Widget:Height()
    return self.height
end

function Widget:SetEnabled(on)
    self.enabled = on and true or false
    self:Paint()
end

function Widget:SetDim(on)
    self.dim = on and true or false
    self:Paint()
end

function Widget:Alpha()
    return (self.enabled and not self.dim) and 1 or UI.DISABLED_ALPHA
end

function Widget:Paint()
    self.frame:SetAlpha(self:Alpha())
end
K.Paint = Widget.Paint

function Widget:Refresh() end

function Widget:LabelCut()
    return false
end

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

function K.AddTooltip(widget, ...)
    for i = 1, select("#", ...) do
        local region = select(i, ...)
        region:HookScript("OnEnter", function(self) UI.ShowLinesTooltip(self, K.TipLines(widget.opts)) end)
        region:HookScript("OnLeave", function() UI.HideTooltip() end)
    end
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

function K.EditBox(parent)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetHeight(K.ROW_H)
    box:SetAutoFocus(false)
    UI.Style.SetText(box, "body")
    box:SetTextInsets(6, 6, 0, 0)
    K.Surface(box)
    UI.SkinEditBox(box)
    return box
end

local function Plain(text)
    return ns.StripColors and ns.StripColors(text) or text
end

local function SwitchLines(w)
    local toggle = w.opts.toggle
    local lines = { { left = (w.on and "Switch off " or "Switch on ") .. Plain(K.Label(w.opts)), gold = true },
        { left = w.on and "It is on." or "It is off.", grey = true } }
    local desc = toggle and K.Desc(toggle)
    if desc then lines[#lines + 1] = { left = desc, grey = true } end
    return lines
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
    local switch = UI.IconButton(frame, {
        icon = "toggleOn", size = 16, iconSize = 14, dot = true, color = PLAIN,
        tooltip = function() return SwitchLines(w) end,
        onClick = function()
            local toggle = w.opts.toggle
            if toggle and not toggle.disabled() then w:Commit(not w.on, toggle) end
        end,
    })
    switch:SetPoint("RIGHT", frame, "RIGHT", -L.ROW_GAP, 0)
    w.label, w.note, w.rule, w.switch, w.on = label, note, rule, switch, true

    function w:Layout(width)
        local room = width - L.LABEL_X - L.ROW_GAP - (switch:IsShown() and switch:GetWidth() + SWITCH_GAP or 0)
        local used = math.min(UI.TextWidth(label), math.max(1, room))
        label:SetWidth(used)
        local left = room - used - NOTE_GAP
        self.noteCut = left < UI.TextWidth(note)
        note:SetWidth(math.max(1, left))
        note:SetShown(left > 0 and (self.opts.note or "") ~= "")
    end

    function w:Refresh()
        local toggle = self.opts.toggle
        label:SetText(K.Label(self.opts))
        note:SetText(self.opts.note or "")
        self.on = toggle == nil or (toggle.get() and true or false)
        switch:SetShown(toggle ~= nil)
        if toggle then
            switch:SetIcon(self.on and "toggleOn" or "toggleOff")
            switch:SetIdle(PLAIN, self.on and 1 or UI.IDLE_ALPHA)
            switch:SetActive(not toggle.disabled())
        end
        self:Layout(self.width)
        self:Paint()
    end

    function w:Paint()
        UI.Style.SetColor(label, (self.opts.note or not self.on) and "grey" or "gold")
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
        local shown = K.Label(w.opts) ~= ""
        w.height = shown and math.ceil(text:GetStringHeight() or 0) + TEXT_PAD or 0
        frame:SetHeight(math.max(1, w.height))
    end

    function w:Layout(width)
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
        text:SetText(K.Label(self.opts))
        Measure()
    end

    return K.Finish(w)
end
