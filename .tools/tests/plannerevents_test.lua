local charStore = {}
local names = { "CreateFrame", "C_Timer", "GetTime", "GetQuestID", "C_Item", "C_Container", "C_Reputation", "C_CurrencyInfo",
    "UnitFactionGroup", "UnitLevel", "KLH_CharDB", "Auctionator", "InCombatLockdown", "C_QuestLog", "Enum", "print",
    "GetServerTime", "date", "C_EventUtils", "AuctionHouseFrame", "AuctionatorTabs_Shopping", "geterrorhandler", "UISpecialFrames" }
local saved = {}
for _, k in ipairs(names) do saved[k] = rawget(_G, k) end

local Mock
Mock = setmetatable({}, { __index = function() return Mock end, __call = function() return Mock end })
local frames = {}
local function NewFrame(kind)
    local f = setmetatable({ events = {} }, { __index = Mock })
    f.RegisterEvent = function(self, e) self.events[e] = true end
    f.UnregisterEvent = function(self, e) self.events[e] = nil end
    f.SetScript = function(self, name, fn) if name == "OnUpdate" then self.onUpdate = fn else self.handler = fn end end
    if kind == "EditBox" then f.GetText = function() return "125" end; f.isTarget = true end
    frames[#frames + 1] = f
    return f
end
local function Fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.handler then f.handler(f, event, ...) end
    end
end

local now, timers, printed = 100, {}, {}
local counts, itemNames, requested = {}, {}, {}
local repTotal = 1000
local currency = { quantity = 40 }
local lists = {}

local tabClicks = 0
local good, problem = pcall(function()
    local reported = {}
    _G.geterrorhandler = function() return function(e) reported[#reported + 1] = tostring(e) end end
    _G.print = function(s) printed[#printed + 1] = tostring(s) end
    addon("Core/Core.lua")
    ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
    _G.CreateFrame = function(kind) return NewFrame(kind) end
    _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    _G.GetTime = function() return now end
    _G.GetServerTime = function() return 1700000000 end
    _G.date = os.date
    _G.InCombatLockdown = function() return false end
    _G.UnitFactionGroup = function() return "Alliance" end
    _G.UnitLevel = function() return 30 end
    charStore = {}
    _G.C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() end }
    _G.C_Item = {
        GetItemCount = function(id) return counts[id] or 0 end,
        GetItemNameByID = function(id) return itemNames[id] end,
        RequestLoadItemDataByID = function(id) requested[#requested + 1] = id end,
    }
    _G.C_Reputation = { GetFactionDataByID = function()
        return { reaction = 4, currentStanding = repTotal, currentReactionThreshold = 0, nextReactionThreshold = 3000 }
    end }
    _G.C_CurrencyInfo = { GetCurrencyInfo = function() return currency end }

    ns.IS_FOREVER = true
    addon("Data/Writs.lua"); addon("Data/WaylaidCrates.lua")
    addon("Features/WritCrate/WritCrateSearch.lua"); addon("Features/WritCrate/WritCrateState.lua"); addon("Features/WritCrate/WritCrateDepth.lua")
    local W = ns.WritState
    local scans = 0
    W.ScanBank = function() scans = scans + 1 end

    local spec, slash
    addon("Core/UI.lua")
    ns.UI.Defer = function(_, fn) fn() end
    setmetatable(ns.UI, { __index = function() return Mock end })
    local btns = {}
    ns.UI.Style = setmetatable({ Button = function(_, opts)
        local b = setmetatable({ fn = opts.onClick }, { __index = Mock })
        b.SetShown = function(self, on) self.shown = on end
        b.Hide = function(self) self.shown = false end
        btns[opts.text] = b
        return b
    end }, { __index = Mock })
    local hubCalls = {}
    local P
    local view
    local function OpenView()
        view.shown = true
        P.Open()
        P.SyncAHButton()
    end
    local function HideView()
        view.shown = false
        P.StopAll()
        P.SyncAHButton()
    end
    ns.Hub = {
        Toggle = function(id)
            hubCalls[#hubCalls + 1] = "toggle:" .. id
            if view.shown then HideView() else OpenView() end
        end,
        Open = function(id) hubCalls[#hubCalls + 1] = "open:" .. id; OpenView() end,
        Refresh = function() end,
    }
    ns.WritPage = { HubSection = { id = "writs" } }
    local settings = { countBank = false }
    ns.GetSettings = function() return settings end
    ns.RegisterFeature = function(s) spec = s end
    ns.RegisterSlashCommand = function(_, fn) slash = fn end
    addon("Features/WritCrate/WritCrateHistory.lua")
    _G.UISpecialFrames = {}
    addon("Features/WritCrate/WritPlanCore.lua"); addon("Features/WritCrate/WritPlanOptions.lua"); addon("Features/WritCrate/WritPlanPrice.lua"); addon("Features/WritCrate/WritPlanRows.lua"); addon("Features/WritCrate/WritPlanText.lua"); addon("Features/WritCrate/WritPlanRun.lua"); addon("Features/WritCrate/WritPlanDepth.lua"); addon("Features/WritCrate/WritPlanList.lua"); addon("Features/WritCrate/WritPlanEvents.lua"); addon("Features/WritCrate/UI/AHHost.lua"); addon("Features/WritCrate/UI/AHButton.lua"); addon("Features/WritCrate/WritCratePlanner.lua")

    P = ns.WritPlanner
    local targetText, drawn, draws = "125", nil, 0
    view = { shown = false }
    function view.Ready() return true end
    function view.IsShown() return view.shown end
    function view.TargetText() return targetText end
    function view.SetTargetText(text) targetText = text end
    function view.Draw(_, ds) drawn = ds; draws = draws + 1 end
    P.SetView(view)
    P.ToggleWindow = function() ns.Hub.Toggle("writs") end
    P.OpenWindow = function() ns.Hub.Open("writs") end

    _G.AuctionHouseFrame = setmetatable({ IsShown = function() return false end }, { __index = Mock })
    ok(spec.launcher and spec.launcher.onClick, "planner has a helpers menu launcher")
    eq(spec.hub and spec.hub.section, nil, "the planner has no hub section")
    _G.Auctionator = { API = { v1 = {} } }
    spec.enable()
    slash("")
    ok(printed[#printed]:find("Auctionator's API changed", 1, true), "API change named: " .. tostring(printed[#printed]))
    eq(#hubCalls, 0, "an unusable API opens nothing")
    frames = {}

    local row = ns.Data.Writs[1]
    for _, r in ipairs(ns.Data.Writs) do if r.questID == 94289 then row = r end end
    _G.Auctionator = { API = { v1 = {
        GetAuctionPriceByItemID = function(_, id) return ({ [row.writID] = 2000, [row.itemID] = 2398 })[id] end,
        ConvertToSearchString = function(_, t) return t.searchString .. "x" .. t.quantity end,
        CreateShoppingList = function(_, name, terms) lists[#lists + 1] = { name = name, terms = terms } end,
    } } }
    spec.enable()

    Fire("BANKFRAME_OPENED"); eq(scans, 1, "bank read on open")
    Fire("PLAYERBANKSLOTS_CHANGED"); eq(scans, 2, "bank change read while open")
    Fire("BANKFRAME_CLOSED"); eq(scans, 2, "closing reads nothing")
    Fire("PLAYERBANKSLOTS_CHANGED"); Fire("BAG_UPDATE_DELAYED"); eq(scans, 2, "no reads while closed")

    _G.C_Container = { GetContainerNumSlots = function() error("full bag scan") end }
    counts[248768] = 2
    Fire("BAG_UPDATE_DELAYED")
    counts[248768] = 1
    Fire("BAG_UPDATE_DELAYED")
    Fire("CURRENCY_DISPLAY_UPDATE", W.FAVOR_CURRENCY, 60, 20)
    eq(charStore.WritCratePlanner.observed.sealedFavor["artisan:gathered"], 20, "sealed departure via item counts")
    _G.C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() end }

    local function TurnIn(gain)
        _G.GetQuestID = function() return row.questID end
        Fire("QUEST_COMPLETE")
        Fire("QUEST_TURNED_IN", row.questID)
        repTotal = repTotal + gain
        Fire("UPDATE_FACTION")
    end
    TurnIn(row.rep * 3)
    local wr = charStore.WritCratePlanner.observed.writRep
    eq(wr and wr[row.tier] and wr[row.tier].rep, nil, "gain far from the row rep not learned")
    TurnIn(row.rep)
    eq(wr[row.tier].rep, row.rep, "plausible gain learned")

    eq(type(P.SetView), "function", "the controller draws through a view seam")
    slash("")
    eq(hubCalls[#hubCalls], "toggle:writs", "slash opens the hub on Writs")
    eq(#hubCalls, 1, "once")
    eq(#_G.UISpecialFrames, 0, "the planner adds no Escape frame of its own")
    ok(drawn and drawn.summary.text:find("Search at the auction house to see a plan.", 1, true), "the idle draw state says to search at the auction house")
    eq(drawn.searchActive, false, "search is inactive away from the auction house")
    eq(drawn.searchTip, "Search at the auction house.", "the search tip names the auction house")
    slash("")
    eq(view.shown, false, "slash again closes it")
    eq(hubCalls[#hubCalls], "toggle:writs")
    do
        local bare = { Ready = function() return true end, IsShown = function() return true end,
            TargetText = function() return "125" end, SetTargetText = function() end, Draw = function() draws = draws + 1 end }
        P.SetView(bare)
        local scanningStub = ns.WritDepth.AuctionatorScanning
        P.ShowIdle()
        local idle = P.DrawState({ idle = true, offline = false, mode = "rep", standing = W.Standing(), cands = { unpriced = {} }, input = {} })
        eq(idle.searchText, "Search", "idle draw state offers Search")
        eq(idle.searchActive, false, "AH closed: search inactive")
        P.depth.ahOpen = true
        ns.WritDepth.AuctionatorScanning = function() return true end
        local before = draws
        eq(P.SyncScanState(), true, "a view whose Draw returns nothing still gets scan syncing")
        ok(draws > before, "the scan change was drawn")
        local scanIdle = P.DrawState({ idle = true, offline = false, mode = "rep", standing = W.Standing(), cands = { unpriced = {} }, input = {} })
        eq(scanIdle.searchActive, false, "scanning: search inactive")
        ok(scanIdle.searchTip:find("scanning", 1, true), "scanning: tip says why")
        eq(scanIdle.createOn, false, "nothing picked: create inactive")
        P.Search()
        local waiting = P.LastResult()
        ok(waiting and waiting.waiting, "search during a scan waits")
        local busy = P.DrawState(waiting)
        eq(busy.searchText, "Cancel", "waiting: button cancels")
        eq(busy.searchActive, true, "waiting: cancel is active")
        eq(busy.searchTip, nil, "waiting: no tip")
        local calls = {}
        local cancel, search = P.Cancel, P.Search
        P.Cancel = function() calls[#calls + 1] = "cancel" end
        P.Search = function() calls[#calls + 1] = "search" end
        P.SearchClick()
        P.Cancel, P.Search = cancel, search
        P.Cancel()
        ns.WritDepth.AuctionatorScanning = function() return false end
        eq(P.LastResult(), nil, "cancel clears the waiting result")
        P.Cancel, P.Search = function() calls[#calls + 1] = "cancel" end, function() calls[#calls + 1] = "search" end
        P.SearchClick()
        P.Cancel, P.Search = cancel, search
        eq(table.concat(calls, ","), "cancel,search", "SearchClick cancels a running search and searches otherwise")
        local boom = function() error("view read") end
        P.SetView({ Ready = boom, IsShown = boom, TargetText = boom, SetTargetText = boom, Draw = boom })
        ok(pcall(P.DrawState, waiting), "DrawState reads no view")
        P.depth.ahOpen = false
        ns.WritDepth.AuctionatorScanning = scanningStub
        P.SetView(view)
    P.ToggleWindow = function() ns.Hub.Toggle("writs") end
    P.OpenWindow = function() ns.Hub.Open("writs") end
        view.shown = false
    end
    slash("")
    eq(view.shown, true, "slash opens the planner away from the auction house")
    slash("")
    eq(view.shown, false)
    view.shown = false
    spec.launcher.onClick()
    eq(hubCalls[#hubCalls], "toggle:writs", "the launcher opens the same page")
    eq(view.shown, true)
    local scanning = ns.WritDepth.AuctionatorScanning
    ns.WritDepth.AuctionatorScanning = function() return true end
    P.SearchClick()
    eq(ns.WritPlanner.LastResult(), nil, "search away from the auction house cannot create a result")
    ns.WritDepth.AuctionatorScanning = scanning
    local originalIndex = ns.WritPlanner.MarketIndex
    ns.WritPlanner.MarketIndex = function() error("market failure") end
    Fire("AUCTION_HOUSE_SHOW")
    for _, fn in ipairs(timers) do fn() end
    ok(reported[#reported] and reported[#reported]:find("market failure", 1, true), "market errors reach error handler")
    ns.WritPlanner.MarketIndex = originalIndex
    eq(view.shown, true)
    P.SearchClick()
    local completed = ns.WritPlanner.LastResult()
    ok(completed ~= nil, "search at AH completes")
    ok(view.shown, "the planner is visible before AH closes")
    Fire("AUCTION_HOUSE_CLOSED")
    ok(view.shown, "closing the AH never hides the planner")
    eq(btns["Writ Planner"].shown, false, "the AH button hides with the AH")
    eq(ns.WritPlanner.LastResult(), completed, "closing AH retains completed result")
    ok(drawn.summary.text:find("Calculated:", 1, true), "offline result displays calculation time")
    ok(drawn.summary.text:find("|cffffd100Prices may have changed - search again to refresh.|r", 1, true), "offline stale warning is yellow")
    HideView()
    Fire("AUCTION_HOUSE_SHOW")
    ok(not view.shown, "opening the AH keeps a closed planner closed")
    eq(btns["Writ Planner"].shown, true, "so the docked button shows instead")
    btns["Writ Planner"].fn()
    eq(hubCalls[#hubCalls], "open:writs", "the AH button opens the Writs page")
    eq(btns["Writ Planner"].shown, false, "and hides while the page shows")
    HideView()
    Fire("AUCTION_HOUSE_CLOSED")
    ok(not view.shown, "closing the AH does not pop a closed planner open")
    local before = draws
    Fire("AUCTION_HOUSE_SHOW")
    Fire("AUCTION_HOUSE_CLOSED")
    eq(draws, before, "a closed planner is not drawn")
    OpenView()
    P.SearchClick()
    eq(ns.WritPlanner.LastResult(), completed, "offline search retains completed result")
    P.SetMode("favor")
    eq(ns.WritPlanner.LastResult(), completed, "offline mode retains completed result")
    P.Reset()
    eq(ns.WritPlanner.LastResult(), completed, "offline reset retains completed result")
    spec.onReset()
    eq(ns.WritPlanner.LastResult(), completed, "profile reset retains completed result")
    Fire("AUCTION_HOUSE_SHOW")
    eq(ns.WritPlanner.LastResult(), completed, "returning to AH retains result")
    ok(drawn.summary.text:find("Calculated:", 1, true), "result displays calculation time")
    ok(drawn.summary.text:find("Prices may have changed - search again to refresh.", 1, true), "return warns prices may be stale")
    P.Pick(1)
    local function create() P.CreateList(false) end
    itemNames[row.itemID] = "Couteau"
    create()
    eq(#lists, 0, "list waits for missing names"); eq(#requested, 1); eq(requested[1], row.writID)
    create()
    eq(#requested, 1, "second click while waiting requests nothing")
    itemNames[row.writID] = "Ordre"
    Fire("GET_ITEM_INFO_RECEIVED", row.writID, true)
    eq(#lists, 1, "list built once the names arrive")
    local function Listening()
        for _, f in ipairs(frames) do if f.events.GET_ITEM_INFO_RECEIVED then return true end end
        return false
    end
    eq(Listening(), false, "the item-info listener is gone once the names arrived")
    eq(tabClicks, 0, "AH closed: no tab switch")
    local joined = table.concat(lists[1].terms, ";")
    ok(joined:find("Ordrex1", 1, true) and joined:find("Couteaux1", 1, true), joined)
    itemNames[row.itemID], itemNames[row.writID] = nil, nil
    requested = {}
    create()
    eq(#requested, 2); eq(#lists, 1)
    for _, fn in ipairs(timers) do fn() end
    eq(#lists, 2, "timeout builds the list with data names")
    eq(Listening(), false, "and after the timeout")

    _G.AuctionHouseFrame = { IsShown = function() return true end }
    _G.AuctionatorTabs_Shopping = { Click = function() tabClicks = tabClicks + 1 end }
    local fired = {}
    _G.Auctionator.Shopping = { ListManager = { GetByName = function(_, name) return { name = name } end },
        Tab = { Events = { ListSearchRequested = "list search" } } }
    _G.Auctionator.EventBus = {
        RegisterSource = function(self) return self end, UnregisterSource = function(self) return self end,
        Fire = function(self, _, event, list) fired[#fired + 1] = { event = event, list = list } return self end,
    }
    create()
    for _, fn in ipairs(timers) do fn() end
    eq(tabClicks, 1, "AH open: Shopping tab shown")
    eq(fired[1] and fired[1].event, "list search", "our list opened and searched")
    eq(fired[1] and fired[1].list and fired[1].list.name, lists[#lists].name)
    _G.Auctionator.EventBus = { Fire = function() error("internal changed") end }
    create()
    for _, fn in ipairs(timers) do fn() end
    eq(tabClicks, 2, "tab still shown when Auctionator internals change")

    itemNames[row.itemID], itemNames[row.writID] = nil, nil
    local beforeOldRequest = #lists
    create()
    local oldTimeout = timers[#timers]
    P.SearchClick()
    Fire("GET_ITEM_INFO_RECEIVED", row.itemID, true)
    Fire("GET_ITEM_INFO_RECEIVED", row.writID, true)
    oldTimeout()
    eq(#lists, beforeOldRequest, "old name request cannot create list after new search")
    create()
    Fire("GET_ITEM_INFO_RECEIVED", row.itemID, true)
    Fire("GET_ITEM_INFO_RECEIVED", row.writID, true)
    eq(#lists, beforeOldRequest + 1, "new search can start its own name request")

    local savedGoal = charStore.WritCratePlanner.plan.goal
    local savedTarget = charStore.WritCratePlanner.plan.target
    targetText = "200"
    ns.WritDepth.ScanOutdated = function() return true end
    local pendingScan = false
    ns.WritDepth.StartScan = function() pendingScan = true; return true end
    ns.WritDepth.AuctionatorScanning = function() return pendingScan end
    P.SearchClick()
    targetText = "125"
    ns.WritPlanner.Cancel()
    eq(charStore.WritCratePlanner.plan.goal, savedGoal, "cancel preserves completed goal")
    eq(charStore.WritCratePlanner.plan.target, savedTarget, "cancel preserves completed target")
    ns.WritDepth.AuctionatorScanning = scanning

    local countBeforeStale = #lists
    repTotal = repTotal + 1
    HideView()
    spec.launcher.onClick()
    ok(drawn.summary.text:find("Progress changed - search again before shopping.", 1, true), "stale progress is visible")
    create()
    eq(#lists, countBeforeStale, "stale progress cannot create a shopping list")
    repTotal = repTotal - 1
    local serverTime = _G.GetServerTime
    _G.GetServerTime = function() return 1700000000 + 3 * 86400 end
    HideView()
    spec.launcher.onClick()
    ok(not drawn.summary.text:find("search again before shopping", 1, true), "a passed daily reset leaves the result usable")
    ok(not ns.WritPlanner.Stale(ns.WritPlanner.LastResult()), "only progress makes a result stale")
    _G.GetServerTime = serverTime

    currency = nil
    local st = W.Standing()
    eq(st.favor, nil, "no currency data leaves favor unknown")
    local warned = 0
    for _, line in ipairs(printed) do if line:find("no Merchant's Favor data", 1, true) then warned = warned + 1 end end
    W.Standing()
    local again = 0
    for _, line in ipairs(printed) do if line:find("no Merchant's Favor data", 1, true) then again = again + 1 end end
    eq(warned, 1); eq(again, 1, "printed once")
end)
for _, k in ipairs(names) do _G[k] = saved[k] end
ok(good, tostring(problem))
