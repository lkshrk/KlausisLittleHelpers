local _, ns = ...

local Plain = ns.Plain

local T = {}
ns.ConjuredTradeTrade = T

local REQUEST_WINDOW = 60
local frame
local requested, requestedAt

function T.Request(unit)
    local G = ns.ConjuredTradeGame
    requested, requestedAt = G.Name(unit), G.Now()
end

local function Claimed()
    local G = ns.ConjuredTradeGame
    local now = G.Now()
    return requested ~= nil and G.Name("NPC") == requested
        and now ~= nil and requestedAt ~= nil and now - requestedAt <= REQUEST_WINDOW
end

function T.Fill(s)
    local G = ns.ConjuredTradeGame
    for _, p in ipairs(s.placements) do
        C_Container.PickupContainerItem(p.bag, p.slot)
        _G.ClickTradeButton(p.tradeSlot)
        if G.CursorHolds() then _G.ClearCursor() end
    end
end

local function AutoFill(claimed)
    local s = ns.ConjuredTradeLogic.Snapshot(ns.ConjuredTradeGame, ns.GetSettings("ConjuredTrade"))
    if s.short then
        if not claimed then return end
        local name = Plain.Text(C_Item.GetItemNameByID(s.short.items[1])) or "items"
        ns.Print(ns.ConjuredTradeData.MESSAGES.outOf:format(name))
    elseif not s.holding and s.placements and #s.placements > 0 then
        T.Fill(s)
    end
end

local function OnEvent(_, event)
    local claimed = event == "TRADE_SHOW" and Claimed()
    local mine = claimed or (event == "TRADE_SHOW" and ns.ConjuredTradeGame.InGroup("NPC"))
    requested, requestedAt = nil, nil
    if mine then C_Timer.After(0, function() AutoFill(claimed) end) end
end

function T.Build()
    if frame then return frame end
    frame = CreateFrame("Frame")
    frame:RegisterEvent("TRADE_SHOW")
    frame:RegisterEvent("TRADE_CLOSED")
    frame:RegisterEvent("TRADE_REQUEST_CANCEL")
    frame:SetScript("OnEvent", OnEvent)
    return frame
end
