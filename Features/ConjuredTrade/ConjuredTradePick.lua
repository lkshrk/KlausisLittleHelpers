local _, ns = ...

local Plain = ns.Plain

local P = {}
ns.ConjuredTradePick = P

P.PICK_TIMEOUT = 10
local NAME = "KLHConjuredTradePick"
local TEXT = "Click a player to trade"
local OFFSET = 16

local label
local active, onPick, token = false, nil, 0

local function Follow(self)
    local x, y = _G.GetCursorPosition()
    x, y = Plain.Number(x), Plain.Number(y)
    local scale = Plain.Number(UIParent:GetEffectiveScale())
    if not (x and y and scale and scale > 0) then return end
    self:ClearAllPoints()
    self:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / scale + OFFSET, y / scale)
end

local function OnEvent()
    if not active then return end
    local ok, reason = ns.ConjuredTradeGame.Tradable("target")
    if not ok then
        if reason == "range" then ns.Print(ns.ConjuredTradeData.MESSAGES.far) end
        return
    end
    local fn = onPick
    P.Stop()
    if fn then fn("target") end
end

local function Label()
    if label then return label end
    label = CreateFrame("Frame", NAME, UIParent)
    label:SetFrameStrata("TOOLTIP")
    label:EnableMouse(false)
    label:SetSize(1, 1)
    local text = ns.UI.Style.Text(label, "body")
    text:SetPoint("LEFT", label, "LEFT")
    text:SetText(TEXT)
    label:Hide()
    label:SetScript("OnUpdate", Follow)
    label:SetScript("OnHide", function() P.Stop() end)
    label:SetScript("OnEvent", OnEvent)
    table.insert(_G.UISpecialFrames, NAME)
    return label
end

function P.Active()
    return active
end

function P.Stop()
    if not active then return end
    active, onPick = false, nil
    token = token + 1
    label:UnregisterEvent("PLAYER_TARGET_CHANGED")
    label:Hide()
end

function P.Start(fn)
    P.Stop()
    Label()
    active, onPick = true, fn
    token = token + 1
    local mine = token
    label:RegisterEvent("PLAYER_TARGET_CHANGED")
    Follow(label)
    label:Show()
    C_Timer.After(P.PICK_TIMEOUT, function()
        if token == mine then P.Stop() end
    end)
end
