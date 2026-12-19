local _, ns = ...
local UI = ns.UI
local W, K = ns.Widgets, ns.Widgets.Kit

local OK_W = 36
local INSET = 6

function W.Input(parent, opts)
    local w
    local row = K.Row(parent, { reason = function() return w:Reason() end })
    w = K.New(opts, row, K.ROW_H)
    local label = row.label

    local box = K.EditBox(row.face)
    box:SetPoint("LEFT", row.face, "LEFT", 0, 0)
    box:SetWidth(K.CONTROL_W)
    local Save
    local okButton = UI.Style.Button(box, { text = "OK", width = OK_W, template = "UIMenuButtonStretchTemplate", onClick = function()
        Save()
        box:ClearFocus()
    end })
    okButton:SetPoint("RIGHT", box, "RIGHT", -1, 0)
    okButton:Hide()
    w.row, w.label, w.box, w.okButton, w.editBox = row, label, box, okButton, box

    local function Current()
        local value = w.opts.get and w.opts.get()
        if value == nil or value == false then return "" end
        return tostring(value)
    end

    local function Key() return w.opts.id or w.opts.key or w end

    function Save()
        local text = box:GetText()
        if not w:Live() or text == Current() then return end
        K.Pending[Key()] = nil
        w:Refresh()
        w:Commit(text)
    end

    local function Revert()
        K.Pending[Key()] = nil
        w:Refresh()
    end

    local lastDirty
    local function UpdateOk()
        local dirty = w:Live() and box:GetText() ~= Current()
        if dirty == lastDirty then return end
        lastDirty = dirty
        okButton:SetShown(dirty)
        box:SetTextInsets(INSET, dirty and (OK_W + INSET) or INSET, 0, 0)
    end

    row:SetTip(function() return K.TipLines(w.opts) end)

    function w:Refresh()
        label:SetText(K.Label(self.opts))
        box:SetText(K.Pending[Key()] or Current())
        UpdateOk()
    end

    function w:Paint()
        K.Paint(self)
        box:SetEnabled(self:Live())
        K.MouseWhileLive(self, box)
        if not self:Live() then box:ClearFocus() end
        UpdateOk()
    end

    box:SetScript("OnTextChanged", UpdateOk)
    box:SetScript("OnEnterPressed", function(self)
        Save()
        self:ClearFocus()
    end)
    box:SetScript("OnEscapePressed", function(self)
        Revert()
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", function(self)
        if not self:IsVisible() then return Revert() end
        local text = self:GetText()
        K.Pending[Key()] = text ~= Current() and text or nil
    end)
    K.RowHover(row, box)
    return K.Finish(w)
end
