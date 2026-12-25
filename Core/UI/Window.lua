local _, ns = ...
local UI = ns.UI

local DEFAULT_WIDTH = 850
local DEFAULT_HEIGHT = 590
local TITLE_HEIGHT = 40
local CLOSE_SIZE = 24
local CLOSE_PAD = 8
local GEAR_GAP = 4

local ANCHORS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local function InCombat()
    return _G.InCombatLockdown and _G.InCombatLockdown() and true or false
end

local function SavedPoint(opts)
    if not (opts.settingsKey and ns.GetSettings) then return nil end
    local p = ns.GetSettings(opts.settingsKey).windowPoint
    if type(p) == "table" and ANCHORS[p[1]] and ANCHORS[p[2]] and type(p[3]) == "number" and type(p[4]) == "number" then
        return p
    end
end

local function BuildClose(f)
    local hide = function() f:Hide() end
    if UI.Textures.Resolve("close") then
        return UI.IconButton(f.titleBar, { icon = "close", size = CLOSE_SIZE, onClick = hide })
    end
    local b = CreateFrame("Button", nil, f.titleBar, "UIPanelCloseButtonNoScripts")
    b:SetSize(CLOSE_SIZE, CLOSE_SIZE)
    b:SetScript("OnClick", hide)
    UI.SkinCloseButton(b)
    return b
end

local function Special(name, on)
    local list = _G.UISpecialFrames
    if not name or type(list) ~= "table" then return end
    for i = #list, 1, -1 do
        if list[i] == name then table.remove(list, i) end
    end
    if on then list[#list + 1] = name end
end

function UI.Window(opts)
    opts = opts or {}
    local P = UI.Palette
    local f = CreateFrame("Frame", opts.name, UIParent)
    f.width, f.height = opts.width or DEFAULT_WIDTH, opts.height or DEFAULT_HEIGHT
    f:SetSize(f.width, f.height)
    if opts.scale then f:SetScale(opts.scale) end
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    if opts.name and f.SetDontSavePosition then f:SetDontSavePosition(true) end
    if opts.alpha then
        f.fill = UI.PanelFill(f, "BACKGROUND", P.bg, opts.alpha)
        f.fill:SetAllPoints()
        UI.Border(f, 1, 1, 1, 0.15)
    else
        local backdrop = UI.Solid(f, "BACKGROUND", P.bg[1], P.bg[2], P.bg[3], 1)
        backdrop:SetAllPoints()
        UI.SkinReplaces(f, backdrop, UI.Border(f, 1, 1, 1, 0.15))
        UI.SkinWindow(f)
    end

    local titleHeight = opts.titleHeight or TITLE_HEIGHT
    f.titleBar = CreateFrame("Frame", nil, f)
    f.titleBar.height = titleHeight
    f.titleBar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    f.titleBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    f.titleBar:SetHeight(titleHeight)
    f.titleBar:EnableMouse(true)
    f.titleBar:RegisterForDrag("LeftButton")
    local titleFill = UI.PanelFill(f.titleBar, "BACKGROUND", nil, opts.alpha)
    titleFill:SetAllPoints()
    local line = UI.Solid(f.titleBar, "BORDER", P.lineSoft[1], P.lineSoft[2], P.lineSoft[3], opts.alpha or 1)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", f.titleBar, "BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", f.titleBar, "BOTTOMRIGHT", 0, 0)
    f.title = UI.Style.Text(f.titleBar, "body")
    f.title:SetTextColor(P.text2[1], P.text2[2], P.text2[3])
    f.title:SetPoint("CENTER", f.titleBar, "CENTER", 0, 0)
    f.title:SetText(opts.title or "")
    f.close = BuildClose(f)
    if opts.closeTooltip then
        f.close:HookScript("OnEnter", function(self) UI.ShowTooltip(self, opts.closeTooltip) end)
        f.close:HookScript("OnLeave", function() UI.HideTooltip() end)
    end
    f.close:SetPoint("RIGHT", f.titleBar, "RIGHT", -CLOSE_PAD, 0)
    if opts.onSettings then
        f.settings = UI.SettingsButton(f.titleBar, CLOSE_SIZE, opts.onSettings)
        f.settings:SetPoint("RIGHT", f.close, "LEFT", -GEAR_GAP, 0)
    end

    f.body = CreateFrame("Frame", nil, f)
    f.body:SetPoint("TOPLEFT", f.titleBar, "BOTTOMLEFT", 0, 0)
    f.body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)

    function f:RestorePosition()
        self:ClearAllPoints()
        local p = SavedPoint(opts) or opts.defaultPoint
        if p then
            self:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        else
            self:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        end
    end
    --- Only for a window built with `alpha`.
    function f:SetGlass(alpha)
        self.fill:SetFillAlpha(alpha)
        titleFill:SetFillAlpha(alpha)
        line:SetColorTexture(P.lineSoft[1], P.lineSoft[2], P.lineSoft[3], alpha)
    end
    function f:Toggle()
        self:SetShown(not self:IsShown())
    end
    function f:SetTitle(text)
        self.title:SetText(text)
    end

    f.titleBar:SetScript("OnDragStart", function()
        if opts.onDragStart then opts.onDragStart() end
        f:StartMoving()
    end)
    function f:FinishDrag()
        self:StopMovingOrSizing()
        if opts.onDragStop then opts.onDragStop() end
        if not (opts.settingsKey and ns.GetSettings) then return end
        local point, _, relPoint, x, y = self:GetPoint(1)
        ns.GetSettings(opts.settingsKey).windowPoint = { point, relPoint, x, y }
    end
    f.titleBar:SetScript("OnDragStop", function() f:FinishDrag() end)
    f:RestorePosition()
    f:Hide()
    if opts.keyboard ~= false then
        f:RegisterEvent("PLAYER_REGEN_ENABLED")
        if opts.name then
            f:RegisterEvent("PLAYER_REGEN_DISABLED")
            if InCombat() then Special(opts.name, true) end
        end
    end
    f:SetScript("OnShow", function(self)
        if opts.keyboard ~= false and not InCombat() then
            self:EnableKeyboard(true)
            self:SetPropagateKeyboardInput(true)
        end
        if opts.onShow then opts.onShow() end
    end)
    if opts.keyboard ~= false then
    f:SetScript("OnEvent", function(self, event)
        -- In combat OnKeyDown is skipped, so the game's own Escape closes the window instead.
        Special(opts.name, event == "PLAYER_REGEN_DISABLED")
        if event == "PLAYER_REGEN_DISABLED" then return end
        if self:IsShown() then
            self:EnableKeyboard(true)
            self:SetPropagateKeyboardInput(true)
        else
            self:EnableKeyboard(false)
        end
    end)
    f:SetScript("OnKeyDown", function(self, key)
        if InCombat() then return end
        if key == "ESCAPE" then
            self:SetPropagateKeyboardInput(false)
            local handled = opts.onEscape and opts.onEscape()
            if handled ~= true then
                self:Hide()
            else
                C_Timer.After(0, function()
                    if not InCombat() and self:IsShown() then self:SetPropagateKeyboardInput(true) end
                end)
            end
        else
            self:SetPropagateKeyboardInput(true)
        end
    end)
    end
    f:SetScript("OnHide", function(self)
        if opts.keyboard ~= false and not InCombat() then self:EnableKeyboard(false) end
        if opts.onHide then opts.onHide() end
    end)
    return f
end
