local _, ns = ...

ns.CraftDemand = ns.CraftDemand or {}

-- Names of the TradeSkillMaster custom sources that hold every gate and formula.
ns.CraftDemand.Config = {
    profiles = {
        high = { label = "High volume", profit = "hvprofit", gold = "hvgold" },
        regular = { label = "Regular", profit = "regprofit", gold = "reggold" },
        premium = { label = "Premium", profit = "premprofit", gold = "premgold" },
    },
}
