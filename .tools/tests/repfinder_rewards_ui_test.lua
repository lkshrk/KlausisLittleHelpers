local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton", "ScrollArea" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Core/Reputation.lua"); addon("Features/RepFinder/Logic/Standing.lua")
addon("Core/UI/IconButton.lua"); addon("Core/Waypoints.lua"); addon("Features/RepFinder/Givers.lua"); addon("Features/RepFinder/Map.lua"); addon("Features/RepFinder/Professions.lua"); addon("Features/RepFinder/RewardQuest.lua"); addon("Features/RepFinder/State.lua"); addon("Features/RepFinder/Vendors.lua")
for _, f in ipairs({ "Style", "VendorLine", "RewardsPage" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local R = ns.RepFinder
local retried = {}
local qualities = { [10] = 3, [11] = 2 }
local failed = {}
R.RewardItems = { Prefetch = function() end, Get = function(id) return "Reward " .. id, 123, qualities[id] end, Retry = function(id) retried[id] = true end,
    Failed = function(id) return failed[id] == true end }
_G.ITEM_QUALITY_COLORS = { [3] = { r = 0.1, g = 0.2, b = 0.9 }, [2] = { r = 0.1, g = 0.8, b = 0.2 } }
local tip, extra
local currencyTip
local itemCount, money, currency = 14, 12344, 2
_G.C_Item = { GetItemCount = function() return itemCount end }
_G.GetMoney = function() return money end
local savedDisabled = rawget(_G, "DISABLED_FONT_COLOR")
_G.DISABLED_FONT_COLOR = { r = 0.4, g = 0.4, b = 0.4, GetRGB = function() return 0.4, 0.4, 0.4 end }
_G.GRAY_FONT_COLOR = { GetRGB = function() return 0.5, 0.5, 0.5 end }
_G.C_CurrencyInfo = { GetCurrencyInfo = function() return { iconFileID = 456, quantity = currency } end }
rawset(GameTooltip, "SetCurrencyByID", function(_, id) currencyTip = id end)
ns.UI.ShowItemTooltip = function(_, id, text) tip, extra = id, text end
local shownCurrency
local realCurrencyTip = ns.UI.ShowCurrencyTooltip
ns.UI.ShowCurrencyTooltip = function(owner, id) shownCurrency = id; return realCurrencyTip(owner, id) end
ns.UI.HideTooltip = function() tip = nil end
ns.Data = { RepRewardCosts = { [1] = { [10] = { { kind = "item", id = 263439, amount = 15 } }, [11] = { { kind = "money", amount = 12345 }, { kind = "currency", id = 42, amount = 2 } } } } }
ns.Data.RepRewardCosts[1][10].quantity = 5
local page = R.UI.RewardsPage(UIParent)
page:Update({ faction = { id = 1 }, standing = { reaction = 4 }, rewards = { [5] = { 10, 11 }, [8] = { 12 } } })
eq(#page.rows, 3, "all items rendered"); ok(page.rows[1].icon.texCoord ~= nil, "reward icons are cropped like the other icons")
local function At(f) return f.points[#f.points][4], f.points[#f.points][5] end
local hx, hy = At(page.headers[1]); eq(hx, 0); eq(hy, -22, "the first header right under the notice")
local r1x, r1y = At(page.rows[1]); eq(r1x, 0); eq(r1y, -(22 + 26 + 4), "ROW_GAP after a header")
local r2x, r2y = At(page.rows[2]); eq(r2x, (740 - 4) / 2 + 4, "a 4 px gutter between the columns"); eq(r2y, r1y)
eq(page.rows[1]:GetWidth(), (740 - 4) / 2, "each column leaves the gutter")
local _, h2y = At(page.headers[2]); eq(h2y, -(22 + 26 + 4 + 38 + 10), "GROUP_GAP before the next header, no gap after a group's last line")
local tall = R.UI.RewardsPage(UIParent)
tall:Update({ faction = { id = 1 }, standing = { reaction = 4 }, rewards = { [5] = { 10, 11, 12 }, [8] = { 13 } } })
local _, t1 = At(tall.rows[1]); local _, t3 = At(tall.rows[3])
eq(t3, t1 - (38 + 4), "reward lines are ROW_GAP apart, like the overview rows")
local _, th2 = At(tall.headers[2]); eq(th2, -(22 + 26 + 4 + 38 + 4 + 38 + 10), "the next group follows the last line by GROUP_GAP")
eq(tall.area.contentHeight, 22 + 26 + 4 + 38 + 4 + 38 + 10 + 26 + 4 + 38, "content ends at the last line")
local narrow = R.UI.RewardsPage(UIParent)
narrow.area.ContentWidth = function() return 400 end
narrow:Update({ faction = { id = 1 }, standing = { reaction = 4 }, rewards = { [5] = { 10, 11, 12 }, [8] = { 13 } } })
local n1x, n1y = At(narrow.rows[1]); local n2x, n2y = At(narrow.rows[2]); local _, n3y = At(narrow.rows[3])
eq(n1x, 0); eq(n2x, 0, "one column below 600 px"); eq(narrow.rows[1]:GetWidth(), 400, "a single column spans the width")
eq(n2y, n1y - (38 + 4), "single-column lines are ROW_GAP apart"); eq(n3y, n2y - (38 + 4))
local _, nh2 = At(narrow.headers[2]); eq(nh2, -(22 + 26 + 4 + 3 * 38 + 2 * 4 + 10), "the next group follows the third line by GROUP_GAP")
eq(narrow.area.contentHeight, 22 + 26 + 4 + 3 * 38 + 2 * 4 + 10 + 26 + 4 + 38, "content ends at the last line")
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
failed[10] = true; page:Update(page.fm)
qualities[10] = 3
env.Fire(page.rows[1], "OnClick")
eq(page.rows[1].title.textColor[3], 0.9, "retry applies newly available quality"); eq(retried[10], true, "a failed row retries")
failed[10] = nil; page:Update(page.fm)
local wash = page.rows[1].wash
ok(wash and wash.colorTexture[1] == 1 and math.abs(wash.colorTexture[4] - ns.UI.HOVER_ALPHA) < 1e-6, "reward rows get the shared hover wash")
eq(wash.shown, false, "hidden until hovered")
eq(page.rows[1].prices[1].amount.text, "15", "item amount is visible")
local RED = { ns.UI.Style.Color("red") }
eq(page.rows[1].prices[1].amount.textColor[2], RED[2], "insufficient item is red")
eq(page.rows[2].prices[1].amount.textColor[2], RED[2], "all money denominations reflect purchase affordability")
eq(page.rows[2].prices[3].amount.textColor[2], RED[2], "copper reflects purchase affordability")
eq(page.rows[2].prices[4].amount.textColor[2], 1, "owned currency stays white while the money is short")
itemCount, money, currency = 15, 12345, 1
page:Update(page.fm)
eq(page.rows[1].prices[1].amount.textColor[2], 1, "sufficient item becomes white")
eq(page.rows[2].prices[1].amount.textColor[2], 1, "enough money stays white while the currency is short")
eq(page.rows[2].prices[4].amount.textColor[2], RED[2], "insufficient currency is red")
itemCount, currency = nil, 2
_G.issecretvalue = function(value) return value == 12345 end
page:Update(page.fm)
eq(page.rows[1].prices[1].amount.textColor[2], 1, "unknown item quantity stays white")
eq(page.rows[2].prices[1].amount.textColor[2], 1, "secret money stays white")
_G.issecretvalue = nil
eq(page.rows[1].prices[1].icon.file, 123, "item token icon visible")
env.Fire(page.rows[1].prices[1], "OnEnter"); eq(tip, 263439, "token has its own item tooltip")
eq(page.rows[2].prices[4].amount.text, "2", "currency amount visible")
env.Fire(page.rows[2].prices[4], "OnEnter"); eq(currencyTip, 42, "native currency tooltip"); eq(shownCurrency, 42, "through the shared helper")
eq(page.rows[3].cost.text, "", "no phrase in the cost column"); eq(page.rows[3].dash.shown, true, "the n/a dash instead")
eq(page.rows[3].dash.text, "-"); eq(page.rows[3].dash.font[2], 12, "a body dash"); eq(page.rows[3].dash.textColor[1], ns.UI.Style.Color("grey"))
eq(page.rows[1].dash.shown, false, "no dash beside a known cost")
env.Fire(page.rows[3], "OnEnter"); ok(extra and extra:find("Cost unknown; it may not be sold by a vendor.", 1, true), "unknown cost tooltip"); env.Fire(page.rows[3], "OnLeave")
env.Fire(page.rows[1], "OnEnter"); eq(tip, 10, "native tooltip receives item ID")
ok(extra and extra:find("^Cost: ") and extra:find("263439"), "tooltip exposes full vendor cost")
env.Fire(page.rows[1], "OnLeave"); eq(tip, nil, "tooltip dismissed")
retried = {}
env.Fire(page.rows[1], "OnClick"); eq(next(retried), nil, "a click on a loaded row does nothing")
failed[263439] = true; page:Update(page.fm)
env.Fire(page.rows[1], "OnClick"); ok(retried[10] and retried[263439], "click retries reward and cost token once one failed")
failed[263439] = nil
retried = {}
ns.Data.RepRewardCosts[1][10] = { { kind = "item", id = 100, amount = 2 }, { kind = "item", id = 101, amount = 3 } }
page:Update(page.fm)
env.Fire(page.rows[1].prices[1], "OnClick"); eq(next(retried), nil, "a price click on loaded tokens does nothing")
failed[100] = true; page:Update(page.fm)
env.Fire(page.rows[1].prices[1], "OnClick")
ok(retried[10] and retried[100] and retried[101], "price click retries every token")
failed[100] = nil; page:Update(page.fm)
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
local _, c1 = At(page.headers[1]); local _, c2 = At(page.headers[2])
eq(c2, c1 - (26 + 10), "only GROUP_GAP after a collapsed standing")
eq(page.notice.text, "Catalog may be incomplete; costs are vendor prices.", "one short notice line")
eq(page.notice:GetWidth(), 400 - 2 * R.UI.Layout.LABEL_X, "as wide as the list")
eq(page.notice.shown, true); eq(page.empty.shown, false, "no empty state while rewards are listed")
failed[12] = true; page:Update(page.fm)
env.Fire(page.rows[#page.rows], "OnEnter"); ok(extra and extra:find("Click to retry"), "a failed item's tooltip has the retry hint")
failed[12] = nil; page:Update(page.fm)
env.Fire(page.rows[1], "OnEnter"); ok(not extra:find("Click to retry"), "a loaded item's tooltip has none")
ns.Data.RepRewardCosts[1][12] = { { kind = "item", id = 77, amount = 1 }, { kind = "money", amount = 5 } }
failed[77] = true; page:Update(page.fm)
env.Fire(page.rows[1], "OnEnter"); ok(extra:find("Click to retry"), "a failed cost token also gives the hint")
failed[77] = nil; page:Update(page.fm)
env.Fire(page.rows[1], "OnEnter"); ok(not extra:find("Click to retry"), "and drops it once the token loads")
ns.Data.RepRewardCosts[1][12] = nil
eq(page.headers[1].label.text, "Friendly", "the standing name only"); eq(page.headers[2].label.text, "Exalted")
eq(page.headers[1].status.iconName, "lockQuest", "a standing not reached shows the lock"); eq(page.headers[1].status.shown, true)
page:Update({ faction = { id = 1 }, standing = { reaction = 5 }, rewards = page.fm.rewards })
eq(page.headers[1].status.iconName, "done", "a standing reached shows the done check"); eq(page.headers[2].status.iconName, "lockQuest")
local reused = page.rows[1]
R.RewardItems.Get = function(id) return string.rep("Long reward name ", 20) .. id, 123 end
page:Update({ faction = { id = 1 }, rewards = { [8] = { 12 } } })
eq(page.rows[1], reused, "row reused")
eq(page.rows[1].cost.text, ""); eq(page.rows[1].dash.shown, true, "reused row clears previous price")
ok(page.rows[1].title.points ~= nil or page.rows[1].title.text:find("Long reward"), "long reward name renders")
page:Update({ faction = { id = 2, name = "Gelkis Clan Centaur", icon = "Interface\\Icons\\INV_Misc_Head_Centaur_01" }, standing = { reaction = 4 } })
eq(page.notice.shown, false, "no catalog notice without rewards"); eq(#page.rows, 0); eq(#page.headers, 0)
local empty = page.empty
eq(empty.shown, true, "an empty catalog shows the empty state")
eq(empty.points[1][1], "CENTER"); eq(empty.points[1][2], page, "centred in the content area")
eq(empty.heading.text, "No reputation rewards in WoW Forever."); eq(empty.heading.font[2], 16, "in the Journal heading font"); eq(empty.heading.textColor[2], 0.82, "gold")
eq(empty.line, nil, "only the heading, no second sentence")
eq(empty.heading.justifyH, "CENTER")
eq(empty.icon.file, "Interface\\Icons\\INV_Misc_Head_Centaur_01", "the faction icon above it")
eq(empty.icon.desaturated, true, "desaturated"); eq(empty.icon.alpha, ns.UI.DISABLED_ALPHA, "and faded"); ok(empty.icon.width <= 64, "at most the icon's native 64 px")
eq(empty.icon.shown, true)
eq(empty.height, 48 + 8 + empty.heading:GetStringHeight(), "the frame spans icon and heading, so the block centres")
page:Update({ faction = { id = 3, name = "Nameless" }, standing = { reaction = 4 } })
eq(empty.icon.shown, false, "no icon, no art"); eq(empty.height, empty.heading:GetStringHeight(), "without an icon only the heading counts")
page:Update({ faction = { id = 1 }, rewards = { [8] = { 12 } } })
eq(page.empty.shown, false, "rewards hide the empty state again"); eq(page.notice.shown, true)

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
addon("Core/QuestItemCounts.lua"); addon("Features/RepFinder/Events.lua")
R.view = { faction = 1 }
R.WatchEvents()
loaderFrame = nil
local fm = { faction = { id = 1 }, rewards = { [8] = { 55 } } }
R.window = { model = { factions = { fm } }, IsShown = function() return true end,
    page = { fm = fm, rewards = page, IsShown = function() return true end } }
R.Render = function() error("a reward name never rebuilds the model") end
page:Show()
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
addon("Features/RepFinder/Data/Rewards.lua")
ok(ns.Data.RepRewards[2778] == nil, "Windshapers has no catalog rewards")
local emptyPage = R.UI.RewardsPage(UIParent)
emptyPage:Update({ faction = { id = 2778 }, standing = { reaction = 4 }, rewards = ns.Data.RepRewards[2778] })
eq(#emptyPage.rows, 0, "faction without catalog rewards lists no rows")
eq(emptyPage.empty.shown, true, "empty state is shown"); eq(emptyPage.notice.shown, false)

local currencyNames = { [3402] = "Merchant's Favor" }
_G.C_CurrencyInfo = { GetCurrencyInfo = function(id) return currencyNames[id] and { name = currencyNames[id], iconFileID = 1, quantity = 0 } or nil end }
_G.GetMoneyString = function(amount) return "money:" .. amount end
local function RowFor(rewardPage, id)
    for _, row in ipairs(rewardPage.rows) do
        if row.itemID == id then return row end
    end
end
local writ = R.UI.RewardsPage(UIParent)
local writRewards = ns.Data.RepRewards[2586]
local writCount = 0
for _, items in pairs(writRewards) do writCount = writCount + #items end
ok(pcall(writ.Update, writ, { faction = { id = 2586 }, standing = { reaction = 4 }, rewards = writRewards }), "writ faction page builds")
eq(writCount, 105, "Azeroth Commerce Authority catalog size")
eq(#writ.rows, writCount, "every writ reward has a row")
eq(#writRewards[6], 100, "Honored group has 100 rewards")
env.Fire(RowFor(writ, 270888), "OnEnter")
eq(extra, "Cost: 1,200 Merchant's Favor", "currency cost names the currency")
local vendor = R.UI.RewardsPage(UIParent)
vendor:Update({ faction = { id = 2827 }, standing = { reaction = 4 }, rewards = ns.Data.RepRewards[2827] })
env.Fire(RowFor(vendor, 276200), "OnEnter")
eq(extra, "Cost: money:27439", "money cost uses the game's money formatting")
_G.GetMoneyString, currencyNames[3402] = nil, nil
env.Fire(RowFor(vendor, 276200), "OnEnter")
eq(extra, "Cost: 27,439 copper", "money cost falls back to copper")
env.Fire(RowFor(writ, 270888), "OnEnter")
eq(extra, "Cost: 1,200 Currency 3402", "currency cost falls back to its ID")

local BASE_HINT = "Base price from the game data; your reputation discount may lower it."
ns.Data.RepRewardCosts[1] = { [10] = { { kind = "money", amount = 75000, base = true } }, [11] = { { kind = "money", amount = 500 } } }
R.RewardItems.Get = function(id) return "Reward " .. id, 123 end
local based = R.UI.RewardsPage(UIParent)
based:Update({ faction = { id = 1 }, standing = { reaction = 4 }, rewards = { [5] = { 10, 11 } } })
local baseRow, sourcedRow = RowFor(based, 10), RowFor(based, 11)
eq(baseRow.cost.text, "*", "a base price is marked")
eq(sourcedRow.cost.text, "", "a sourced price is not")
local _, markAnchor, markPoint = baseRow.prices[#baseRow.prices]:GetPoint()
eq(markAnchor, baseRow.cost); eq(markPoint, "LEFT", "the price ends before the marker")
env.Fire(baseRow, "OnEnter")
ok(extra:find("^Cost: 75,000 copper%*") and extra:find(BASE_HINT, 1, true), "the row tooltip explains the base price")
env.Fire(sourcedRow, "OnEnter")
ok(not extra:find(BASE_HINT, 1, true), "a sourced price has no hint")
local shown, plain = nil, ns.UI.ShowLinesTooltip
ns.UI.ShowLinesTooltip = function(_, lines) shown = lines end
env.Fire(baseRow.prices[1], "OnEnter")
eq(shown[1].left, "Gold", "a data tooltip: the unit as its gold subject"); eq(shown[1].gold, true)
eq(shown[2].left, BASE_HINT, "the base price hint in grey"); eq(shown[2].grey, true)
env.Fire(sourcedRow.prices[1], "OnEnter")
eq(shown[1].left, "Silver"); eq(shown[1].gold, true); eq(#shown, 1, "a sourced money tooltip names its unit only")
ns.UI.ShowLinesTooltip = plain
local fresh = R.UI.RewardsPage(UIParent)
fresh:Update({ faction = { id = 1 }, standing = { reaction = 4 }, rewards = { [5] = { 10 } } })
ns.Data.RepRewardCosts[1][10] = { { kind = "money", amount = 500 } }
fresh:Update(fresh.fm)
eq(fresh.rows[1].cost.text, "", "a reused row drops the marker")

ns.Data.RepRewardCosts[1] = { [11] = { { kind = "money", amount = 500 } } }
ns.Data.RepRewardSources = { [1] = {
    [10] = { kind = "quest", quest = 8481, name = "The Root of All Evil" },
    [11] = { kind = "drop" },
    [12] = { kind = "drop" },
    [13] = { kind = "quest", quest = 77 },
} }
local sourced = R.UI.RewardsPage(UIParent)
sourced:Update({ faction = { id = 1 }, standing = { reaction = 4 }, rewards = { [5] = { 10, 11, 12, 13, 14 } } })
eq(RowFor(sourced, 10).cost.text, "Quest reward: The Root of All Evil", "a quest reward names its quest"); eq(RowFor(sourced, 10).dash.shown, false)
eq(RowFor(sourced, 10).cost.width, 170, "a quest source label is as wide as its text"); eq(RowFor(sourced, 12).cost.width, 120, "other source labels keep their width")
eq(RowFor(sourced, 10).cost.wordWrap, false, "source labels stay on one line")
env.Fire(RowFor(sourced, 10), "OnEnter")
eq(extra, "Quest reward: The Root of All Evil", "and its tooltip says so")
eq(RowFor(sourced, 12).cost.text, "World drop", "a world drop says so")
env.Fire(RowFor(sourced, 12), "OnEnter")
eq(extra, "World drop", "in the tooltip too")
eq(RowFor(sourced, 13).cost.text, "Quest reward: Quest 77", "a quest without a name falls back to its id")
eq(RowFor(sourced, 11).cost.text, "", "a known cost wins over the acquisition label")
eq(RowFor(sourced, 14).dash.shown, true, "an item without either stays unknown")
ns.Data.RepRewardSources = nil
sourced:Update(sourced.fm)
eq(RowFor(sourced, 10).cost.text, ""); eq(RowFor(sourced, 10).dash.shown, true, "a reused row drops the label")
ns.Data.RepRewardCosts[3] = { [50] = { { kind = "money", amount = 105000 }, { kind = "currency", id = 42, amount = 5 } } }
money, currency = 100, 5
local mixedCost = R.UI.RewardsPage(UIParent)
mixedCost:Update({ faction = { id = 3 }, standing = { reaction = 4 }, rewards = { [5] = { 50 } } })
local mp = RowFor(mixedCost, 50).prices
eq(mp[1].component.unit, "Gold"); eq(mp[1].amount.textColor[2], RED[2], "the gold you lack is red")
eq(mp[2].component.unit, "Silver"); eq(mp[2].amount.textColor[2], RED[2], "and its silver part")
eq(mp[3].component.kind, "currency"); eq(mp[3].amount.textColor[2], 1, "the Marks you own stay white")
money = 200000
mixedCost:Update(mixedCost.fm); eq(RowFor(mixedCost, 50).prices[1].amount.textColor[2], 1, "enough gold is white")
local row50 = RowFor(mixedCost, 50)
env.Fire(row50, "OnEnter"); eq(row50.wash.shown, true, "the row washes on hover")
env.Fire(row50, "OnLeave"); env.Fire(row50.prices[1], "OnEnter"); eq(row50.wash.shown, true, "and keeps it while the mouse is on a price token")
env.Fire(row50.prices[1], "OnLeave"); eq(row50.wash.shown, false)
local L = ns.RepFinderLogic
local cityRaces = { [20] = { "Human" }, [21] = { "Human" } }
local cityRewards = { [5] = { 22 }, [8] = { 20, 21, 23 } }
ns.Data.RepRewardCosts[72] = { [20] = { { kind = "money", amount = 200000 }, quantity = 1 } }
local human = R.UI.RewardsPage(UIParent)
human:Update({ faction = { id = 72 }, standing = { reaction = 5 }, rewards = cityRewards, raceFree = ns.Reputation.RaceFree(cityRaces, "Human"), raceName = "Human" })
eq(#human.headers, 3, "an exempt race gets its own group first"); eq(human.headers[1].label.text, "Any standing for your race")
eq(human.headers[1].status.iconName, "done", "available now"); eq(human.headers[3].label.text, "Exalted")
eq(human.headers[3].status.iconName, "lockQuest", "the rest stays at Exalted")
eq(#human.rows, 4); eq(human.rows[1].itemID, 20); eq(human.rows[2].itemID, 21); eq(human.rows[3].itemID, 22); eq(human.rows[4].itemID, 23)
env.Fire(human.rows[1], "OnEnter")
eq(tip, 20); ok(extra:find("Human characters can buy this at any standing; other races need Exalted.", 1, true) ~= nil, "the tooltip names the race rule")
ok(extra:find("Cost: ", 1, true) == 1, "the cost line stays first")
env.Fire(human.rows[1], "OnLeave")
env.Fire(human.rows[4], "OnEnter"); ok(extra:find("any standing", 1, true) == nil, "an item without the exemption has no race line")
env.Fire(human.rows[4], "OnLeave")
local dwarf = R.UI.RewardsPage(UIParent)
dwarf:Update({ faction = { id = 72 }, standing = { reaction = 5 }, rewards = cityRewards, raceFree = ns.Reputation.RaceFree(cityRaces, "Dwarf") })
eq(#dwarf.headers, 2, "another race sees the standing groups only"); eq(dwarf.headers[2].label.text, "Exalted")
eq(dwarf.headers[2].status.iconName, "lockQuest"); eq(dwarf.rows[2].itemID, 20, "the mounts stay at Exalted")
env.Fire(dwarf.rows[2], "OnEnter"); ok(extra:find("any standing", 1, true) == nil, "no race line for another race"); env.Fire(dwarf.rows[2], "OnLeave")
human:Update({ faction = { id = 72 }, standing = { reaction = 5 }, rewards = cityRewards, raceFree = ns.Reputation.RaceFree(cityRaces, "Human") })
env.Fire(human.rows[1], "OnEnter"); ok(extra:find("Your race can buy this at any standing", 1, true) ~= nil, "no race name, a plain line")
env.Fire(human.rows[1], "OnLeave")
eq(ns.Reputation.RaceFree(cityRaces, nil), nil, "an unknown race is exempt from nothing")
eq(ns.Reputation.RaceFree(nil, "Human"), nil)
local free = ns.Reputation.RaceFree(cityRaces, "Human"); eq(free[20], true); eq(free[23], nil)
eq(L.NextCatalogReward(cityRewards, 5, free).items[1], 23, "the next reward is what the race still needs Exalted for")
eq(#L.NextCatalogReward(cityRewards, 5, free).items, 1, "the exempt mounts are no longer the next reward")
eq(#L.NextCatalogReward(cityRewards, 5).items, 3, "for another race they are")
_G.DISABLED_FONT_COLOR = savedDisabled
