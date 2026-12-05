local _, ns = ...
local UI = ns.UI
local S = {}
UI.Style = S
local COLORS = {
    gold = { "NORMAL_FONT_COLOR", 1, 0.82, 0 },
    white = { "HIGHLIGHT_FONT_COLOR", 1, 1, 1 },
    grey = { "DISABLED_FONT_COLOR", 0.5, 0.5, 0.5 },
    green = { "GREEN_FONT_COLOR", 0.1, 1, 0.1 },
    red = { "RED_FONT_COLOR", 1, 0.1, 0.1 },
}

local FONT_SIZES = {
    GameFontNormalHuge = 20, GameFontNormalLarge = 16, GameFontHighlightLarge = 16, GameFontHighlightMedium = 14,
    GameFontHighlightMed2 = 14, GameFontNormalMed2 = 14, GameFontNormal = 12, GameFontHighlight = 12,
    GameFontDisable = 12, GameFontNormalSmall = 10, GameFontHighlightSmall = 10, GameFontDisableSmall = 10,
    QuestTitleFont = 18,
}

function S.Unpack(c)
    if type(c) ~= "table" then return nil end
    if c.r then return c.r, c.g, c.b end
    return c[1], c[2], c[3]
end

function S.Color(name)
    if name == "accent" then return UI.Accent() end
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
function S.SetFont(fs, object, color)
    local obj = _G[object]
    if type(obj) == "table" then fs:SetFontObject(obj) else fs:SetFont(UI.FontPath(), FONT_SIZES[object] or 12, "") end
    fs:SetTextColor(S.Color(color or "white"))
    WatchAccent(fs, color)
    fs:SetJustifyH("LEFT")
    UI.SkinFont(fs)
    return fs
end

function S.Font(parent, object, color, layer)
    return S.SetFont(parent:CreateFontString(nil, layer or "OVERLAY"), object, color)
end

local TEXT_ROLES = {
    title = { "GameFontNormalHuge", "gold" },
    ["section-title"] = { "GameFontNormalLarge", "gold" },
    body = { "GameFontHighlight", "white" },
    caption = { "GameFontHighlightSmall", "white" },
    muted = { "GameFontDisableSmall", "grey" },
    ["addon-body"] = { "GameFontHighlight", "white" },
    ["addon-caption"] = { "GameFontHighlightSmall", "white" },
}

function S.SetTextStyle(fs, role, object, color)
    local spec = TEXT_ROLES[role] or TEXT_ROLES.body
    return S.SetFont(fs, object or spec[1], color or spec[2])
end

function S.Text(parent, role, layer)
    return S.SetTextStyle(parent:CreateFontString(nil, layer or "OVERLAY"), role)
end

function S.Atlas(texture, name, r, g, b, a)
    if UI.Textures.Apply(texture, name) then return true end
    if r then texture:SetColorTexture(r, g, b, a or 1) end
    return false
end

function S.ButtonHooks(b, opts)
    b:HookScript("OnEnter", function(self)
        local tip = opts.tooltip
        if type(tip) == "function" then tip = tip(self) end
        if tip and tip ~= "" then UI.ShowTooltip(self, tip) end
    end)
    b:HookScript("OnLeave", function() UI.HideTooltip() end)
    b:SetScript("OnClick", function(self)
        if opts.onClick then opts.onClick(self) end
    end)
end

function S.Button(parent, opts)
    local b = CreateFrame("Button", nil, parent, opts.template or "UIPanelButtonTemplate")
    b:SetSize(opts.width or 110, opts.height or 22)
    local normal, highlight, disable = _G.GameFontNormal, _G.GameFontHighlight, _G.GameFontDisable
    if normal then b:SetNormalFontObject(normal) end
    if highlight then b:SetHighlightFontObject(highlight) end
    if disable then b:SetDisabledFontObject(disable) end
    b:SetText(opts.text or "")
    b:SetMotionScriptsWhileDisabled(true)
    S.ButtonHooks(b, opts)
    function b:SetPressed(on)
        self.pressed = on and true or false
        UI.SetTabSelected(self, on)
        if UI.IsSkinnedTab(self) then return end
        if on then self:LockHighlight() else self:UnlockHighlight() end
    end
    function b:SetActive(on)
        self:SetEnabled(on and true or false)
    end
    if opts.tab then UI.SkinTab(b) else UI.SkinButton(b) end
    return b
end

