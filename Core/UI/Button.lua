local _, ns = ...
local UI = ns.UI

local DEFAULT_HEIGHT = 26
local TEXT_PAD = 24
local ICON_PAD = 20
local ICON_SIZE = 14
local ICON_GAP = 4
local DARK = { 0.027, 0.039, 0.051 }

local function Tint(b)
    if b.color then return b.color[1], b.color[2], b.color[3] end
    return UI.Accent()
end

local function Paint(b, hover)
    local P = UI.Palette
    local disabled = not b:IsEnabled()
    if b.variant == "window" then
        local r, g, bl = UI.Accent()
        if disabled then
            b.label:SetAlpha(0.3)
            b.icon:SetAlpha(0.3)
            b.border:SetColor(1, 1, 1, 0.1)
            return
        end
        local alpha = (hover or b.selected) and 1 or 0.7
        b.label:SetAlpha(alpha)
        b.icon:SetAlpha(alpha)
        if b.selected then b.bg:SetColorTexture(r, g, bl, 0.35) else b.bg:SetColorTexture(0, 0, 0, 0.5) end
        if hover or b.selected then b.border:SetColor(r, g, bl, 0.6) else b.border:SetColor(1, 1, 1, 0.25) end
        return
    end
    local alpha = disabled and 0.35 or 1
    local lr, lg, lb
    if b.variant == "primary" then
        local r, g, bl = Tint(b)
        if (hover or b.pressed) and not disabled then
            b.bg:SetColorTexture(r, g, bl, 1)
            b.border:SetColor(r, g, bl, 1)
            lr, lg, lb = DARK[1], DARK[2], DARK[3]
        else
            b.bg:SetColorTexture(r, g, bl, 0.16)
            b.border:SetColor(r, g, bl, 0.6)
            lr, lg, lb = r, g, bl
        end
        if disabled then b.border:SetColor(P.line[1], P.line[2], P.line[3], 1) end
    else
        local r, g, bl = UI.Accent()
        if b.pressed and not disabled then
            lr, lg, lb = r, g, bl
            b.border:SetColor(r, g, bl, 1)
        else
            local lit = hover and not disabled
            local c = lit and P.text or P.text2
            lr, lg, lb = c[1], c[2], c[3]
            local edge = lit and b.hoverBorder
            local e = edge or P.line
            b.border:SetColor(e[1], e[2], e[3], (UI.Skinned() and not edge) and 0 or 1)
        end
    end
    b.label:SetTextColor(lr, lg, lb, 1)
    b.label:SetAlpha(alpha)
    b.icon:SetVertexColor(lr, lg, lb, 1)
    b.icon:SetAlpha(alpha)
end

local function Repaint(b)
    Paint(b, b:IsMouseOver())
end

local function Layout(b)
    b.label:SetWidth((b.autoWidth or b.variant == "window") and 0 or math.max(0, b.width - TEXT_PAD - (b.iconName and ICON_PAD or 0)))
    b.label:ClearAllPoints()
    b.icon:ClearAllPoints()
    if b.iconName then
        local total = ICON_SIZE + ICON_GAP + b.label:GetStringWidth()
        b.icon:SetPoint("LEFT", b, "CENTER", -total / 2, 0)
        b.label:SetPoint("LEFT", b.icon, "RIGHT", ICON_GAP, 0)
    else
        b.label:SetPoint("CENTER")
    end
end

local function Fit(b)
    if not b.autoWidth then return end
    b.width = b.label:GetStringWidth() + TEXT_PAD + (b.iconName and ICON_PAD or 0)
    b:SetWidth(b.width)
end

local function Refresh(b)
    Fit(b)
    Layout(b)
    Repaint(b)
end

local function Methods(b)
    function b:OnSkinned()
        Repaint(self)
    end
    b.OnLooksChanged = b.OnSkinned
    function b:SetText(text)
        self.label:SetText(text)
        if self.variant == "window" then
            Fit(self)
            if self.iconName then
                local total = ICON_SIZE + ICON_GAP + self.label:GetStringWidth()
                self.icon:ClearAllPoints()
                self.icon:SetPoint("LEFT", self, "CENTER", -total / 2, 0)
            end
        else
            Refresh(self)
        end
    end
    function b:SetIcon(name)
        self.iconName = name
        if name and UI.Textures.Apply(self.icon, name) then self.icon:Show() else self.iconName = nil; self.icon:Hide() end
        Refresh(self)
    end
    function b:SetColor(r, g, bl)
        self.color = { r, g, bl }
        Repaint(self)
    end
    function b:SetActive(on)
        self:SetEnabled(on)
        Repaint(self)
    end
    function b:SetPressed(on)
        self.pressed = on and true or false
        self.selected = on and true or nil
        Repaint(self)
    end
    function b:SetSelected(on)
        self:SetPressed(on)
    end
end

function UI.Button(parent, opts)
    opts = opts or {}
    local b = CreateFrame("Button", nil, parent)
    b.variant = (opts.variant == "primary" or opts.variant == "window") and opts.variant or "plain"
    b.color = opts.color
    b.fill, b.hoverBorder = opts.fill, opts.hoverBorder
    b.autoWidth = opts.width == nil
    b.height = opts.height or (b.variant == "window" and 22 or DEFAULT_HEIGHT)
    b.width = opts.width
    b:SetMotionScriptsWhileDisabled(true)
    b.bg = UI.Solid(b, "BACKGROUND", 0, 0, 0, 0)
    b.bg:SetAllPoints()
    if b.variant == "plain" then
        if b.fill then b.bg:SetColorTexture(b.fill[1], b.fill[2], b.fill[3], b.fill[4] or 1) else b.bg:Hide() end
    end
    b.art = CreateFrame("Frame", nil, b)
    b.art:SetAllPoints()
    b.border = UI.Border(b.variant == "window" and b or b.art, 1, 1, 1, 1)
    b.icon = b.art:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(ICON_SIZE, ICON_SIZE)
    b.icon:Hide()
    b.label = UI.Font(b.art, 12, 1, 1, 1)
    b.label:SetWordWrap(false)
    b.label:SetText(opts.text or "")
    Methods(b)
    UI.OnLooksChanged(b)
    if opts.icon then b:SetIcon(opts.icon) end
    Fit(b)
    b:SetSize(b.width or 0, b.height)
    Layout(b)
    if b.variant == "plain" or (b.variant == "window" and opts.skin) then UI.SkinButton(b) end
    Repaint(b)

    b:SetScript("OnEnter", function(self)
        Paint(self, true)
        local tip = opts.tooltip
        if type(tip) == "function" then tip = tip(self) end
        if tip and tip ~= "" then UI.ShowTooltip(self, tip) end
    end)
    b:SetScript("OnLeave", function(self)
        Paint(self, false)
        UI.HideTooltip()
    end)
    b:SetScript("OnClick", function(self, ...)
        if opts.onClick then opts.onClick(self, ...) end
    end)
    return b
end
