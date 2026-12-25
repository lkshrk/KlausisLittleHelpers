local _, ns = ...
local UI = ns.UI

local theme, subscribedTo, registered, baseShades
local looksFns, looksTargets = {}, setmetatable({}, { __mode = "k" })
local fonts = setmetatable({}, { __mode = "k" })
local LIFT = { bg = 0, panel = 0.02, raise = 0.04, lineSoft = 0.06, line = 0.105, edge = 0.18 }

local baseAccent = UI.Accent

local function Report(good, err)
    if not good and type(_G.geterrorhandler) == "function" then _G.geterrorhandler()(err) end
end

function UI.Accent()
    if theme and theme.GetAccentColor then return theme.GetAccentColor() end
    return baseAccent()
end

function UI.Themed()
    return theme ~= nil
end

local function ReadShades()
    local P = UI.Palette
    if not baseShades then
        baseShades = {}
        for name in pairs(LIFT) do baseShades[name] = { P[name][1], P[name][2], P[name][3] } end
    end
    local bg = theme.GetPanelColor and { theme.GetPanelColor() } or {}
    for name, lift in pairs(LIFT) do
        for i = 1, 3 do
            P[name][i] = bg[3] and bg[i] + (1 - bg[i]) * lift or baseShades[name][i]
        end
    end
end

local function FireLooks()
    Report(pcall(ReadShades))
    for _, fn in ipairs(looksFns) do Report(pcall(fn)) end
    local targets = {}
    for target in pairs(looksTargets) do targets[#targets + 1] = target end
    for _, target in ipairs(targets) do Report(pcall(target.OnLooksChanged, target)) end
end

--- target: a function, or a table whose OnLooksChanged method runs; each target is kept once.
function UI.OnLooksChanged(target)
    if type(target) == "table" then
        looksTargets[target] = true
        return
    end
    for _, fn in ipairs(looksFns) do
        if fn == target then return end
    end
    looksFns[#looksFns + 1] = target
end

local function Refont(fs)
    local path = theme.GetFont and theme.GetFont()
    if not path then return end
    local _, size, flags = fs:GetFont()
    fs:SetFont(path, size or 12, flags or "")
end

--- EUI resolves its font once per session, so there is no re-font on looks changes.
function UI.ThemeFont(fs)
    if theme then
        Report(pcall(Refont, fs))
    elseif registered then
        fonts[fs] = true
    end
end

--- shade: a background shade of UI.Palette by name; the texture follows it when the theme changes.
function UI.Fill(parent, layer, shade, alpha)
    assert(LIFT[shade], "unknown shade " .. tostring(shade))
    local tex = parent:CreateTexture(nil, layer or "BACKGROUND")
    function tex.OnLooksChanged(self)
        local c = UI.Palette[shade]
        self:SetColorTexture(c[1], c[2], c[3], alpha or 1)
    end
    function tex.SetFillAlpha(self, value)
        alpha = value
        self:OnLooksChanged()
    end
    tex:OnLooksChanged()
    UI.OnLooksChanged(tex)
    return tex
end

--- UI.Border in a background shade; the frame holds it, since looks targets are weak.
function UI.Edge(frame, shade, alpha)
    assert(LIFT[shade], "unknown shade " .. tostring(shade))
    local c = UI.Palette[shade]
    alpha = alpha or 1
    local border = UI.Border(frame, c[1], c[2], c[3], alpha)
    function border.OnLooksChanged(self)
        self:SetColor(c[1], c[2], c[3], alpha)
    end
    frame.themeEdge = border
    UI.OnLooksChanged(border)
    return border
end

local eui = _G.EllesmereUI
if type(eui) == "table" and type(eui.RegisterSkin) == "function" then
    registered = true
    eui.RegisterSkin("KlausisLittleHelpers", function(S)
        theme = S
        local strings = fonts
        fonts = setmetatable({}, { __mode = "k" })
        for fs in pairs(strings) do Report(pcall(Refont, fs)) end
        if type(S.OnLooksChanged) == "function" and subscribedTo ~= S then
            subscribedTo = S
            S.OnLooksChanged(function() if theme == S then FireLooks() end end)
        end
        FireLooks()
    end)
end
