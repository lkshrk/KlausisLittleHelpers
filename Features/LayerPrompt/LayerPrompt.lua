local _, ns = ...

local KEY = "LayerPrompt"
local TOAST_ADDON = "Blizzard_SocialToast"
local STRATA = "DIALOG"
local WIDTH, HEIGHT = 250, 50
-- Below the TOP -135 StaticPopup, which shares the DIALOG strata.
local DEFAULT = { point = "TOP", relPoint = "TOP", x = 0, y = -320 }

local LP = {}
ns.LayerPrompt = LP

local mover, hooked, watcher
local unlocked = false
local dragging = false

local function Settings()
    return ns.GetSettings(KEY)
end

local function Position()
    local pos = Settings().pos
    if type(pos) == "table" and pos.point then return pos end
    return DEFAULT
end

local function Mover()
    if mover then return mover end
    local frame = _G.CreateFrame("Frame", nil, _G.UIParent)
    frame:Hide()
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata(STRATA)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        if point then Settings().pos = { point = point, relPoint = relPoint, x = x, y = y } end
        LP.Apply()
    end)
    frame:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then LP.SetUnlocked(false) end
    end)
    local fill = ns.UI.Solid(frame, "BACKGROUND", 0.05, 0.05, 0.05, 0.85)
    fill:SetAllPoints()
    local r, g, b = ns.UI.Accent()
    local border = ns.UI.Border(frame, r, g, b, 1)
    ns.UI.SkinReplaces(frame, fill, border)
    ns.UI.OnLooksChanged(function() border:SetColor(ns.UI.Accent()) end)
    local label = ns.UI.Font(frame, 12)
    label:SetPoint("CENTER")
    label:SetText("Layer change prompt\nDrag to move, right-click to lock")
    ns.UI.SkinPanel(frame)
    mover = frame
    return frame
end

local function Place(frame)
    local pos = Position()
    frame:ClearAllPoints()
    frame:SetPoint(pos.point, _G.UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
end

function LP.Apply()
    local holder = Mover()
    if not unlocked then Place(holder) end
    local toast = _G.ShardTransferImminentFrame
    if not toast then return end
    toast:ClearAllPoints()
    toast:SetPoint("TOP", holder, "TOP", 0, 0)
    toast:SetFrameStrata(STRATA)
    local minimize = _G.ShardTransferImminentMinimizeButton
    if minimize then minimize:SetFrameStrata(STRATA) end
end

local function PromptShown()
    local toast = _G.ShardTransferImminentFrame
    return toast ~= nil and toast:IsShown() and true or false
end

local function SyncMover()
    if mover then mover:SetShown(unlocked and not PromptShown()) end
    if ns.NotifyOptionsChanged then ns.NotifyOptionsChanged() end
end

local function Hook()
    local toast = _G.ShardTransferImminentFrame
    if hooked or not toast then return end
    hooked = true
    toast:SetMovable(true)
    toast:SetClampedToScreen(true)
    toast:RegisterForDrag("LeftButton")
    toast:HookScript("OnShow", function()
        LP.Apply()
        SyncMover()
    end)
    toast:HookScript("OnHide", SyncMover)
    toast:HookScript("OnDragStart", function(self)
        if not (_G.IsShiftKeyDown and _G.IsShiftKeyDown()) then return end
        dragging = true
        self:StartMoving()
    end)
    toast:HookScript("OnDragStop", function(self)
        if not dragging then return end
        dragging = false
        self:StopMovingOrSizing()
        local cx, top = self:GetCenter(), self:GetTop()
        if cx and top then
            local scale = self:GetEffectiveScale() / _G.UIParent:GetEffectiveScale()
            Settings().pos = { point = "TOP", relPoint = "BOTTOMLEFT", x = cx * scale, y = top * scale }
        end
        ns.UI.Defer("LayerPromptApply", LP.Apply)
    end)
    LP.Apply()
end

function LP.IsUnlocked()
    return unlocked
end

function LP.SetUnlocked(value)
    unlocked = value and true or false
    local holder = Mover()
    if unlocked then Place(holder) end
    LP.Apply()
    SyncMover()
end

function LP.Reset()
    Settings().pos = nil
    Place(Mover())
    LP.Apply()
end

ns.RegisterFeature({
    key = KEY,
    title = "Layer Change Prompt",
    intro = { text = "Keeps the layer change prompt in sight.", icon = "hubLayers" },
    page = "qol", pageOrder = 3,
    description = "Moves Blizzard's layer change prompt and keeps it above other frames.",
    help = "Puts Blizzard's \"moving you to another layer\" prompt (click it to change layer now) where you want it, above other frames.",
    alwaysOn = true,
    defaults = {},
    enable = function()
        if not _G.CreateFrame then return end
        if _G.ShardTransferImminentFrame then
            Hook()
        elseif not watcher then
            watcher = _G.CreateFrame("Frame")
            watcher:RegisterEvent("ADDON_LOADED")
            watcher:SetScript("OnEvent", function(self, _, name)
                if name ~= TOAST_ADDON then return end
                self:UnregisterEvent("ADDON_LOADED")
                Hook()
            end)
        end
    end,
    options = function()
        return {
            move = {
                type = "execute", order = 1,
                name = function() return unlocked and "Lock position" or "Move prompt" end,
                desc = "Show a box where the prompt appears. Drag it, then lock it here or right-click the box. While the real prompt is showing, hold Shift and drag it instead.",
                disabled = PromptShown,
                func = function() LP.SetUnlocked(not unlocked) end,
            },
            reset = {
                type = "execute", order = 2, name = "Reset position",
                desc = "Move the prompt back to the top centre.",
                func = LP.Reset,
            },
        }
    end,
    onReset = function()
        if mover then LP.SetUnlocked(false) end
    end,
})
