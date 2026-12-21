local _, ns = ...

local B = {}
ns.ConjuredTradeButton = B

local NAME = "KLHConjuredTradeButton"
local MESSAGES = ns.ConjuredTradeData.MESSAGES

local button

local function Snapshot()
    return ns.ConjuredTradeLogic.Snapshot(ns.ConjuredTradeGame, ns.GetSettings("ConjuredTrade"))
end

local function Trade(unit)
    ns.ConjuredTradeTrade.Request(unit)
    _G.InitiateTrade(unit)
end

local function PickTrade(unit)
    if not ns.ConjuredTradeGame.TradeOpen() then Trade(unit) end
end

local function Act(step, s, combat)
    local P = ns.ConjuredTradePick
    if step == "pick" then
        if P.Active() then P.Stop() else P.Start(PickTrade) end
        return
    end
    P.Stop()
    if step == "conjure" then
        if combat then ns.Print(MESSAGES.combat) end
    elseif step == "trade" then
        if s.missing then ns.Print(MESSAGES.missing[s.missing]) end
        Trade(s.unit)
    elseif step == "fill" then
        ns.ConjuredTradeTrade.Fill(s)
    elseif step == "accept" then
        _G.AcceptTrade()
    elseif step == "none" then
        if MESSAGES.none[s.reason] then ns.Print(MESSAGES.none[s.reason]) end
    elseif step == "holding" or step == "nospace" or step == "far" then
        ns.Print(MESSAGES[step])
    end
end

local function PreClick(self, _, down)
    -- Plain /click sends one up click; a key binding sends down and up, so the down half is skipped.
    if down then return end
    local s = Snapshot()
    self.snap, self.step = s, ns.ConjuredTradeLogic.Step(s)
    self.combat = ns.ConjuredTradeGame.Combat()
    if self.combat then return end
    self:SetAttribute("type", nil)
    if self.step == "conjure" then
        self:SetAttribute("type", "spell")
        self:SetAttribute("spell", s.short.spell)
    end
end

local function PostClick(self, _, down)
    if down then return end
    local step, s, combat = self.step, self.snap, self.combat
    self.step, self.snap, self.combat = nil, nil, nil
    if not ns.ConjuredTradeGame.Combat() then self:SetAttribute("type", nil) end
    if step then Act(step, s, combat) end
end

function B.Build()
    if button then return button end
    button = CreateFrame("Button", NAME, UIParent, "SecureActionButtonTemplate")
    button:SetSize(1, 1)
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("useOnKeyDown", false)
    button:SetScript("PreClick", PreClick)
    button:SetScript("PostClick", PostClick)
    button:Hide()
    return button
end
