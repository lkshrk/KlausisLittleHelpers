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
