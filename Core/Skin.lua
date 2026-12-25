local _, ns = ...
local UI = ns.UI

local skin, registered, subscribedTo
local pending, queued = {}, {}
local looksFns, looksTargets = {}, setmetatable({}, { __mode = "k" })
local replaced, borderedByEUI = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local BORDERED = { Shell = true, Panel = true, Button = true, EditBox = true, Dropdown = true }
local fonts = setmetatable({}, { __mode = "k" })
local tabs, tabSelected = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local TEMPLATE_ART = { "Left", "Middle", "Right" }

local baseAccent = UI.Accent

function UI.Accent()
    if skin and skin.GetAccentColor then return skin.GetAccentColor() end
    return baseAccent()
end

function UI.Skinned()
    return skin ~= nil
end

function UI.SkinMedia(rel)
    if skin then return "Interface\\AddOns\\EllesmereUI\\media\\" .. rel end
end

local function Report(good, err)
    if not good and type(_G.geterrorhandler) == "function" then _G.geterrorhandler()(err) end
end

local function PaintTab(button)
    local on = tabSelected[button] and true or false
    if skin.SetTabSelection then
        skin.SetTabSelection(button, on)
    else
        button.isSelected = on
        skin.Tab(button)
    end
end

local function Apply(kind, frame, opts)
    local fn = skin and skin[kind]
    local good, err = false, nil
    if fn then good, err = pcall(fn, frame, opts) end
    if kind == "Tab" and not good then
        if fn then Report(good, err) end
        return Apply("Button", frame, opts)
    end
    if good and BORDERED[kind] and not (type(opts) == "table" and opts.noBorder) then
        borderedByEUI[frame] = true
        for _, part in ipairs(replaced[frame] or {}) do part:Hide() end
    end
    if good and kind == "Tab" then
        tabs[frame] = true
        -- UIPanelButtonTemplate sets these textures again on show and click; alpha survives that.
        for _, k in ipairs(TEMPLATE_ART) do
            if frame[k] then frame[k]:SetAlpha(0) end
        end
        -- EUI draws its own label; region alpha, unlike the text colour it clears, survives font object swaps.
        local label = frame.Text or (frame.GetFontString and frame:GetFontString())
        if label then label:SetAlpha(0) end
        if frame.UnlockHighlight then frame:UnlockHighlight() end
        Report(pcall(PaintTab, frame))
    end
    if type(frame.OnSkinned) == "function" then frame:OnSkinned() end
end

local function Skin(kind, frame, opts)
    if skin then
        Apply(kind, frame, opts)
    elseif registered then
        local kinds = queued[frame]
        if not kinds then kinds = {}; queued[frame] = kinds end
        if kinds[kind] then return end
        kinds[kind] = true
        pending[#pending + 1] = { kind, frame, opts }
    end
end

local function FireLooks()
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
    local path = skin.GetFont and skin.GetFont()
    if not path then return end
    local _, size, flags = fs:GetFont()
    fs:SetFont(path, size or 12, flags or "")
end

--- EUI's UI font at the string's own size and flags; EUI resolves its font once per session, so no re-font on looks changes.
function UI.SkinFont(fs)
    if skin then
        Report(pcall(Refont, fs))
    elseif registered then
        fonts[fs] = true
    end
end

local function SkinPanelColor()
    if skin and skin.GetPanelColor then return skin.GetPanelColor() end
end

function UI.PanelColor()
    local r, g, b, a = SkinPanelColor()
    if r then return r, g, b, a or 1 end
    local p = UI.Palette.panel
    return p[1], p[2], p[3], p[4] or 1
end

--- fallback { r, g, b [, a] } (default the palette panel) shows without the skin, else EUI's panel colour; alpha, if set, wins in both.
function UI.PanelFill(parent, layer, fallback, alpha)
    local tex = parent:CreateTexture(nil, layer or "BACKGROUND")
    local c = fallback or UI.Palette.panel
    function tex.OnLooksChanged(self)
        local r, g, b, a = SkinPanelColor()
        if not r then r, g, b, a = c[1], c[2], c[3], c[4] end
        self:SetColorTexture(r, g, b, alpha or a or 1)
    end
    function tex.SetFillAlpha(self, value)
        alpha = value
        self:OnLooksChanged()
    end
    tex:OnLooksChanged()
    UI.OnLooksChanged(tex)
    return tex
end

--- parts: the frame's own regions or UI.Border objects; they hide once an EUI skin that borders the frame applies.
function UI.SkinReplaces(frame, ...)
    local parts = replaced[frame] or {}
    replaced[frame] = parts
    for i = 1, select("#", ...) do
        local part = select(i, ...)
        parts[#parts + 1] = part
        if borderedByEUI[frame] then part:Hide() end
    end
end

function UI.IsSkinBordered(frame)
    return borderedByEUI[frame] == true
end

function UI.SkinWindow(frame)
    Skin("Shell", frame)
end

function UI.SkinCloseButton(button)
    Skin("CloseButton", button)
end

function UI.SkinButton(button, keepKeys)
    Skin("Button", button, keepKeys)
end

function UI.SkinEditBox(box)
    Skin("EditBox", box)
end

function UI.SkinPanel(frame, opts)
    Skin("Panel", frame, opts)
end

function UI.SkinInset(frame)
    Skin("Inset", frame)
end

function UI.SkinPageButton(button, arrow)
    Skin("PageButton", button, arrow)
end

function UI.SkinBarFill(bar, flat)
    Skin("ApplyBarFill", bar, flat)
end

function UI.SkinCheckbox(box, opts)
    Skin("Checkbox", box, opts)
end

--- A button skinned as an EUI tab instead of a button; UI.SetTabSelected marks the selected one.
function UI.SkinTab(button)
    Skin("Tab", button)
end

function UI.SetTabSelected(button, on)
    tabSelected[button] = on and true or false
    if skin and tabs[button] then Report(pcall(PaintTab, button)) end
end

function UI.IsSkinnedTab(button)
    return tabs[button] == true
end

function UI.SkinDropdown(button)
    Skin("Dropdown", button)
end

local eui = _G.EllesmereUI
if type(eui) == "table" and type(eui.RegisterSkin) == "function" then
    registered = true
    eui.RegisterSkin("KlausisLittleHelpers", function(S)
        skin = S
        local list = pending
        pending, queued = {}, {}
        for _, p in ipairs(list) do Apply(p[1], p[2], p[3]) end
        local strings = fonts
        fonts = setmetatable({}, { __mode = "k" })
        for fs in pairs(strings) do Report(pcall(Refont, fs)) end
        if type(S.OnLooksChanged) == "function" and subscribedTo ~= S then
            subscribedTo = S
            S.OnLooksChanged(function() if skin == S then FireLooks() end end)
        end
        FireLooks()
    end)
end
