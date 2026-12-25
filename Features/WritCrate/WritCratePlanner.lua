local _, ns = ...

ns.WritPlanner = ns.WritPlanner or {}
local P = ns.WritPlanner

local KEY = "WritCratePlanner"

local function Settings()
    return ns.GetSettings(KEY)
end

local function OptionToggle(order, name, key, desc)
    return {
        type = "toggle", order = order, name = name, desc = desc, width = "normal",
        get = function() return Settings()[key] end,
        set = function(_, v)
            Settings()[key] = v == true
            P.SettingsChanged()
        end,
    }
end

local function PriceRange(order, name, min, max, desc, key)
    return {
        type = "range", order = order, name = name, desc = desc, min = min, max = max, step = 1,
        get = function() return Settings()[key] end,
        set = function(_, v) Settings()[key] = v; P.SettingsChanged() end,
    }
end

local function Open()
    local usable, why = P.Usable()
    if usable then
        P.ToggleWindow()
    else
        ns.Print(why)
    end
end

ns.RegisterFeature({
    key = KEY,
    title = "Writ & Crate Planner",
    intro = {
        text = "The cheapest writs and crates for a target.",
        icon = "hubWrits",
        open = function() ns.WritPlanner.OpenWindow() end,
    },
    pageOrder = 5, uses = { "Prices" },
    description = "Plans the cheapest Craftsman's Writs and Waylaid Crates for a trade camp reputation or Merchant's Favor target from Auctionator or TradeSkillMaster prices, and turns the plan into an Auctionator shopping list or a TradeSkillMaster search.",
    help = "Finds the cheapest writs, crates and delivery receipts for a reputation or Merchant's Favor target from your saved Auctionator or TradeSkillMaster prices; Prices under General picks which. Open the planner beside the auction house or with /klh writs. At the auction house, enter a target and click Search for live listings. Away from the auction house, browse the last completed result of this session. Create macros adds macros that apply receipts and fill crates.",
    hub = { today = P.HubToday },
    launcher = { text = "Writ & Crate Planner", onClick = Open },
    optional = { "Auctionator", "TradeSkillMaster" },
    optionalReason = { Auctionator = "prices and shopping lists", TradeSkillMaster = "prices without Auctionator" },
    alwaysOn = true,
    commands = { "writs" },
    defaults = {
        countBank = false, useFavorForReceipts = false, liveMinQty = 10,
        priceMethod = "typical", historyDays = 14, minDays = 5, halfLife = 4, cheapBelow = 15, highAbove = 15, dontBuyAbove = 50,
        marketShare = 25,
    },
    enable = function()
        P.RegisterObservers()
        if ns.WritUse then ns.WritUse.Init() end
        ns.RegisterSlashCommand("writs", function(rest)
            local sub = (rest or ""):lower()
            if ns.WritUse and sub == "macros" then
                ns.WritUse.MakeMacros()
            else
                Open()
            end
        end)
        P.WatchEvents()
        ns.Prices.OnProviderChanged(P, function() P.SettingsChanged() end)
    end,
    onReset = function()
        P.SettingsChanged()
        P.PlaceAHButton()
    end,
    options = function()
        return {
            countBank = OptionToggle(1, "Count bank items", "countBank",
                "Counts items in your bank as owned and lists what to take out of the bank before you buy. Owned items still count at their AH price, so options compare fairly. The bank is read each time you open it."),
            useFavorForReceipts = OptionToggle(2, "Spend my Favor on receipts", "useFavorForReceipts",
                "Spends the Merchant's Favor you have on Forged Delivery Receipts before filling crates for the rest. Off: receipts are still planned when they are cheaper, but all their Favor comes from filled crates and your own Favor is kept."),
            liveMinQty = {
                type = "range", order = 3, name = "Add up listings from", min = 2, max = 100, step = 1, bigStep = 5,
                desc = "For items you buy at least this many of, the planner looks up their auction house listings and adds up "
                    .. "what buying that many really costs, cheapest first. Smaller buys use the cheapest price of your price source (Prices, under General).",
                get = function() return Settings().liveMinQty or P.LIVE_MIN_QTY end,
                set = function(_, v) Settings().liveMinQty = v; P.SettingsChanged() end,
            },
            priceHeader = { type = "header", order = 4, name = "Price check" },
            priceMethod = {
                type = "select", order = 5, name = "Usual price method",
                desc = "Typical prices uses each item's recency-weighted median daily low; Past days uses the recency-weighted median of daily plan costs. Past days carries the last known price forward; otherwise missing history falls back to the current scan price.",
                values = { typical = "Typical prices", days = "Past days" },
                get = function() return Settings().priceMethod end,
                set = function(_, v) Settings().priceMethod = v; P.SettingsChanged() end,
            },
            historyDays = PriceRange(6, "History days", 3, 21, "How many days of price history count as usual.", "historyDays"),
            halfLife = PriceRange(6.5, "Price half-life (days)", 1, 21, "Recent history weighs more; this sets how quickly its weight halves.", "halfLife"),
            minDays = PriceRange(7, "Minimum days", 2, 14, "Fewest days with history for any of the selected items before a verdict is shown. The effective minimum is capped at History days; days are counted across items, not required for each item.", "minDays"),
            cheapBelow = PriceRange(8, "Cheap below (%)", 5, 50, "Marks a plan Cheap when its rounded whole-percent difference is at least this much below usual.", "cheapBelow"),
            highAbove = PriceRange(9, "High above (%)", 5, 100, "Marks a plan High when its rounded whole-percent difference is above this threshold. Don't buy takes priority if thresholds overlap.", "highAbove"),
            dontBuyAbove = PriceRange(10, "Don't buy above (%)", 20, 200, "Marks a plan Don't buy when its rounded whole-percent difference is above this threshold. This takes priority over High when thresholds overlap.", "dontBuyAbove"),
            marketShare = PriceRange(11, "Market index share (%)", 5, 100, "The chevron on the Writ Planner button at the auction house compares the cheapest share of writs and of crates with their usual price.", "marketShare"),
            macroRow = { type = "description", order = 19, name = "", width = "full" },
            macros = {
                type = "execute", order = 20, name = "Create macros",
                desc = "Makes the general (account-wide) macros \"KLH Receipt\" (each press puts the next Forged Delivery Receipt on the next "
                    .. "empty Waylaid Crate) and \"KLH Fill Crate\" (each press fills the next labeled crate from a stack that covers "
                    .. "one of its bundles), then opens the macro window so you can drag them to your action bars. /klh writs macros does the same.",
                func = function() if ns.WritUse then ns.WritUse.MakeMacros() end end,
            },
        }
    end,
})
