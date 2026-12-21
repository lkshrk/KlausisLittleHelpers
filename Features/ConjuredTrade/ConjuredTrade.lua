local _, ns = ...

local KEY = "ConjuredTrade"

local function Amount(key, order, name, desc)
    local other = key == "water" and "food" or "water"
    return {
        type = "range", order = order, name = name, desc = desc, min = 0, max = 6, step = 1,
        get = function() return ns.GetSettings(KEY)[key] end,
        set = function(_, v)
            local s = ns.GetSettings(KEY)
            s[key] = v
            s[key], s[other] = ns.ConjuredTradeLogic.Clamp(s[key], s[other])
            ns.NotifyOptionsChanged()
        end,
    }
end

ns.RegisterFeature({
    key = KEY,
    title = "Conjured Trade",
    page = "qol", pageOrder = 2,
    description = "One key to conjure, trade and accept healthstones or mage water and food.",
    help = "Bind \"Trade Conjured Items\" in the game's Key Bindings (or /click KLHConjuredTradeButton). Each press does the next step: conjure, open a trade with your mouseover or target (or click a player), fill it, accept.",
    alwaysOn = true,
    defaults = ns.ConjuredTradeData.DEFAULTS,
    enable = function()
        ns.ConjuredTradeButton.Build()
        ns.ConjuredTradeTrade.Build()
    end,
    options = function()
        return {
            water = Amount("water", 1, "Water stacks per trade",
                "For mages: how many stacks of water each trade carries. Water and food together fit the trade's 6 slots."),
            food = Amount("food", 2, "Food stacks per trade",
                "For mages: how many stacks of food each trade carries. Water and food together fit the trade's 6 slots."),
        }
    end,
})
