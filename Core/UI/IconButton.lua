local _, ns = ...
local UI = ns.UI

local RING_SCALE = 0.82

local function Paint(b, hover)
    local disabled = not b:IsEnabled()
    local lit = (hover or b.pressed) and not disabled
    local r, g, bl, a = 1, 1, 1, 1
    if lit then
        if b.color then r, g, bl = b.color[1], b.color[2], b.color[3] else r, g, bl = UI.Accent() end
    else
        if b.idleColor then r, g, bl = b.idleColor[1], b.idleColor[2], b.idleColor[3] end
        a = b.idleAlpha or 1
    end
    b.icon:SetVertexColor(r, g, bl, 1)
    b.icon:SetAlpha(disabled and UI.DISABLED_ALPHA or a)
    if b.ring then b.ring:SetDesaturated(disabled) end
end

local function Repaint(b)
    Paint(b, b:IsMouseOver())
end

local function PlaceIcon(b)
    local x, y, px = 0, 0, b.iconSize
    if b.dotted then
        px = UI.Textures.DOT
    elseif b.iconName then
        px = UI.Textures.DrawSize(b.iconName, b.iconSize)
        x, y = UI.Textures.GlyphOffset(b.iconName, px)
    end
    b.icon:SetSize(px, px)
    b.icon:ClearAllPoints()
    b.icon:SetPoint("CENTER", b, "CENTER", x, y)
end

local function SetTexture(b, name)
    local ok = name and UI.Textures.Apply(b.icon, name)
    b.iconName = ok and name or nil
    b.dotted = name and b.dot and not ok or false
    if b.dotted then UI.Textures.Dot(b.icon) end
    b.icon:SetShown((ok or b.dotted) and true or false)
    PlaceIcon(b)
end

function UI.IconButton(parent, opts)
    opts = opts or {}
    local size = opts.size or 20
    local b = CreateFrame("Button", nil, parent)
    b.width, b.height = size, size
    b:SetSize(size, size)
    b.color = opts.color
    b.idleColor, b.idleAlpha, b.dot = opts.idleColor, opts.idleAlpha, opts.dot
    b:SetMotionScriptsWhileDisabled(true)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.iconSize = opts.iconSize or (size - 6)
    SetTexture(b, opts.icon)
    if opts.round then
        b.ring = b:CreateTexture(nil, "OVERLAY")
        UI.Textures.Apply(b.ring, "ring")
        local ring = size * RING_SCALE
        b.ring:SetSize(ring, ring)
        b.ring:SetPoint("CENTER", b, "CENTER", 0, 0)
    end

    function b:SetIcon(name)
        SetTexture(self, name)
        Repaint(self)
    end
    function b:SetIconFile(file)
        self.iconName, self.dotted = nil, false
        self.icon:SetTexture(file)
        UI.Textures.CropIcon(self.icon)
        self.icon:Show()
        PlaceIcon(self)
        Repaint(self)
    end
    function b:SetActive(on)
        self:SetEnabled(on)
        Repaint(self)
    end
    function b:SetPressed(on)
        self.pressed = on and true or false
        Repaint(self)
    end
    function b:SetIconSize(px)
        self.iconSize = px
        PlaceIcon(self)
    end
    function b:SetIdle(color, alpha)
        self.idleColor, self.idleAlpha = color, alpha
        Repaint(self)
    end

    function b:SetColor(r, g, bl)
        self.color = { r, g, bl }
        Repaint(self)
    end

    b:SetScript("OnEnter", function(self)
        Paint(self, true)
        local tip = opts.tooltip
        if type(tip) == "function" then tip = tip() end
        if type(tip) == "table" then UI.ShowLinesTooltip(self, tip)
        elseif tip and tip ~= "" then UI.ShowTooltip(self, tip) end
    end)
    b:SetScript("OnLeave", function(self)
        Paint(self, false)
        UI.HideTooltip()
    end)
    b:SetScript("OnClick", function(self)
        if opts.onClick then opts.onClick(self) end
    end)
    Paint(b, false)
    b.OnLooksChanged = Repaint
    UI.OnLooksChanged(b)
    if opts.skin then UI.SkinButton(b, { "icon" }) end
    return b
end

local SETTINGS_TIP = { { left = "Settings", gold = true }, { left = "Opens the settings for what you see here.", grey = true } }

function UI.SettingsButton(parent, size, onClick, tooltip)
    local b = UI.IconButton(parent, { icon = "gear", size = size, tooltip = tooltip or SETTINGS_TIP, onClick = function() onClick() end })
    b:HookScript("OnHide", function(self)
        if GameTooltip:IsOwned(self) then self:GetScript("OnLeave")(self) end
    end)
    return b
end
