local _, ns = ...
local UI = ns.UI
local S = {}
UI.Style = S
S.SEP = " \194\183 "
local COLORS = {
    gold = { "NORMAL_FONT_COLOR", 1, 0.82, 0 },
    white = { "HIGHLIGHT_FONT_COLOR", 1, 1, 1 },
    grey = { "DISABLED_FONT_COLOR", 0.5, 0.5, 0.5 },
    green = { "GREEN_FONT_COLOR", 0.1, 1, 0.1 },
    red = { "RED_FONT_COLOR", 1, 0.1, 0.1 },
}

local ROLES = {
    title = { "GameFontNormalHuge", "gold", 20 },
    heading = { "GameFontNormalLarge", "gold", 16 },
    body = { "GameFontHighlight", "white", 12 },
    small = { "GameFontHighlightSmall", "white", 10 },
    count = { "NumberFontNormal", "white", 14 },
    plain = { "GameFontHighlight", "white", 12, client = true },
}
S.ROLES = ROLES

function S.Unpack(c)
    if type(c) ~= "table" then return nil end
    if c.r then return c.r, c.g, c.b end
    return c[1], c[2], c[3]
end

local function KnownColor(name)
    return name == "accent" or name == "warn" or COLORS[name] ~= nil
end

function S.Color(name)
    if name == "accent" then return UI.Accent() end
    if name == "warn" then return unpack(UI.Palette.warn) end
    local spec = COLORS[name] or COLORS.white
    local r, g, b = S.Unpack(_G[spec[1]])
    if r then return r, g, b end
    return spec[2], spec[3], spec[4]
end

function S.DifficultyColor(level)
    level = tonumber(level)
    if not level then return S.Color("gold") end
    local fn = _G.GetQuestDifficultyColor
    if type(fn) == "function" then
        local ok, c = pcall(fn, level)
        local r, g, b = S.Unpack(ok and c)
        if r then return r, g, b end
    end
    return S.Color("gold")
end

function S.QualityColor(quality)
    local secret = _G.issecretvalue and _G.issecretvalue(quality)
    local colors = _G.ITEM_QUALITY_COLORS
    local r, g, b = S.Unpack(not secret and type(quality) == "number" and type(colors) == "table" and colors[quality])
    if r then return r, g, b, true end
    r, g, b = S.Color("white")
    return r, g, b, false
end

local accentFonts = setmetatable({}, { __mode = "k" })
local watching
local function WatchAccent(fs, color)
    accentFonts[fs] = color == "accent" or nil
    if not watching and color == "accent" then
        watching = true
        UI.OnLooksChanged(function()
            for font in pairs(accentFonts) do font:SetTextColor(UI.Accent()) end
        end)
    end
end
local function SetFont(fs, spec, color)
    local obj = _G[spec[1]]
    if type(obj) == "table" then fs:SetFontObject(obj) else fs:SetFont(UI.FontPath(), spec[3], "") end
    fs:SetTextColor(S.Color(color))
    WatchAccent(fs, color)
    fs:SetJustifyH("LEFT")
    if spec.client then fs:SetFont(UI.ClientFontPath(), spec[3], "") else UI.ThemeFont(fs) end
    return fs
end

function S.SetText(fs, role, color)
    local spec = ROLES[role]
    assert(spec, "unknown text role " .. tostring(role))
    assert(color == nil or KnownColor(color), "unknown text colour " .. tostring(color))
    return SetFont(fs, spec, color or spec[2])
end

function S.SetSized(fs, role, size)
    S.SetText(fs, role)
    local path, _, flags = fs:GetFont()
    fs:SetFont(path or UI.FontPath(), size, flags or "")
    return fs
end

function S.SetColor(fs, color)
    assert(KnownColor(color), "unknown text colour " .. tostring(color))
    fs:SetTextColor(S.Color(color))
end

function S.Text(parent, role, color, layer)
    return S.SetText(parent:CreateFontString(nil, layer or "OVERLAY"), role, color)
end

function S.MatchFont(fs, source)
    local path, size, flags = source:GetFont()
    if path then fs:SetFont(path, size, flags) end
    return fs
end

function S.ButtonHooks(b, opts)
    b:HookScript("OnEnter", function(self)
        local tip = opts.tooltip
        if type(tip) == "function" then tip = tip(self) end
        if type(tip) == "table" then UI.ShowLinesTooltip(self, tip)
        elseif tip and tip ~= "" then UI.ShowTooltip(self, tip) end
    end)
    b:HookScript("OnLeave", function() UI.HideTooltip() end)
    b:SetScript("OnClick", function(self)
        if opts.onClick then opts.onClick(self) end
    end)
end

function S.ButtonFace(button)
    local face = CreateFrame("Frame", nil, button)
    face:SetAllPoints(button)
    button.faceFrame = face
    return face
end

-- A font string's own font is lost on every button state change; an owned font object keeps the theme's font.
local function ButtonFont(name, source)
    local base, make = _G[source], _G.CreateFont
    if type(base) ~= "table" or type(make) ~= "function" then return base end
    local font = _G[name]
    if type(font) ~= "table" then
        font = make(name)
        font:CopyFontObject(base)
        UI.ThemeFont(font)
    end
    return font
end

--- KLH's own flat look over a button's Blizzard art.
function UI.FlatButton(button)
    for _, region in ipairs({ button:GetRegions() }) do
        if region:GetObjectType() == "Texture" then region:SetAlpha(0) end
    end
    UI.Fill(button, "BACKGROUND", "raise"):SetAllPoints(button)
    UI.Edge(button, "edge")
    UI.HoverWash(button)
end

-- ADD keeps the white label under this fill readable.
local function PaintPressed(b)
    local on = b.pressed or false
    local fill = rawget(b, "pressedFill")
    if on and not fill then
        fill = CreateFrame("Frame", nil, b):CreateTexture(nil, "OVERLAY")
        fill:SetBlendMode("ADD")
        b.pressedFill = fill
    end
    if not fill then return end
    fill:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    local r, g, b2 = UI.Accent()
    fill:SetShown(on)
    fill:SetColorTexture(r, g, b2, UI.SELECTED_ALPHA)
end

function S.Button(parent, opts)
    local b = CreateFrame("Button", nil, parent, opts.template or "UIPanelButtonTemplate")
    b:SetSize(opts.width or 110, opts.height or 22)
    local normal, disable = ButtonFont("KLHButtonFont", "GameFontHighlight"), ButtonFont("KLHButtonDisabledFont", "GameFontDisable")
    if normal then
        b:SetNormalFontObject(normal)
        b:SetHighlightFontObject(normal)
    end
    if disable then b:SetDisabledFontObject(disable) end
    b:SetText(opts.text or "")
    b:SetMotionScriptsWhileDisabled(true)
    S.ButtonHooks(b, opts)
    function b:SetPressed(on)
        if self.pressed == nil then UI.OnLooksChanged(function() PaintPressed(b) end) end
        self.pressed = on and true or false
        PaintPressed(self)
        if on then self:LockHighlight() else self:UnlockHighlight() end
    end
    function b:SetActive(on)
        self:SetEnabled(on and true or false)
        local face = rawget(self, "faceFrame")
        if face then face:SetAlpha(on and 1 or UI.DISABLED_ALPHA) end
    end
    UI.FlatButton(b)
    return b
end

