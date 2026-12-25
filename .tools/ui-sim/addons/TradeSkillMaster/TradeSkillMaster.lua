local VALUES = { profit = 12000, gold = 45000 }

TradeSkillMasterDB = {
    ["g@ @userData@customPriceSources"] = {
        hvprofit = "dbmarket", hvgold = "dbmarket", regprofit = "dbmarket", reggold = "dbmarket",
        premprofit = "dbmarket", premgold = "dbmarket",
    },
    ["g@ @craftingOptions@defaultMatCostMethod"] = "dbmarket",
}
TSM_API = {
    IsCustomPriceValid = function() return true end,
    IsUIVisible = function() return false end,
    GetCustomPriceValue = function(source, item)
        local id = tonumber(item:match("%d+"))
        for word, value in pairs(VALUES) do
            if source:find(word, 1, true) then return value + id % 1000 end
        end
        return 500 + id % 100
    end,
}
