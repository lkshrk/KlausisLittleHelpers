local _, ns = ...
local UI = ns.UI
local W, K = ns.Widgets, ns.Widgets.Kit

local VALUE_W = 48
local GAP = 8
local TRACK_H = 4
local THUMB_W, THUMB_H = 8, 14
local MIN_TRACK = 60

local function Trim(n)
    local s = ("%.2f"):format(n):gsub("0+$", ""):gsub("%.$", "")
    return s
end

local function FormatValue(value, isPercent)
    if isPercent then return Trim(value * 100) .. "%" end
    return Trim(value)
end

function W.Slider(parent, opts)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(K.ROW_H)
    frame:EnableMouse(true)
    local w = K.New(opts, frame, K.ROW_H)
    local label = UI.Style.Text(frame, "body")
    label:SetPoint("LEFT", frame, "LEFT", 0, 0)
    label:SetWordWrap(false)

    local valueText = K.EditBox(frame)
    valueText:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    valueText:SetWidth(VALUE_W)
    valueText:SetTextInsets(4, 4, 0, 0)
    valueText:SetJustifyH("CENTER")

    local slider = CreateFrame("Slider", nil, frame)
    slider:SetOrientation("HORIZONTAL")
    slider:SetPoint("LEFT", label, "RIGHT", GAP, 0)
    slider:SetPoint("RIGHT", valueText, "LEFT", -GAP, 0)
    slider:SetHeight(K.ROW_H)
    if slider.SetMotionScriptsWhileDisabled then slider:SetMotionScriptsWhileDisabled(true) end
    slider:EnableMouseWheel(true)
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", slider, "LEFT", 0, 0)
    track:SetPoint("RIGHT", slider, "RIGHT", 0, 0)
    track:SetHeight(TRACK_H)
    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(THUMB_W, THUMB_H)
    slider:SetThumbTexture(thumb)
    local fill = slider:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("LEFT", track, "LEFT", 0, 0)
    fill:SetPoint("RIGHT", thumb, "CENTER", 0, 0)
    fill:SetHeight(TRACK_H)
    w.label, w.slider, w.valueText, w.editBox = label, slider, valueText, valueText
    w.track, w.fill, w.thumb = track, fill, thumb

    local function Value()
        local range = w.opts.range or {}
        return tonumber(w.opts.get and w.opts.get()) or range.min or 0
    end

    local function Room(width)
        return math.max(1, width - VALUE_W - GAP - GAP - MIN_TRACK)
    end

    function w:Layout(width)
        label:SetWidth(math.max(1, math.min(UI.TextWidth(label), Room(width))))
    end

    function w:LabelCut()
        return UI.IsCut(label, Room(self.width))
    end

    function w:Refresh()
        local range = self.opts.range or {}
        local min, max, step = range.min or 0, range.max or 100, range.step or 0
        local value = Value()
        label:SetText(K.Label(self.opts))
        self:Layout(self.width)
        self.refreshing = true
        slider:SetMinMaxValues(min, max)
        slider:SetValueStep(step > 0 and step or 0)
        if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(step > 0) end
        slider:SetValue(value)
        self.refreshing = false
        valueText:SetText(FormatValue(value, range.isPercent))
    end

    function w:Paint()
        K.Paint(self)
        slider:SetEnabled(self.enabled)
        valueText:SetEnabled(self.enabled)
        if not self.enabled then valueText:ClearFocus() end
        local r, g, b = UI.Accent()
        track:SetColorTexture(r, g, b, UI.TRACK_ALPHA)
        fill:SetColorTexture(r, g, b, 1)
        thumb:SetColorTexture(r, g, b, 1)
    end

    UI.OnLooksChanged(w)

    slider:SetScript("OnValueChanged", function(_, value)
        if not w.refreshing then w:Commit(value) end
    end)
    slider:SetScript("OnMouseWheel", function(_, delta)
        if not w.enabled then return end
        local range = w.opts.range or {}
        local step = range.bigStep or range.step or 0
        if step <= 0 then step = ((range.max or 100) - (range.min or 0)) / 100 end
        w:Commit(Value() + delta * step)
    end)
    valueText:SetScript("OnEnterPressed", function(self)
        local text = self:GetText():gsub("%%", "")
        local typed = tonumber(text)
        w:Refresh()
        self:ClearFocus()
        if not typed then return end
        if (w.opts.range or {}).isPercent then typed = typed / 100 end
        w:Commit(typed)
    end)
    valueText:SetScript("OnEscapePressed", function(self)
        w:Refresh()
        self:ClearFocus()
    end)
    valueText:SetScript("OnEditFocusLost", function() w:Refresh() end)
    K.AddTooltip(w, frame, slider, valueText)
    return K.Finish(w)
end
