local _, ns = ...
local UI = ns.UI
local W, K = ns.Widgets, ns.Widgets.Kit

local PAD = 24
local MIN_W = 96

function W.Action(parent, opts)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(K.ROW_H)
    local w = K.New(opts, frame, K.ROW_H)
    local button = UI.Style.Button(frame, { text = "", template = "UIMenuButtonStretchTemplate", onClick = function()
        if not w.enabled then return end
        local run = w.opts.run
        K.Ask(w.opts, nil, function() if run then run() end end)
    end })
    button:SetPoint("LEFT", frame, "LEFT", 0, 0)
    local label = button:GetFontString()
    if label then label:SetWordWrap(false) end
    w.button, w.label = button, label

    function w:Layout(width)
        local text = label and UI.TextWidth(label) or 0
        local used = math.min(width, math.max(MIN_W, text + PAD))
        self.shownWidth = used
        frame:SetWidth(used)
        button:SetWidth(used)
        if label then label:SetWidth(math.max(1, used - PAD)) end
    end

    function w:LabelCut()
        return label ~= nil and UI.TextWidth(label) + PAD > self.width + 0.5
    end

    function w:Refresh()
        button:SetText(K.Label(self.opts))
        self:Layout(self.width)
    end

    function w:Paint()
        frame:SetAlpha(self.dim and UI.DISABLED_ALPHA or 1)
        button:SetActive(self.enabled)
    end

    K.AddTooltip(w, button)
    return K.Finish(w)
end
