Auctionator = {
    Constants = { SCAN_DAY_0 = 1577836800 },
    Database = {
        GetPriceHistory = function()
            local rows, today = {}, math.floor((time() - 1577836800) / 86400)
            for i = 1, 8 do rows[i] = { rawDay = tostring(today - i), minSeen = 4000 } end
            return rows
        end,
    },
    State = {},
    API = { v1 = {
        GetAuctionPriceByItemID = function(_, id) return 1000 + id % 500 end,
        GetAuctionAgeByItemID = function() return 0 end,
        ConvertToSearchString = function(_, term) return term.searchString end,
        CreateShoppingList = function() end,
        RegisterForDBUpdate = function() end,
    } },
}
