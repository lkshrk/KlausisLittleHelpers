local _, ns = ...
local UI = ns.UI

local HEIGHT = 30
local TEXT_PAD = 28
local DEFAULT_DURATION = 2.4
local DEFAULT_BOTTOM = 22

function UI.Toast(parent, opts)
    opts = opts or {}
    local P = UI.Palette
    local t = CreateFrame("Frame", nil, parent)
    t.height = HEIGHT
    t.token = 0
    t:SetHeight(HEIGHT)
    t:SetFrameStrata("DIALOG")
    t:SetPoint("BOTTOM", parent, "BOTTOM", 0, opts.bottom or DEFAULT_BOTTOM)
    UI.Solid(t, "BACKGROUND", P.raise[1], P.raise[2], P.raise[3], 1):SetAllPoints()
    t.border = UI.Border(t, 1, 1, 1, 1)
    t.text = UI.Font(t, 13.5, P.text[1], P.text[2], P.text[3])
    t.text:SetPoint("CENTER", t, "CENTER", 0, 0)
    t:Hide()

    function t:Flash(text, r, g, b)
        if text == nil or text == "" then return end
        self.text:SetText(text)
        self.width = self.text:GetStringWidth() + TEXT_PAD
        self:SetWidth(self.width)
        self.tint = r and { r, g, b } or nil
        self:OnLooksChanged()
        self:Show()
        self.token = self.token + 1
        local token = self.token
        C_Timer.After(opts.duration or DEFAULT_DURATION, function()
            if self.token == token then self:Hide() end
        end)
    end
    function t:OnLooksChanged()
        local c = self.tint
        if c then self.border:SetColor(c[1], c[2], c[3], 1) else self.border:SetColor(UI.Accent()) end
    end
    UI.OnLooksChanged(t)
    function t:Dismiss()
        self.token = self.token + 1
        self:Hide()
    end

    return t
end
