local function Price(id) return 3500 + id * 7919 % 97 * 640 end

Auctionator = {
    Constants = { SCAN_DAY_0 = 1577836800 },
    Database = {
        GetPriceHistory = function(_, key)
            local usual = Price(tonumber(key) or 0) * 1.15
            local rows, today = {}, math.floor((time() - 1577836800) / 86400)
            for i = 1, 8 do rows[i] = { rawDay = tostring(today - i), minSeen = math.floor(usual * (1 + i % 3 * 0.04)) } end
            return rows
        end,
    },
    State = {},
    API = { v1 = {
        GetAuctionPriceByItemID = function(_, id) return Price(id) end,
        GetAuctionAgeByItemID = function() return 0 end,
        ConvertToSearchString = function(_, term) return term.searchString end,
        CreateShoppingList = function() end,
        RegisterForDBUpdate = function() end,
    } },
}
