local _, ns = ...
local L = ns.RepFinderLogic

local R = ns.RepFinder or {}
ns.RepFinder = R

R.view = { faction = nil, selected = {}, expanded = {}, detailChain = {} }

function R.Settings()
    return ns.GetSettings("RepFinder")
end

local generation = 0
local closed = false
local waiting = false

local function MatchingRoute()
    local planner, state = ns.RoutePlanner, ns.RouteState
    local meta = state and state.Meta()
    return planner and state and state.Start() and meta
        and meta.faction == R.view.faction and R.view.faction ~= nil
end

local function ScheduleExpiry()
    generation = generation + 1
    local current = generation
    waiting = MatchingRoute()
    if waiting or not closed or not R.view.faction then return end
    C_Timer.After(300, function()
        if current ~= generation or not closed then return end
        if MatchingRoute() then waiting = true; return end
        R.ShowOverview()
    end)
end

function R.SessionStart()
    generation = generation + 1
    closed, waiting = false, false
    R.view.faction = nil
    R.Settings().lastFaction = nil
end

function R.SelectionOpened()
    closed, waiting = false, false
    generation = generation + 1
end

function R.SelectionClosed()
    closed = true
    ScheduleExpiry()
end

function R.RouteChanged()
    if not closed then return end
    if MatchingRoute() then
        generation = generation + 1
        waiting = true
    elseif waiting then
        waiting = false
        ScheduleExpiry()
    end
end

function R.OpenFaction(id)
    R.view.faction = id
    R.Settings().lastFaction = id
end

function R.ShowOverview()
    R.view.faction = nil
    R.Settings().lastFaction = nil
end

function R.StepFaction(model, delta)
    local list = model.factions
    local count = #list
    if count == 0 then return end
    local current = model.byId[R.view.faction]
    local index = 0
    for i, fm in ipairs(list) do
        if fm == current then index = i break end
    end
    local target = list[(index - 1 + delta) % count + 1]
    if index == 0 then target = delta < 0 and list[count] or list[1] end
    R.OpenFaction(target.faction.id)
end

function R.Select(factionId, questId)
    R.view.selected[factionId] = questId
end

function R.ToggleExpanded(questId)
    R.view.expanded[questId] = not R.view.expanded[questId] or nil
end

function R.ToggleDetailChain(questId)
    R.view.detailChain[questId] = not R.view.detailChain[questId] or nil
end

function R.ToggleHideFinished()
    local s = R.Settings()
    s.hideFinished = not s.hideFinished
end

local function Collapsed()
    local s = R.Settings()
    if type(s.collapsed) ~= "table" then s.collapsed = { repeatable = true, later = true } end
    return s.collapsed
end

function R.IsCollapsed(key)
    local v = Collapsed()[key]
    if v == nil then return key == "repeatable" or key == "later" end
    return v == true
end

function R.SetCollapsed(key, on)
    Collapsed()[key] = on and true or false
end

local function Prune(set, recs)
    for id in pairs(set) do
        if not recs[id] then set[id] = nil end
    end
end

function R.Reconcile(model)
    if model.loading or model.notice or model.questsUnavailable then return end
    local view = R.view
    if view.faction == nil then
        local last = R.Settings().lastFaction
        if last and model.byId[last] then view.faction = last
        elseif last then R.Settings().lastFaction = nil end
    elseif not model.byId[view.faction] then
        R.ShowOverview()
    end
    local fm = view.faction and model.byId[view.faction]
    if not fm then return end
    local sel = view.selected[view.faction]
    if not (sel and fm.recs[sel]) then view.selected[view.faction] = L.FirstQuest(fm.groups) end
    Prune(view.expanded, fm.recs)
    Prune(view.detailChain, fm.recs)
end
