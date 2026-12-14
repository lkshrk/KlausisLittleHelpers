local _, ns = ...
local UI = ns.UI
local W, K = ns.Widgets, ns.Widgets.Kit

local BOX = 14
local GAP = 6
local END = 4

function W.Checkbox(parent, opts)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(K.ROW_H)
    local w = K.New(opts, frame, K.ROW_H)
    local hit = CreateFrame("Button", nil, frame)
    hit:SetPoint("LEFT", frame, "LEFT", 0, 0)
    hit:SetHeight(K.ROW_H)
    if hit.SetMotionScriptsWhileDisabled then hit:SetMotionScriptsWhileDisabled(true) end
    local wash = UI.HoverWash(hit, { manual = true })
    local box = CreateFrame("Frame", nil, hit)
    box:SetSize(BOX, BOX)
    box:SetPoint("LEFT", hit, "LEFT", 0, 0)
    K.Surface(box)
    local check = box:CreateTexture(nil, "OVERLAY")
    check:SetPoint("CENTER", box, "CENTER", 0, 0)
    local label = UI.Style.Text(hit, "body")
    label:SetPoint("LEFT", box, "RIGHT", GAP, 0)
    label:SetWordWrap(false)
    w.hit, w.box, w.check, w.label, w.wash, w.checked = hit, box, check, label, wash, false

    local function Room(width)
        return math.max(1, width - BOX - GAP)
    end

    function w:Layout(width)
        local used = math.min(UI.TextWidth(label), Room(width))
        label:SetWidth(math.max(1, used))
        hit:SetWidth(math.min(width, BOX + GAP + used + END))
    end

    function w:LabelCut()
        return UI.IsCut(label, Room(self.width))
    end

    function w:Refresh()
        label:SetText(K.Label(self.opts))
        self.checked = self.opts.get and self.opts.get() and true or false
        check:SetShown(self.checked)
        self:Layout(self.width)
    end

    function w:Paint()
        K.Paint(self)
        hit:SetEnabled(self.enabled)
        if not self.enabled then wash:Hide() end
        UI.Textures.ApplyOrDot(check, "checkmark", UI.Layout.SMALL_ICON)
        check:SetVertexColor(UI.CheckColor())
    end

    hit:SetScript("OnClick", function()
        if w.enabled then w:Commit(not w.checked) end
    end)
    hit:SetScript("OnEnter", function(self)
        wash:SetShown(w.enabled)
        UI.ShowLinesTooltip(self, K.TipLines(w.opts))
    end)
    hit:SetScript("OnLeave", function()
        wash:Hide()
        UI.HideTooltip()
    end)
    hit:SetScript("OnHide", function() wash:Hide() end)
    UI.OnLooksChanged(w)
    return K.Finish(w)
end
