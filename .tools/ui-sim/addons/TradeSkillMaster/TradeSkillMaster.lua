local VALUES = { profit = 2, gold = 3 }
local GOLD = 10000
-- Made-up prices: material cost, profit for one and gold a day.
local SAMPLES = {
    [13510] = { 84, 31, 410 }, [13512] = { 78, 27, 365 }, [13511] = { 66, 22, 240 }, [14156] = { 190, 85, 215 },
    [13452] = { 3.1, 1.9, 188 }, [13454] = { 2.8, 1.6, 172 }, [13457] = { 4.2, 1.8, 151 }, [13444] = { 1.9, 1.1, 143 },
    [14155] = { 17, 9, 132 }, [12640] = { 310, 95, 124 }, [15062] = { 120, 42, 118 }, [15063] = { 96, 34, 103 },
    [3387] = { 5.5, 2.3, 97 }, [10646] = { 2.2, 0.9, 91 }, [18641] = { 0.7, 0.4, 84 }, [20452] = { 1.3, 0.7, 76 },
    [13931] = { 0.6, 0.5, 71 }, [18251] = { 9, 3.4, 66 }, [14046] = { 4.4, 1.2, 58 }, [5634] = { 0.9, 0.8, 52 },
    [13928] = { 0.4, 0.4, 47 }, [14152] = { 280, 60, 44 }, [14530] = { 0.3, 0.2, 39 }, [12784] = { 340, 70, 35 },
    [2459] = { 0.3, 0.3, 31 }, [15993] = { 0.8, 0.3, 26 }, [14342] = { 11, 3, 24 }, [13446] = { 1.2, 0.4, 21 },
}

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
        local sample = SAMPLES[id]
        for word, value in pairs(VALUES) do
            if source:find(word, 1, true) then
                return sample and sample[value] * GOLD or id % 1000 * value
            end
        end
        if source:find("saler", 1, true) then return 80 + id * 37 % 340 end
        if source:find("soldperday", 1, true) then return sample and math.floor(sample[3] / sample[2] * 1000) or id * 13 % 900 end
        return sample and sample[1] * GOLD or 500 + id % 100
    end,
}
