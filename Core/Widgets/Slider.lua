local _, ns = ...
local UI = ns.UI
local W, K = ns.Widgets, ns.Widgets.Kit

local TRACK_H = 4
local THUMB_W, THUMB_H = 8, 14

local function Trim(n)
    local s = ("%.2f"):format(n):gsub("0+$", ""):gsub("%.$", "")
    return s
end

local function FormatValue(value, isPercent)
    if isPercent then return Trim(value * 100) .. "%" end
    return Trim(value)
end

function W.Slider(parent, opts)
    local w
    local row = K.Row(parent, { reason = function() return w:Reason() end })
    w = K.New(opts, row, K.ROW_H)
    local label = row.label

    local valueText = K.EditBox(row.face)
    valueText:SetPoint("RIGHT", row.face, "RIGHT", 0, 0)
    valueText:SetWidth(K.VALUE_W)
    valueText:SetTextInsets(4, 4, 0, 0)
    valueText:SetJustifyH("CENTER")

    local slider = CreateFrame("Slider", nil, row.face)
    slider:SetOrientation("HORIZONTAL")
    slider:SetPoint("LEFT", row.face, "LEFT", 0, 0)
    slider:SetSize(K.TRACK_W, K.FACE_H)
    if slider.SetMotionScriptsWhileDisabled then slider:SetMotionScriptsWhileDisabled(true) end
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
    w.row, w.label, w.slider, w.valueText, w.editBox = row, label, slider, valueText, valueText
    w.track, w.fill, w.thumb = track, fill, thumb

    local function Value()
        local range = w.opts.range or {}
        return tonumber(w.opts.get and w.opts.get()) or range.min or 0
    end

    row:SetTip(function() return K.TipLines(w.opts) end)

    function w:Refresh()
        local range = self.opts.range or {}
        local min, max, step = range.min or 0, range.max or 100, range.step or 0
        local value = Value()
        label:SetText(K.Label(self.opts))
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
        slider:SetEnabled(self:Live())
        valueText:SetEnabled(self:Live())
        K.MouseWhileLive(self, slider, valueText)
        if not self:Live() then valueText:ClearFocus() end
        local r, g, b = UI.Accent()
        track:SetColorTexture(r, g, b, UI.TRACK_ALPHA)
        fill:SetColorTexture(r, g, b, 1)
        thumb:SetColorTexture(r, g, b, 1)
    end

    UI.OnLooksChanged(w)

    slider:SetScript("OnValueChanged", function(_, value)
        if w.refreshing then return end
        if w:Live() then w:Commit(value) else w:Refresh() end
    end)
    valueText:SetScript("OnEnterPressed", function(self)
        local text = self:GetText():gsub("%%", "")
        local typed = tonumber(text)
        w:Refresh()
        self:ClearFocus()
        if not typed or not w:Live() then return end
        if (w.opts.range or {}).isPercent then typed = typed / 100 end
        w:Commit(typed)
    end)
    valueText:SetScript("OnEscapePressed", function(self)
        w:Refresh()
        self:ClearFocus()
    end)
    valueText:SetScript("OnEditFocusLost", function() w:Refresh() end)
    K.RowHover(row, slider, valueText)
    return K.Finish(w)
end
