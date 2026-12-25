local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R

local REFRESH_DELAY = 0.5
local BACKGROUND_DELAY = 5
local EVENTS = {
    "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "UPDATE_FACTION", "BAG_UPDATE_DELAYED", "ZONE_CHANGED_NEW_AREA",
    "PLAYER_LEVEL_UP", "GET_ITEM_INFO_RECEIVED", "CURRENCY_DISPLAY_UPDATE", "PLAYER_MONEY", "UNIT_QUEST_LOG_CHANGED", "SKILL_LINES_CHANGED",
}
local SKILL_DELAY = 2.5

local function Shown()
    return R.window ~= nil and R.window:IsShown()
end

local function Background()
    return R.CachedModel() ~= nil and R.index ~= nil and ns.Hub ~= nil and ns.Hub.IsShown() and ns.Hub.Current() ~= R.HubSection.id
end

local function Schedule(flag, delay, key, wanted, action)
    if flag.queued then return end
    flag.queued = true
    C_Timer.After(delay, function()
        flag.queued = false
        UI.Defer(key, function()
            if wanted() then (action or R.Render)(true) end
        end)
    end)
end

local page, background, skills, redraw, rewards = {}, {}, {}, {}, {}

local function QueueRefresh()
    if (R.CachedModel() or ns.Async.Running(R.BUILD)) and not Shown() then R.outdated = true end
    if Shown() then
        Schedule(page, REFRESH_DELAY, "KLH_RepFinderRefresh", Shown)
    elseif Background() then
        Schedule(background, BACKGROUND_DELAY, "KLH_RepFinderBackground", function() return not Shown() and Background() end)
    end
end

R.QueueRefresh = QueueRefresh

local function QueueRedraw()
    if Shown() then Schedule(redraw, REFRESH_DELAY, "KLH_RepFinderRedraw", Shown, R.Redraw) end
end

local function RewardsPane()
    local p = R.window and R.window.page
    if Shown() and p and p:IsShown() and p.fm and p.rewards:IsShown() then return p end
end

local function QueueRewards()
    if not RewardsPane() then return end
    Schedule(rewards, REFRESH_DELAY, "KLH_RepFinderRewards", function() return RewardsPane() ~= nil end, function()
        local p = RewardsPane()
        p.rewards:Update(p.fm)
    end)
end

local questItems, rewardItems = { model = nil, ids = {} }, { model = nil, ids = {} }

local function Have(ids, item)
    if item and item.id and ids[item.id] == nil then ids[item.id] = item.have or 0 end
end

local function QuestItemIds(model)
    local ids = {}
    for _, fm in ipairs(model.factions or {}) do
        for _, recs in ipairs({ fm.recs or {}, fm.extra or {} }) do
            for _, rec in pairs(recs) do
                Have(ids, rec.startItem)
                for _, item in ipairs(rec.items or {}) do Have(ids, item) end
            end
        end
    end
    return ids
end

local function RewardItemIds(model)
    local ids = {}
    for _, fm in ipairs(model.factions or {}) do ns.RepFinderLogic.RewardItemIds(fm, ids) end
    return ids
end

local function Ids(cache, build)
    local model = R.CachedModel()
    if not model then return nil end
    if cache.model ~= model then cache.model, cache.ids = model, build(model) end
    return cache.ids
end

local function Names(cache, build, id)
    local ids = Ids(cache, build)
    return ids ~= nil and ids[id] ~= nil
end

local function Settled()
    return R.CachedModel() ~= nil and not R.outdated and not ns.Async.Running(R.BUILD)
end

local function BagsChanged()
    if not Settled() then return QueueRefresh() end
    for id, have in pairs(Ids(questItems, QuestItemIds) or {}) do
        if ns.Bags.Count(id) ~= have then return QueueRefresh() end
    end
    QueueRewards()
end

local function FactionChanged()
    local model = Settled() and R.CachedModel()
    if not (model and model.gates) or R.StandingCrossed(model) then return QueueRefresh() end
    R.UpdateStandings(model)
    QueueRedraw()
end

local function CurrencyChanged(id)
    local model = R.CachedModel()
    for _, entry in ipairs(ns.Data.RepCurrencies or {}) do
        local fm = model and model.byId and model.byId[entry.id]
        if fm and (id == nil or id == entry.currency) then
            for key, value in pairs(R.CurrencyModel(entry)) do fm[key] = value end
            QueueRedraw()
        end
    end
end

local HANDLERS = {
    BAG_UPDATE_DELAYED = BagsChanged,
    UPDATE_FACTION = FactionChanged,
    CURRENCY_DISPLAY_UPDATE = CurrencyChanged,
    PLAYER_MONEY = QueueRewards,
    ZONE_CHANGED_NEW_AREA = function()
        R.Retime()
        QueueRefresh()
    end,
    GET_ITEM_INFO_RECEIVED = function(id, success)
        if success and Names(questItems, QuestItemIds, id) then QueueRefresh() end
    end,
    UNIT_QUEST_LOG_CHANGED = function(unit)
        if unit == "player" then QueueRefresh() end
    end,
    SKILL_LINES_CHANGED = function()
        -- Questie reads the new professions two seconds after this event.
        if skills.queued then return end
        skills.queued = true
        C_Timer.After(SKILL_DELAY, function()
            skills.queued = false
            QueueRefresh()
        end)
    end,
}

function R.WatchEvents()
    R.RewardItems.SetChanged(function(id)
        if Names(rewardItems, RewardItemIds, id) then QueueRewards() end
    end)
    ns.QuestItemCounts.OnProgress(function(_, _, changed)
        if changed then QueueRefresh() end
    end)
    ns.Reputation.OnBonusChanged(QueueRefresh)
    local events = CreateFrame("Frame")
    for _, event in ipairs(EVENTS) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(_, event, ...)
        local handler = HANDLERS[event]
        if handler then return handler(...) end
        QueueRefresh()
    end)
end
