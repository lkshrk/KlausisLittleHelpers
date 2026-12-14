local _, ns = ...
local UI = ns.UI
local W, K = ns.Widgets, ns.Widgets.Kit

local OK_W = 36
local INSET = 6

function W.Input(parent, opts)
    local height = K.LABEL_H + K.ROW_H
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(height)
    frame:EnableMouse(true)
    local w = K.New(opts, frame, height)
    local label = UI.Style.Text(frame, "body")
    label:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    label:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    label:SetHeight(K.LABEL_H)
    label:SetWordWrap(false)

    local box = K.EditBox(frame)
    box:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -K.LABEL_H)
    box:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -K.LABEL_H)
    local okButton
    okButton = UI.Style.Button(box, { text = "OK", width = OK_W, template = "UIMenuButtonStretchTemplate", onClick = function()
        local text = box:GetText()
        w:Refresh()
        box:ClearFocus()
        w:Commit(text)
    end })
    okButton:SetPoint("RIGHT", box, "RIGHT", -1, 0)
    okButton:Hide()
    w.label, w.box, w.okButton, w.editBox = label, box, okButton, box

    local function Current()
        local value = w.opts.get and w.opts.get()
        if value == nil or value == false then return "" end
        return tostring(value)
    end

    local lastDirty
    local function UpdateOk()
        local dirty = w.enabled and box:GetText() ~= Current()
        if dirty == lastDirty then return end
        lastDirty = dirty
        okButton:SetShown(dirty)
        box:SetTextInsets(INSET, dirty and (OK_W + INSET) or INSET, 0, 0)
    end

    function w:LabelCut()
        return UI.IsCut(label, self.width)
    end

    function w:Refresh()
        label:SetText(K.Label(self.opts))
        box:SetText(Current())
        UpdateOk()
    end

    function w:Paint()
        K.Paint(self)
        box:SetEnabled(self.enabled)
        if not self.enabled then box:ClearFocus() end
        UpdateOk()
    end

    box:SetScript("OnTextChanged", UpdateOk)
    box:SetScript("OnEnterPressed", function(self)
        local text = self:GetText()
        w:Refresh()
        self:ClearFocus()
        w:Commit(text)
    end)
    box:SetScript("OnEscapePressed", function(self)
        w:Refresh()
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", function()
        if not okButton:IsMouseOver() then w:Refresh() end
    end)
    K.AddTooltip(w, frame, box)
    return K.Finish(w)
end
