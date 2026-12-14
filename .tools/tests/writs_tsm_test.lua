local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

local function Tsm(bad)
    return {
        GetCustomPriceValue = function(source, item)
            local id = tonumber(item:match("^i:(%d+)$"))
            if source == "dbminbuyout" then return 20000 + (id % 17) * 1500 end
            if source == "dbmarket" then return 30000 + (id % 17) * 1500 end
            if source == "half" then return 10000 end
        end,
        IsCustomPriceValid = function(source) return source ~= (bad or "nope") end,
    }
end

local function Planned(fx, text)
    fx.Search(text or "600")
    fx.Complete()
    return fx.P.LastResult()
end

local function Popups(fx)
    local shown = {}
    addon("Core/UI/CopyText.lua")
    _G.StaticPopupDialogs = _G.StaticPopupDialogs or {}
    _G.StaticPopup_Show = function(key, text, _, data) shown[#shown + 1] = { key = key, text = text, data = data }; return {} end
    fx.popups = shown
    return shown
end

do
    local fx = Build({ atlases = "all" })
    local P = fx.P
    eq(P.SearchString({ { name = "Copper Bar", count = 5 }, { name = "Silk Cloth", count = 20 } }),
        "Copper Bar/exact/x5;Silk Cloth/exact/x20", "exact names with their quantity, joined by ;")
    eq(P.SearchString({ { name = "Odd; Name/Here", count = 1, itemID = 77 }, { name = "", count = 2 }, { count = 3 } }), "i:77/x1",
        "a name holding a separator is searched by item id, nameless items left out")
    eq(P.SearchString({ { name = "Odd/Name", count = 1 }, { name = " Tin Bar ", count = 2.9 } }), "Tin Bar/exact/x2",
        "without an id such an item is left out; names are trimmed and counts whole")
    eq(P.SearchString({ { name = "Tin Bar", count = 0 }, { name = "Iron Bar", count = 3 } }), "Iron Bar/exact/x3",
        "x0 would make TSM reject the whole search, so it is left out")
    eq(P.SearchString({}), "")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", auctionator = false, tsm = Tsm() })
    local P, page = fx.P, fx.win
    eq((P.Usable()), true, "TradeSkillMaster alone makes the planner usable")
    eq(P.ListKind(), "tsm")
    eq(page.empty:IsShown(), false)
    local result = Planned(fx)
    ok(result and #result.options >= 1, "a search plans from TradeSkillMaster prices")
    ok(result.priceCheck and result.priceCheck.method == "source", "with a verdict from the usual source")
    fx.Pick(1)
    eq(page.side.create:GetText(), "Copy TSM search", "the list button copies a TSM search")
    eq(page.side.create:IsEnabled(), true)
    eq(page.side.create.tipLines[2].left, "Shows the plan as a TradeSkillMaster Shopping search to copy.")
    local shown = Popups(fx)
    local saved = _G.C_Item
    _G.C_Item = nil
    P.CreateList(false)
    _G.C_Item = saved
    eq(#shown, 1, "one popup"); eq(shown[1].key, "KLH_WRIT_TSM_SEARCH")
    local last = P.LastResult()
    local r = last.view or last
    local terms = P.ShoppingTerms(r.plan, r.input.owned, r.bundleOf, r.input.onQuest)
    ok(#terms > 0, "the plan has items to buy")
    eq(shown[1].data.value, P.SearchString(terms), "the popup holds the plan's search string")
    local parts = 0
    for part in shown[1].data.value:gmatch("[^;]+") do
        parts = parts + 1
        ok(part:match("^.+/exact/x%d+$"), "each part is Name/exact/x<n>: " .. part)
    end
    eq(parts, #terms, "one part per item")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", tsm = Tsm() })
    local P, page = fx.P, fx.win
    eq(P.ListKind(), "auctionator", "Auctionator loaded: its shopping list stays")
    Planned(fx); fx.Pick(1)
    eq(page.side.create:GetText(), "Create Auctionator list")
    eq(page.side.create.tipLines[2].left, "Makes an Auctionator shopping list of the plan.")
    eq(P.LastResult().priceCheck.method ~= "source", true, "Automatic prices from Auctionator")
    fx.settings.provider = "tsm"
    P.SettingsChanged()
    local r = Planned(fx)
    eq(r.priceCheck.method, "source", "choosing TradeSkillMaster prices from it")
    fx.Pick(1)
    eq(page.side.create:GetText(), "Create Auctionator list", "the list button does not follow the price setting")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", noList = true })
    local P, page = fx.P, fx.win
    eq((P.Usable()), true, "prices alone make it usable")
    eq(P.ListKind(), nil)
    Planned(fx); fx.Pick(1)
    eq(page.side.create:IsEnabled(), false, "no list API and no TradeSkillMaster: the list button is off")
    ok(page.side.create.tipLines[2].left:find("shopping list API changed", 1, true), "and says why")
    local n = #fx.printed
    P.CreateList(false)
    fx.Done()
    ok(n == #fx.printed or fx.printed[#fx.printed]:find("shopping list API changed", 1, true))
end

do
    local fx = Build({ atlases = "all", noList = true, tsm = Tsm() })
    eq(fx.P.ListKind(), "tsm", "TradeSkillMaster covers for a missing list API")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", auctionator = false, usable = false, feature = true, ahOpen = false, noOpen = true })
    fx.Enable()
    local usable, why = fx.P.Usable()
    eq(usable, false); eq(why, "Needs Auctionator or TradeSkillMaster.")
    fx.slash("")
    eq(fx.printed[#fx.printed], why, "the slash says what is needed")
    fx.Open("writs")
    eq(fx.win.empty:IsShown(), true, "neither addon: the page shows its empty state")
    eq(fx.win.empty.heading:GetText(), why)
    eq(fx.spec.requires, nil, "no hard requirement")
    eq(table.concat(fx.spec.optional, ","), "Auctionator,TradeSkillMaster")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", feature = true, noOpen = true, ahOpen = false, tsm = Tsm() })
    local P, Pr = fx.P, fx.ns.Prices
    eq(fx.spec.options().priceProvider, nil, "the planner has no price setting of its own")
    eq(fx.spec.options().tsmPrice, nil); eq(fx.spec.defaults.priceProvider, nil)
    ok(fx.spec.help:find("Prices under General", 1, true), "its help names the Prices choice under General")
    eq(fx.spec.uses[1], "Prices", "its page shows the price source in use")
    local changed = 0
    local real = P.SettingsChanged
    P.SettingsChanged = function() changed = changed + 1; return real() end
    Pr.ProviderChanged()
    fx.Enable()
    fx.settings.provider = "tsm"
    Pr.ProviderChanged()
    eq(changed, 1, "the planner replans when the price source changes")
    fx.settings.tsmUsual = "half"
    Pr.ProviderChanged(true)
    eq(changed, 2, "and when a TSM source text changes")
    P.SettingsChanged = real

    local input = fx.ns.WritState.Snapshot(fx.settings)
    local id, price = next(input.prices)
    ok(id and price == 20000 + (id % 17) * 1500, "the snapshot prices come from the TSM price source")
    local mi = P.MarketIndex(input, fx.settings)
    eq(mi.rep.method, "source", "the market index compares against the usual source")
    eq(mi.rep.usualUnit < mi.rep.unit, true, "the usual source here (half) is cheaper than today")
    local text = {}
    for _, line in ipairs(P.MarketLines(mi)) do text[#text + 1] = line.left end
    text = table.concat(text, "\n")
    ok(text:find("from your TSM usual price source", 1, true), "the market tooltip names the TSM source")
    ok(not text:find("Trend estimate", 1, true), "and shows no trend without a history")
    fx.settings.tsmUsual = "none"
    eq(P.MarketIndex(input, fx.settings).rep.reason, "nosource", "no usual price at all: no verdict")
    fx.settings.provider = "auctionator"
    text = {}
    for _, line in ipairs(P.MarketLines(P.MarketIndex(fx.ns.WritState.Snapshot(fx.settings), fx.settings))) do text[#text + 1] = line.left end
    ok(table.concat(text, "\n"):find("from your Auctionator history", 1, true), "Auctionator keeps its history wording")
    fx.Done()
end
