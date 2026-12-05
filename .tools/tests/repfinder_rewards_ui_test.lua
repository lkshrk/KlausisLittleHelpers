local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ScrollArea" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/Logic/Standing.lua")
for _, f in ipairs({ "Style", "ZoneHeader", "RewardsPage" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local R = ns.RepFinder
local retried = {}
local qualities = { [10] = 3, [11] = 2 }
R.RewardItems = { Get = function(id) return "Reward " .. id, 123, qualities[id] end, Retry = function(id) retried[id] = true end }
_G.ITEM_QUALITY_COLORS = { [3] = { r = 0.1, g = 0.2, b = 0.9 }, [2] = { r = 0.1, g = 0.8, b = 0.2 } }
local tip, extra
local currencyTip
local itemCount, money, currency = 14, 12344, 2
_G.C_Item = { GetItemCount = function() return itemCount end }
_G.GetMoney = function() return money end
_G.DISABLED_FONT_COLOR = { GetRGB = function() return 0.4, 0.4, 0.4 end }
_G.GRAY_FONT_COLOR = { GetRGB = function() return 0.5, 0.5, 0.5 end }
_G.C_CurrencyInfo = { GetCurrencyInfo = function() return { iconFileID = 456, quantity = currency } end }
rawset(GameTooltip, "SetCurrencyByID", function(_, id) currencyTip = id end)
ns.UI.ShowItemTooltip = function(_, id, text) tip, extra = id, text end
ns.UI.HideTooltip = function() tip = nil end
ns.Data = { RepRewardCosts = { [1] = { [10] = { { kind = "item", id = 263439, amount = 15 } }, [11] = { { kind = "money", amount = 12345 }, { kind = "currency", id = 42, amount = 2 } } } } }
ns.Data.RepRewardCosts[1][10].quantity = 5
local page = R.UI.RewardsPage(UIParent)
page:Update({ faction = { id = 1 }, standing = { reaction = 4 }, rewards = { [5] = { 10, 11 }, [8] = { 12 } } })
eq(#page.rows, 3, "all items rendered")
eq(page.rows[1].title.text, "Reward 10 x5", "bundle quantity displayed")
eq(page.rows[1].title.textColor[3], 0.9, "reward uses client quality color")
eq(page.rows[2].title.textColor[2], 0.8, "other quality uses its own color")
qualities[10] = nil
page:Update(page.fm)
eq(page.rows[1].title.textColor[3], 1, "unknown quality resets reused title to white")
qualities[10] = 999
page:Update(page.fm)
eq(page.rows[1].title.textColor[3], 1, "unrecognized quality stays white")
_G.issecretvalue = function(value) return value == 987 end
qualities[10] = 987
page:Update(page.fm)
eq(page.rows[1].title.textColor[3], 1, "secret quality stays white")
_G.issecretvalue = nil
qualities[10] = 3
env.Fire(page.rows[1], "OnClick")
eq(page.rows[1].title.textColor[3], 0.9, "retry applies newly available quality")
eq(page.rows[1].prices[1].amount.text, "15", "item amount is visible")
eq(page.rows[1].prices[1].amount.textColor[1], 0.4, "insufficient item is disabled grey")
eq(page.rows[2].prices[1].amount.textColor[1], 0.4, "all money denominations reflect purchase affordability")
eq(page.rows[2].prices[3].amount.textColor[1], 0.4, "copper reflects purchase affordability")
eq(page.rows[2].prices[4].amount.textColor[1], 0.4, "currency reflects insufficient money")
itemCount, money, currency = 15, 12345, 1
page:Update(page.fm)
eq(page.rows[1].prices[1].amount.textColor[1], 1, "sufficient item becomes white")
eq(page.rows[2].prices[1].amount.textColor[1], 0.4, "money reflects insufficient currency")
eq(page.rows[2].prices[4].amount.textColor[1], 0.4, "insufficient currency is grey")
itemCount, currency = nil, 2
_G.issecretvalue = function(value) return value == 12345 end
page:Update(page.fm)
eq(page.rows[1].prices[1].amount.textColor[1], 1, "unknown item quantity stays white")
eq(page.rows[2].prices[1].amount.textColor[1], 1, "secret money stays white")
_G.issecretvalue = nil
eq(page.rows[1].prices[1].icon.file, 123, "item token icon visible")
env.Fire(page.rows[1].prices[1], "OnEnter"); eq(tip, 263439, "token has its own item tooltip")
eq(page.rows[2].prices[4].amount.text, "2", "currency amount visible")
env.Fire(page.rows[2].prices[4], "OnEnter"); eq(currencyTip, 42, "native currency tooltip")
eq(page.rows[3].cost.text, "Cost unknown", "unknown cost is explicit")
env.Fire(page.rows[1], "OnEnter"); eq(tip, 10, "native tooltip receives item ID")
ok(extra and extra:find("Vendor purchase cost") and extra:find("263439"), "tooltip exposes full vendor cost")
env.Fire(page.rows[1], "OnLeave"); eq(tip, nil, "tooltip dismissed")
env.Fire(page.rows[1], "OnClick"); ok(retried[10] and retried[263439], "click retries reward and cost token")
retried = {}
ns.Data.RepRewardCosts[1][10] = { { kind = "item", id = 100, amount = 2 }, { kind = "item", id = 101, amount = 3 } }
page:Update(page.fm)
env.Fire(page.rows[1].prices[1], "OnClick")
ok(retried[10] and retried[100] and retried[101], "price click retries every token")
eq(page.rows[2].prices[1].amount.text, "1", "money shows gold denomination")
eq(page.rows[2].prices[2].amount.text, "23", "money shows silver denomination")
eq(page.rows[2].prices[3].amount.text, "45", "money shows copper denomination")
ok(not page.rows[1].prices[1].amount.text:find("Reward"), "cost excludes token name")
local _, titleAnchor = page.rows[1].title:GetPoint(2)
eq(titleAnchor, page.rows[1].prices[1], "name ends before leftmost cost")
local _, costAnchor = page.rows[1].prices[2]:GetPoint()
eq(costAnchor, page.rows[1].cost, "cost ends at right edge")
local oldPrice = page.rows[1].prices[2]
ns.Data.RepRewardCosts[1][10] = { { kind = "item", id = 102, amount = 5 } }
page:Update(page.fm)
ok(not oldPrice:IsShown() and oldPrice.component == nil, "unused price clears its hover target")
env.Fire(page.rows[1].prices[1], "OnEnter"); eq(tip, 102, "reused price hovers current token")
page.area.ContentWidth = function() return 400 end
page:Update(page.fm)
eq(page.rows[1]:GetWidth(), 400, "narrow list uses a single full-width column")


env.Fire(page.headers[1], "OnClick"); eq(#page.rows, 1, "standing group collapses")
ok(page.notice.text:find("incomplete"), "catalog coverage disclosed")
ok(page.notice.text:find("acquisition"), "acquisition is explicitly unknown")
ok(page.notice.text:find("Click"), "retry interaction is discoverable")
ok(page.headers[1].label.text:find("requires"), "standing is an item requirement")
local reused = page.rows[1]
R.RewardItems.Get = function(id) return string.rep("Long reward name ", 20) .. id, 123 end
page:Update({ faction = { id = 1 }, rewards = { [8] = { 12 } } })
eq(page.rows[1], reused, "row reused")
eq(page.rows[1].cost.text, "Cost unknown", "reused row clears previous price")
ok(page.rows[1].title.points ~= nil or page.rows[1].title.text:find("Long reward"), "long reward name renders")
page:Update({ faction = { id = 2 }, standing = { reaction = 4 } })
ok(page.notice.text:find("No verified"), "empty catalog is honest")

local timers, loaded, loaderFrame = {}, false, nil
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
_G.C_Item.GetItemInfo = function(id)
    if loaded and id == 55 then return "Async reward", nil, 3, nil, nil, nil, nil, nil, nil, 123 end
end
_G.C_Item.RequestLoadItemDataByID = function() end
local createFrame = _G.CreateFrame
_G.CreateFrame = function(...)
    local frame = createFrame(...)
    if not loaderFrame then loaderFrame = frame end
    return frame
end
addon("Features/RepFinder/RewardItems.lua")
addon("Features/RepFinder/Events.lua")
R.view = { faction = 1 }
R.WatchEvents()
loaderFrame = nil
local fm = { faction = { id = 1 }, rewards = { [8] = { 55 } } }
R.window = { model = { factions = { fm } }, IsShown = function() return true end }
R.Render = function() page:Update(fm) end
ns.UI.Defer = function(_, fn) fn() end
page:Update(fm)
local asyncRow = page.rows[1]
eq(asyncRow.title.text, "Loading item...", "uncached reward renders loading")
eq(asyncRow.title.textColor[3], 1, "loading reward has neutral color")
loaded = true
env.Fire(loaderFrame, "OnEvent", "ITEM_DATA_LOAD_RESULT", 55, true)
timers[#timers]()
eq(page.rows[1], asyncRow, "async redraw reuses visible row")
eq(asyncRow.title.text, "Async reward", "completion redraws loaded name")
eq(asyncRow.title.textColor[3], 0.9, "completion redraws actual quality color")
_G.CreateFrame = createFrame
_G.C_CurrencyInfo = nil
