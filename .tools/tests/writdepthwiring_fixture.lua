-- Runs in the calling test's environment (setfenv): ns, ok and eq are that file's.
local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

return function()
    local fx = Build({ atlases = "all", feature = true, ahOpen = false, noOpen = true })
    local env, P = fx.env, fx.P
    local w = { fx = fx, env = env, P = P, settings = fx.settings }
    local A, B
    for _, r in ipairs(ns.Data.Writs) do
        if r.questID == 94289 then A = r elseif r.questID == 94261 then B = r end
    end
    w.A, w.B = A, B
    w.scan = { [A.writID] = 100, [A.itemID] = 100, [B.writID] = 150, [B.itemID] = 150 }
    w.ages = {}
    w.listings = {}
    w.sent = {}
    local history = { [tostring(A.itemID)] = { { available = 0 } }, [tostring(A.writID)] = { { available = 7 } } }
    _G.Auctionator = {
        API = { v1 = {
            GetAuctionPriceByItemID = function(_, id) return w.scan[id] end,
            GetAuctionAgeByItemID = function(_, id) return w.ages[id] end,
            ConvertToSearchString = function(_, t) return t.searchString end,
            CreateShoppingList = function() end,
        } },
        Database = { GetPriceHistory = function(_, key) return w.history and w.history(key) or history[key] or {} end },
    }
    _G.C_AuctionHouse = {
        MakeItemKey = function(id) return { itemID = id } end,
        GetItemKeyInfo = function() return {} end,
        IsThrottledMessageSystemReady = function() return true end,
        SendSearchQuery = function(key) w.sent[#w.sent + 1] = key.itemID end,
        GetNumCommoditySearchResults = function(id) return #(w.listings[id] or {}) end,
        GetCommoditySearchResultInfo = function(id, i) return w.listings[id][i] end,
        GetNumItemSearchResults = function() return 0 end,
        GetItemSearchResultInfo = function() end,
    }
    local host = CreateFrame("Frame", "AuctionHouseFrame", UIParent)
    host:SetSize(800, 600)
    _G.AuctionHouseFrame = host
    fx.Enable(true)

    w.listings[A.writID] = { { unitPrice = 5000, quantity = 3, itemID = A.writID } }
    w.listings[A.itemID] = { { unitPrice = 100, quantity = 9, itemID = A.itemID } }
    w.listings[B.writID] = { { unitPrice = 150, quantity = 2, itemID = B.writID } }
    w.listings[B.itemID] = { { unitPrice = 150, quantity = 1, itemID = B.itemID } }

    function w.Page() return fx.win end
    function w.Controls() return fx.win.controls end
    function w.Summary() return fx.win.side.summary:GetText() end
    function w.Click(button) env.Fire(button, "OnClick") end
    function w.Search() env.Fire(fx.win.controls.search, "OnClick") end
    function w.SearchLabel() return fx.win.controls.search:GetText() end
    function w.SearchOn() return fx.win.controls.search:IsEnabled() end
    function w.SearchTip() local t = fx.win.controls.search.tipLines return t and t[2].left end
    function w.CreateOn() return fx.win.side.create:IsEnabled() end
    function w.CreateTip()
        local t = fx.win.side.create.tipLines
        return t and t[2].left
    end
    function w.Rows() return #fx.win.options + #fx.win.lines + #fx.win.headers end
    function w.Selected()
        for _, row in ipairs(fx.win.options) do if row.selected then return row end end
    end
    function w.FirstRow()
        local r = P.LastResult()
        if not (r and r.plan) then return "" end
        for _, e in ipairs(P.Entries(r)) do
            if not e.header then return e.text end
        end
        return ""
    end
    function w.Tick() env.RunTimers(1) end
    function w.AHShow() env.FireEvent("AUCTION_HOUSE_SHOW") end
    function w.AHClose() env.FireEvent("AUCTION_HOUSE_CLOSED") end
    function w.Event(...) env.FireEvent(...) end
    function w.ClearSent() for i = #w.sent, 1, -1 do w.sent[i] = nil end end
    function w.Answer()
        for _ = 1, 20 do
            local id = w.sent[#w.sent]
            if id then
                w.sent[#w.sent] = nil
                env.FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", id)
            end
            w.Tick()
            if #w.sent == 0 and #env.timers == 0 then break end
        end
    end
    function w.OpenHub() fx.hubfx.Open("writs"); env.RunTimers() end
    function w.Away() fx.hubfx.Other(); fx.hubfx.Open("other"); env.RunTimers() end
    function w.Reopen() w.Away(); w.OpenHub() end
    function w.AHButton()
        for _, f in ipairs(env.frames) do
            if f.kind == "Button" and f.text == "Writ Planner" then return f end
        end
    end
    function w.Watcher()
        for _, f in ipairs(env.frames) do
            if f.scripts.OnUpdate and f.events.AUCTION_HOUSE_SHOW then return f end
        end
    end
    return w
end
