local _, ns = ...

local RP = {}
ns.RoutePlanner = RP

local KEY = "TurnInRoute"
local RESTORE_DELAY = 3

local V, W, Pause, TV = ns.RouteView, ns.RouteWaypoints, ns.RoutePause, ns.RouteTravel
local St, Src, SPG = ns.RouteState, ns.RouteSources, ns.RouteShortestPath
local window, finished, turnInRefresh, emptyMessage
local restoreDue = false
local legs = St.legs

RP.RegisterSource = Src.Register
RP.Sources = Src.List
RP.Collect = Src.Collect
RP.MergeStops = Src.Merge
RP.WaypointSteps = Src.WaypointSteps
RP.PlanSources = Src.PlanSources
RP.Intent = Src.Intent
RP.UsingShortestPath = SPG.Using
RP.SettingsChanged = SPG.SettingsChanged
RP.Plan = TV.Plan
RP.TravelTimes = TV.TravelTimes

function RP.Ready()
    return window ~= nil
end

function RP.Active()
    return #legs > 0
end

local function Render()
    local tomtom, paused = W.Has(), Pause.IsPaused()
    local keys = St.Meta().keys
    local source = keys and #keys == 1 and Src.Get(keys[1]) or nil
    local words = source and { verb = source.verb, refreshTip = source.refreshTip, finishedText = source.finishedText, empty = source.empty }
    window:SetTitle(source and source.windowTitle or "Quest Route")
    window:Render(ns.RouteRows.View(legs, { arrowLeg = W.ArrowLeg(), paused = paused, words = words,
        finished = finished, empty = not finished, emptyMessage = emptyMessage, tomtom = tomtom }), { tomtom = tomtom, paused = paused })
end
function RP.ShowEmpty(keys, message)
    if finished then return end
    finished, emptyMessage = false, message
    St.SetMeta(keys)
    Render()
    window:Show()
end
local function SourceRefreshKeys()
    local keys = St.Meta().keys
    if not keys or #keys == 0 then return end
    for _, key in ipairs(keys) do
        local source = Src.Get(key)
        if not (source and source.refresh) then return end
    end
    return keys
end
function RP.RefreshRoute()
    local keys = SourceRefreshKeys()
    if keys then
        RP.PlanSources(CopyTable(keys), ns.GetSettings(KEY), ns.Print, function() return ns.GetSettings(KEY) end)
    elseif turnInRefresh then
        turnInRefresh()
    end
end
local function ArrowTarget(leg)
    if W.Navigable(leg.stop) then return true end
    for _, step in ipairs(leg.steps) do
        if step.kind == "entrance" and not step.passed then return true end
    end
    return false
end

local function Refresh()
    local first, arrow = nil, nil
    for _, leg in ipairs(legs) do
        if not leg.done then
            first = first or leg
            if not arrow and ArrowTarget(leg) then arrow = leg end
        end
    end
    if not first then
        St.SetStart(nil)
        Pause.Clear()
    end
    St.Save(SPG.Using())
    V.Draw()
    W.FollowArrow(arrow)
    Render()
    return first ~= nil
end

V.Attach(legs, St.Start)
W.Attach(legs, function() return Refresh() end, St.Waypoints, function() if window then Render() end end)
Pause.Attach({
    legs = legs, refresh = function() Refresh() end, usingShortestPath = SPG.Using,
    cancelUpdate = SPG.CancelUpdate, updateShortestPath = SPG.Update,
})
SPG.Attach({
    legs = legs, refresh = function() return Refresh() end,
    start = function(plan, opts) return RP.Start(plan, opts) end, routeStart = St.Start,
})

local function DropLeg(leg)
    leg.done = true
    W.RemoveLeg(leg)
    if not Refresh() and #legs > 0 then
        wipe(legs)
        if SPG.Using() then SPG.Update() end
        finished = true
        Render()
        ns.Print("Route complete.")
    elseif SPG.Using() then
        SPG.Update()
    end
end

local function ClearRoute()
    finished = false
    window:Hide()
    W.RemoveRoute()
    for _, leg in ipairs(legs) do leg.done = true end
    wipe(legs)
    Refresh()
end

local function RemoveQuest(questId)
    for _, leg in ipairs(legs) do
        local stop = leg.stop
        if not leg.done then
            for k, id in ipairs(stop.questIds) do
                if id == questId then
                    table.remove(stop.questIds, k)
                    table.remove(stop.quests, k)
                    if stop.levels then table.remove(stop.levels, k) end
                    if #stop.questIds == 0 then
                        DropLeg(leg)
                    else
                        Refresh()
                        if SPG.Using() then SPG.Update() end
                    end
                    return
                end
            end
        end
    end
end

RP.StopDone = RemoveQuest

local function ChangedText(keys)
    local source = keys and #keys == 1 and Src.Get(keys[1])
    local noun = source and source.noun and source.noun[2] or "quests"
    return ("Your %s changed while routing. Route again."):format(noun)
end

local function OnQuestGone(questId)
    local cancelled, keys = Src.CancelPlanning(true)
    if cancelled then ns.Print(ChangedText(keys)) end
    RemoveQuest(questId)
end

function RP.RestorePosition()
    if window then window.frame:RestorePosition() end
end

function RP.Start(plan, opts)
    finished, emptyMessage = false, nil
    if SPG.Using() and not (opts and opts.shortestPath) then SPG.Leave(true) end
    local mode = opts and opts.waypoints or false
    if not W.Has() then mode = false end
    local add = false
    for _, action in ipairs(Src.WaypointSteps(mode, #legs > 0)) do
        if action == "remove-route" then
            W.RemoveRoute()
        elseif action == "clear-all" then
            W.ClearAll()
        else
            add = true
        end
    end
    for _, leg in ipairs(legs) do leg.done = true end
    wipe(legs)
    Refresh()
    St.SetStart(plan.start)
    St.SetWaypoints(add)
    local waypoints = 0
    for _, planned in ipairs(plan.route) do
        local stop = planned.stop
        local leg = { number = #legs + 1, stop = stop, steps = planned.steps, transit = {} }
        local entrance = stop.entrance
        if entrance and entrance.mapID and entrance.name then
            local entered = false
            for _, step in ipairs(leg.steps) do
                if step.kind == "entrance" then entered = true end
            end
            if not entered then
                leg.steps[#leg.steps + 1] = {
                    kind = "entrance", to = stop,
                    from = { kind = "entrance", name = entrance.name, mapID = entrance.mapID, x = entrance.x, y = entrance.y,
                        instanceID = entrance.instanceID, raid = entrance.raid },
                }
            end
        end
        if add then waypoints = waypoints + W.AddLeg(leg) end
        legs[#legs + 1] = leg
    end
    Refresh()
    Pause.Update()
    Pause.PassEntrances()
    if not (opts and opts.keepWindow) then window:Show() end
    return waypoints
end

function RP.RestoreKeep(questIds, isCompleted)
    local keep = {}
    for i, id in ipairs(questIds) do
        if not isCompleted(id) then keep[#keep + 1] = i end
    end
    return keep
end

local function RestoreDone(keys)
    local done
    for _, key in ipairs(type(keys) == "table" and keys or {}) do
        local source = Src.Get(key)
        if not (source and source.done) or (done and source.done ~= done) then return C_QuestLog.IsQuestFlaggedCompleted end
        done = source.done
    end
    return done or C_QuestLog.IsQuestFlaggedCompleted
end

function RP.Restore()
    local saved = St.Saved()
    if type(saved) ~= "table" or type(saved.legs) ~= "table" or #legs > 0 then return end
    local pickup = saved.kind == "pickup"
    if saved.kind == nil then
        for _, entry in ipairs(saved.legs) do
            if entry.stop and entry.stop.pickup then pickup = true; break end
        end
    end
    if pickup then
        St.SetStart(nil)
        St.Save()
        return
    end
    St.SetMeta(saved.keys)
    local isDone = RestoreDone(saved.keys)
    local sp = ns.ShortestPath
    local status = sp and sp.Status()
    local isSP = saved.shortestPath or (saved.shortestPath == nil and (status == "owned" or status == "pending"))
    local add = not isSP and saved.waypoints ~= false and W.Has()
    local changed = false
    for _, entry in ipairs(saved.legs) do
        local stop = entry.stop
        local keep = RP.RestoreKeep(stop.questIds, isDone)
        local oldLevels = stop.levels
        stop.levels = {}
        for _, i in ipairs(keep) do stop.levels[#stop.levels + 1] = (oldLevels and oldLevels[i]) or false end
        if #keep < #stop.questIds then
            changed = true
            local ids, names = {}, {}
            for _, i in ipairs(keep) do ids[#ids + 1] = stop.questIds[i]; names[#names + 1] = stop.quests[i] end
            stop.questIds, stop.quests = ids, names
        end
        if #stop.questIds > 0 then
            local leg = { number = entry.number, stop = stop, steps = entry.steps, transit = {} }
            if add then W.AddLeg(leg) end
            legs[#legs + 1] = leg
        end
    end
    if #legs > 0 then St.SetStart(saved.start) end
    St.SetWaypoints(add)
    if not Pause.InInstance() then Pause.RearmEntrances() end
    if isSP then
        local settings = ns.GetSettings(KEY)
        SPG.SetFallback(settings)
        local reloadedInside = status == "empty" and saved.shortestPath and Pause.InInstance()
        if settings.useShortestPath ~= false and (status == "owned" or status == "pending" or reloadedInside) and #legs > 0 then
            SPG.Adopt(settings)
            Refresh()
            SPG.Watch(sp)
            if changed and not Pause.InInstance() then SPG.Update() end
        else
            SPG.Fallback(true)
        end
    else
        Refresh()
    end
    Pause.Update()
    Pause.PassEntrances()
    if #legs > 0 then window:Show() end
end

function RP.PlanningSettled(replaced)
    if replaced then
        restoreDue = false
        if #legs == 0 then ns.CharData("turnInRoute").route = nil end
    elseif restoreDue then
        restoreDue = false
        RP.Restore()
    end
end
function RP.Abort()
    Src.CancelPlanning()
    if SPG.Using() then SPG.Leave(true) end
    if #legs == 0 then finished = false; window:Hide(); return end
    ClearRoute()
    ns.Print("Route stopped.")
end

local EVENTS = {
    PLAYER_ENTERING_WORLD = Pause.OnWorldChanged,
    ZONE_CHANGED_NEW_AREA = Pause.OnWorldChanged,
    QUEST_TURNED_IN = function(questId) OnQuestGone(questId) end,
    QUEST_REMOVED = function(questId) OnQuestGone(questId) end,
    PLAYER_MOUNT_DISPLAY_CHANGED = function() C_Timer.After(1, TV.RecordMountSpeed) end,
    PLAYER_CONTROL_LOST = function() if #legs > 0 then C_Timer.After(1, W.OnTaxiTaken) end end,
    PLAYER_CONTROL_GAINED = TV.OnControlGained,
    HEARTHSTONE_BOUND = function() C_Timer.After(1, TV.OnHearthBound) end,
}

function RP.Init(opts)
    if window then return end
    TV.Init(opts.hbd)
    turnInRefresh = opts.onRefresh
    window = ns.RouteWindow.Create({
        onArrow = function(leg) W.PointAt(leg); Render() end,
        onSkip = DropLeg, onRefresh = RP.RefreshRoute, onStop = RP.Abort,
        onSettings = function() ns.OpenFeatureOptions("TurnInRoute") end,
    })
    V.Init(ns.UI, opts.hbd)
    local events = CreateFrame("Frame")
    for event in pairs(EVENTS) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(_, event, ...) EVENTS[event](...) end)
    hooksecurefunc("TakeTaxiNode", TV.OnTakeTaxiNode)
    W.Init(RP)
    C_Timer.After(RESTORE_DELAY, function()
        if Src.Pending() then restoreDue = true else RP.Restore() end
    end)
end
