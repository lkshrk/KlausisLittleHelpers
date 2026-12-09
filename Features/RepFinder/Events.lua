local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R

local REFRESH_DELAY = 0.5
local BACKGROUND_DELAY = 5
local EVENTS = {
    "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "UPDATE_FACTION", "BAG_UPDATE_DELAYED", "ZONE_CHANGED_NEW_AREA",
    "PLAYER_LEVEL_UP", "GET_ITEM_INFO_RECEIVED", "CURRENCY_DISPLAY_UPDATE", "PLAYER_MONEY", "UNIT_QUEST_LOG_CHANGED",
}
local RETIME = { QUEST_TURNED_IN = true, QUEST_ACCEPTED = true, QUEST_REMOVED = true, UPDATE_FACTION = true, ZONE_CHANGED_NEW_AREA = true }


local function Shown()
    return R.window ~= nil and R.window:IsShown()
end

local function Background()
    return R.window ~= nil and R.index ~= nil and ns.Hub ~= nil and ns.Hub.IsShown() and ns.Hub.Current() ~= R.HubSection.id
end

local function Schedule(flag, delay, key, wanted)
    if flag.queued then return end
    flag.queued = true
    C_Timer.After(delay, function()
        flag.queued = false
        UI.Defer(key, function()
            if wanted() then R.Render() end
        end)
    end)
end

local page, background = {}, {}

local function QueueRefresh()
    if R.window and R.window.model and not Shown() then R.outdated = true end
    if Shown() then
        Schedule(page, REFRESH_DELAY, "KLH_RepFinderRefresh", Shown)
    elseif Background() then
        Schedule(background, BACKGROUND_DELAY, "KLH_RepFinderBackground", function() return not Shown() and Background() end)
    end
end

R.QueueRefresh = QueueRefresh

function R.WatchEvents()
    R.RewardItems.SetChanged(function(id)
        local model = R.window and R.window.model
        for _, fm in ipairs(model and model.factions or {}) do
            for _, group in ipairs(ns.RepFinderLogic.RewardGroups(fm.rewards)) do
                for _, item in ipairs(group.items) do
                    if item == id then QueueRefresh(); return end
                    local costs = ns.Data and ns.Data.RepRewardCosts and ns.Data.RepRewardCosts[fm.faction.id]
                    for _, cost in ipairs(costs and costs[item] or {}) do
                        if cost.kind == "item" and cost.id == id then QueueRefresh(); return end
                    end
                end
            end
        end
    end)
    ns.QuestItemCounts.OnProgress(function(_, _, changed)
        if changed then QueueRefresh() end
    end)
    local events = CreateFrame("Frame")
    for _, event in ipairs(EVENTS) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(_, event, id, success)
        if event == "GET_ITEM_INFO_RECEIVED" then
            if not success then return end
            local model = R.window and R.window.model
            for _, fm in ipairs(model and model.factions or {}) do
                for _, recs in ipairs({ fm.recs or {}, fm.extra or {} }) do
                    for _, rec in pairs(recs) do
                        if rec.startItem and rec.startItem.id == id then QueueRefresh(); return end
                        for _, item in ipairs(rec.items or {}) do
                            if item.id == id then QueueRefresh(); return end
                        end
                    end
                end
            end
            return
        end
        if event == "UNIT_QUEST_LOG_CHANGED" and id ~= "player" then return end
        if RETIME[event] then R.Retime() end
        QueueRefresh()
    end)
end
