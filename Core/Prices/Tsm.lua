local _, ns = ...

local Pr = ns.Prices

local provider = {
    key = "tsm", label = "TradeSkillMaster", order = 2,
    empty = "TradeSkillMaster has no prices yet: open the TSM desktop app or scan.",
    usualFrom = "your TSM usual price source",
}

function provider.available()
    if ns.Tsm.Available() then return true end
    return false, "Install TradeSkillMaster.", true
end

function provider.price(itemID)
    return Pr.Positive(ns.Tsm.Value(Pr.Source("tsmPrice", Pr.DEFAULT_PRICE), itemID))
end

function provider.usual(itemID)
    return Pr.Positive(ns.Tsm.Value(Pr.Source("tsmUsual", Pr.DEFAULT_USUAL), itemID))
end

function provider.busy()
    return false
end

Pr.Register(provider)
