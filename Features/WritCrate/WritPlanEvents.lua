local _, ns = ...

ns.WritPlanner = ns.WritPlanner or {}
local P = ns.WritPlanner

local depth = P.depth

local OBSERVE_EVENTS = {
    "QUEST_COMPLETE", "QUEST_TURNED_IN", "UPDATE_FACTION", "CURRENCY_DISPLAY_UPDATE", "BAG_UPDATE_DELAYED",
}

function P.RegisterObservers()
    local W = ns.WritState
    local sealed = ns.Data.SealedCrates or {}
    local learner = W.Learner.New({ data = ns.Data, observed = W.Observed })

    local function Record(observations)
        for _, event in ipairs(observations) do W.Record(event) end
    end

    local frame = CreateFrame("Frame")
    for _, event in ipairs(OBSERVE_EVENTS) do frame:RegisterEvent(event) end
    frame:SetScript("OnEvent", function(_, event, a, _, c)
        if event == "QUEST_COMPLETE" then
            Record(learner:OnQuestComplete(GetQuestID(), W.Standing))
        elseif event == "QUEST_TURNED_IN" then
            local observations, due = learner:OnTurnedIn(a, GetTime())
            Record(observations)
            if due then C_Timer.After(W.Learner.WINDOW, function() Record(learner:Tick(due, W.Standing)) end) end
        elseif event == "UPDATE_FACTION" then
            Record(learner:OnFaction(W.Standing))
        elseif event == "CURRENCY_DISPLAY_UPDATE" then
            Record(learner:OnCurrency(a, c, GetTime()))
        else
            Record(learner:OnBags(W.SealedCounts(sealed), GetTime()))
        end
    end)
    learner:OnBags(W.SealedCounts(sealed), GetTime())
end

local EVENTS = {
    "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "PLAYERBANKSLOTS_CHANGED", "BANK_TABS_CHANGED", "BAG_UPDATE_DELAYED",
    "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
    "ITEM_KEY_ITEM_INFO_RECEIVED",
}
local QUEUE_EVENTS = {
    COMMODITY_SEARCH_RESULTS_UPDATED = true, ITEM_SEARCH_RESULTS_UPDATED = true,
    AUCTION_HOUSE_THROTTLED_SYSTEM_READY = true, ITEM_KEY_ITEM_INFO_RECEIVED = true,
}

local settingsStale = false

function P.SettingsChanged()
    settingsStale = settingsStale or P.LastResult() ~= nil
    P.StopDepth()
    P.ForgetShown()
    P.ForgetMarket()
    P.RestoreCompleted()
    P.MarkStale()
    P.CancelNames()
    local function Refresh()
        local last = P.LastResult()
        if last then P.Show(last) elseif settingsStale then P.ShowIdle(true) end
        settingsStale = false
        if depth.ahOpen then
            P.PaintMarket()
            if not P.Scanning() then P.RefreshMarket() end
        end
    end
    if InCombatLockdown() then
        ns.UI.Defer("KLH_WritPlannerSettings", Refresh)
    else
        Refresh()
    end
end

function P.WatchEvents()
    local events = CreateFrame("Frame")
    local valid = _G.C_EventUtils and _G.C_EventUtils.IsEventValid
    for _, event in ipairs(EVENTS) do
        if not valid or valid(event) then events:RegisterEvent(event) end
    end
    local bankOpen = false
    local liveApi = ns.WritDepth.LiveApi()
    depth.queue = liveApi and ns.WritDepth.NewQueue(liveApi)
    events:SetScript("OnEvent", function(_, event, arg)
        if event == "AUCTION_HOUSE_SHOW" then
            if not P.Usable() then return end
            P.OnAHOpened()
            if depth.queue then depth.queue:OnEvent(event) end
            P.ShowAHButton(false)
            P.WatchScan(events)
            C_Timer.After(0, P.RefreshMarket)
        elseif event == "AUCTION_HOUSE_CLOSED" then
            events:SetScript("OnUpdate", nil)
            P.OnAHClosed()
            if depth.queue then depth.queue:OnEvent(event) end
            if P.CloseAttachedWindow then P.CloseAttachedWindow() end
            P.HideAHButton()
        elseif QUEUE_EVENTS[event] then
            if depth.queue then depth.queue:OnEvent(event, arg) end
        elseif event == "BANKFRAME_OPENED" then
            bankOpen = true
            ns.WritState.ScanBank()
        elseif event == "BANKFRAME_CLOSED" then
            bankOpen = false
        elseif bankOpen then
            ns.WritState.ScanBank()
        end
    end)
end
