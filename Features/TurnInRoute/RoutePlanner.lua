local _, ns = ...

local RP = {}
ns.RoutePlanner = RP

local KEY = "TurnInRoute"
local RESTORE_DELAY = 3

local V, W, Pause, TV = ns.RouteView, ns.RouteWaypoints, ns.RoutePause, ns.RouteTravel
local Wp = ns.Waypoints
local St, Src, Mix = ns.RouteState, ns.RouteSources, ns.RouteMix
local window, finished, turnInRefresh, sweepQueued
local serial, seen = 0, 0
local legs = St.legs

function RP.RouteSerial() return serial end
function RP.Seen() return seen end

local function LegTime(value)
    local n = ns.Plain.Number(value)
    if n and n >= 0 and n <= 1e7 then return n end
end

RP.RegisterSource = Src.Register
RP.Sources = Src.List
RP.Collect = Src.Collect
RP.MergeStops = Src.Merge
RP.WaypointSteps = Src.WaypointSteps
RP.PlanSources = Src.PlanSources
RP.AddSources = Mix.Add
RP.Plan = TV.Plan
RP.TravelTimes = TV.TravelTimes

function RP.Ready()
    return window ~= nil
end

function RP.Active()
    return #legs > 0
end

function RP.LegCount()
    local count = 0
    for _, leg in ipairs(legs) do
        if not leg.done then count = count + 1 end
    end
    return count
end

function RP.ShowWindow()
    if window and #legs > 0 then window:Show() end
end

local stripStops
local function View(strip)
    local words = Src.Words(St.Meta().keys)
    return ns.RouteRows.View(legs, { strip = strip, stripStops = strip and stripStops and stripStops() or nil, leftOut = strip and Mix.LeftOut() or nil, arrowLeg = W.ArrowLeg(), paused = Pause.IsPaused(), words = words,
        finished = finished, empty = not finished, guidance = W.Guidance(), sourceOf = Src.Get, planning = Src.Planning() }), words
end
RP.View = View

local function Render()
    local view, words = View(true)
    window:SetTitle(words.windowTitle)
    window:Render(view)
    if ns.Hub then ns.Hub.Refresh() end
end

function RP.PointAt(leg)
    W.PointAt(leg)
    Render()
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
        keys = CopyTable(keys)
        Src.Queue(function() RP.PlanSources(keys, ns.GetSettings(KEY), ns.Print, function() return ns.GetSettings(KEY) end, { carry = true }) end)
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
        Mix.SetLeftOut(0)
        Mix.SetMessage(nil)
        Pause.Clear()
    end
    St.Save()
    V.QueueDraw()
    W.FollowArrow(arrow)
    Render()
    return first ~= nil
end

V.Attach(legs, St.Start)
W.Attach(legs, function() return Refresh() end, St.Waypoints, function() if window then Render() end end)
Pause.Attach({ legs = legs, refresh = function() Refresh() end })

local function DropLegs(list)
    for _, leg in ipairs(list) do
        leg.done = true
        W.RemoveLeg(leg)
    end
    if not Refresh() and #legs > 0 then
        W.RemoveRoute()
        wipe(legs)
        finished = true
        serial = serial + 1
        Mix.Ended()
        Render()
        ns.Print("Route complete.")
    end
end

local function DropLeg(leg)
    DropLegs({ leg })
end
RP.SkipLeg = DropLeg

local function ClearRoute()
    Mix.CancelAdd()
    finished = false
    serial = serial + 1
    window:Hide()
    W.RemoveRoute()
    for _, leg in ipairs(legs) do leg.done = true end
    wipe(legs)
    Mix.Ended()
    Refresh()
end

local function RemoveAt(leg, k)
    local stop = leg.stop
    table.remove(stop.questIds, k)
    table.remove(stop.quests, k)
    if stop.levels then table.remove(stop.levels, k) end
    if stop.sourceKeys then table.remove(stop.sourceKeys, k) end
    return #stop.questIds == 0
end

local function RemoveQuest(questId, fromEvent, key)
    for _, leg in ipairs(legs) do
        local stop = leg.stop
        if not leg.done then
            for k, id in ipairs(stop.questIds) do
                local own = stop.sourceKeys and stop.sourceKeys[k]
                if id == questId and (key == nil or own == key) and not (fromEvent and not Mix.QuestLogDriven(stop, k, St.Meta().keys)) then
                    if RemoveAt(leg, k) then DropLeg(leg) else Refresh() end
                    return
                end
            end
        end
    end
end

function RP.StopDone(questId, key)
    RemoveQuest(questId, false, key)
end

function RP.StopDoneMany(ids, key)
    local wanted, emptied, changed = {}, {}, false
    for _, id in ipairs(ids) do wanted[id] = true end
    for _, leg in ipairs(legs) do
        if not leg.done then
            local stop = leg.stop
            for k = #stop.questIds, 1, -1 do
                if wanted[stop.questIds[k]] and (stop.sourceKeys and stop.sourceKeys[k]) == key then
                    if RemoveAt(leg, k) then emptied[#emptied + 1] = leg else changed = true end
                end
            end
        end
    end
    if #emptied > 0 then DropLegs(emptied) elseif changed then Refresh() end
end

function RP.SweepDone()
    sweepQueued = false
    if #legs == 0 then return end
    local emptied, changed = {}, false
    for _, hit in ipairs(Mix.Sweep(legs, St.Meta().keys)) do
        local leg, stop = hit[3], hit[3].stop
        for k, id in ipairs(stop.questIds) do
            if id == hit[1] and (stop.sourceKeys and stop.sourceKeys[k]) == hit[2] then
                if RemoveAt(leg, k) then emptied[#emptied + 1] = leg else changed = true end
                break
            end
        end
    end
    if #emptied > 0 then DropLegs(emptied) elseif changed then Refresh() end
end

local function QueueSweep()
    seen = seen + 1
    if sweepQueued or #legs == 0 then return end
    sweepQueued = true
    C_Timer.After(0, RP.SweepDone)
end

local function QuestGone(questId)
    seen = seen + 1
    RemoveQuest(questId, true)
    QueueSweep()
end

function RP.RestorePosition()
    if window then window.frame:RestorePosition() end
end

function RP.Redraw()
    if window and #legs > 0 then Render() end
end

function RP.Start(plan, opts)
    finished = false
    serial = serial + 1
    W.NewRoute()
    local mode = opts and opts.waypoints or false
    local wanted = mode == "add" or mode == "replace"
    if not W.Marks() then mode = false end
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
    St.SetWaypoints(wanted)
    local marked = {}
    for _, planned in ipairs(plan.route) do
        local stop = planned.stop
        local leg = { number = #legs + 1, stop = stop, steps = planned.steps, transit = {}, time = LegTime(planned.time) }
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
        if add then marked[#marked + 1] = leg end
        legs[#legs + 1] = leg
    end
    local waypoints = W.MarkLegs(marked)
    Refresh()
    V.PreparePaths()
    Pause.Update()
    Pause.PassEntrances()
    if not (opts and opts.keepWindow) then window:Show() end
    return waypoints
end

function RP.RestoreKeep(questIds, isDone)
    local keep = {}
    for i, id in ipairs(questIds) do
        if not isDone(id, i) then keep[#keep + 1] = i end
    end
    return keep
end

function RP.Restore()
    local sp = ns.ShortestPathProvider
    if sp and sp.available() then sp.CancelStale() end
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
    W.NewRoute()
    local wanted = saved.waypoints ~= false
    local add = wanted and W.Marks()
    local keeps, marked = {}, {}
    Mix.SetRestoring(true)
    Mix.Batch(function()
        for i, entry in ipairs(saved.legs) do
            local stop = entry.stop
            Mix.CleanSaved(stop, saved.keys)
            keeps[i] = RP.RestoreKeep(stop.questIds, function(_, k) return Mix.IsDone(stop, k, saved.keys) end)
        end
    end)
    Mix.SetRestoring(false)
    for n, entry in ipairs(saved.legs) do
        local stop = entry.stop
        local keep = keeps[n] or RP.RestoreKeep(stop.questIds, function() return false end)
        local oldLevels = stop.levels
        stop.levels = {}
        for _, i in ipairs(keep) do stop.levels[#stop.levels + 1] = (oldLevels and oldLevels[i]) or false end
        if #keep < #stop.questIds then
            local ids, names, keys = {}, {}, stop.sourceKeys and {}
            for _, i in ipairs(keep) do
                ids[#ids + 1] = stop.questIds[i]; names[#names + 1] = stop.quests[i]
                if keys then keys[#keys + 1] = stop.sourceKeys[i] end
            end
            stop.questIds, stop.quests, stop.sourceKeys = ids, names, keys
        end
        if #stop.questIds > 0 then
            local leg = { number = entry.number, stop = stop, steps = entry.steps, transit = {}, time = LegTime(entry.time) }
            if add then marked[#marked + 1] = leg end
            legs[#legs + 1] = leg
        end
    end
    W.MarkLegs(marked)
    if #legs > 0 then St.SetStart(saved.start) elseif #saved.legs > 0 then Mix.Ended() end
    St.SetWaypoints(wanted)
    if not Pause.InInstance() then Pause.RearmEntrances() end
    Refresh()
    Pause.Update()
    Pause.PassEntrances()
    if #legs > 0 then window:Show() end
end

function RP.Abort()
    if #legs == 0 then Mix.CancelAdd(); finished = false; window:Hide(); return end
    ClearRoute()
    ns.Print("Route stopped.")
end

local EVENTS = {
    PLAYER_ENTERING_WORLD = Pause.OnWorldChanged,
    ZONE_CHANGED_NEW_AREA = Pause.OnWorldChanged,
    QUEST_TURNED_IN = QuestGone,
    QUEST_REMOVED = QuestGone,
    QUEST_ACCEPTED = QueueSweep,
    BAG_UPDATE_DELAYED = QueueSweep,
    PLAYER_MOUNT_DISPLAY_CHANGED = function() C_Timer.After(1, TV.RecordMountSpeed) end,
    PLAYER_CONTROL_LOST = function() C_Timer.After(1, W.OnTaxiTaken) end,
    PLAYER_CONTROL_GAINED = TV.OnControlGained,
    HEARTHSTONE_BOUND = function() C_Timer.After(1, TV.OnHearthBound) end,
    TAXIMAP_OPENED = function() if #legs > 0 then ns.RouteAutoFly.OnOpened(legs, St.Meta().keys, W.ArrowLeg()) end end,
}

function RP.Init(opts)
    if window then return end
    TV.Init(opts.hbd)
    turnInRefresh, stripStops = opts.onRefresh, opts.stripStops
    window = ns.RouteWindow.Create({
        onArrow = RP.PointAt,
        onSkip = DropLeg, onRefresh = RP.RefreshRoute, onStop = RP.ConfirmStop,
        onSettings = function() ns.OpenFeatureOptions("TurnInRoute") end,
    })
    V.Init(ns.UI, opts.hbd)
    local events = CreateFrame("Frame")
    for event in pairs(EVENTS) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(_, event, ...) EVENTS[event](...) end)
    hooksecurefunc("TakeTaxiNode", TV.OnTakeTaxiNode)
    W.Init(RP)
    Wp.OnProviderChanged(RP, function(old, new)
        if #legs == 0 then return end
        W.Reguide(old, new)
        Refresh()
    end)
    C_Timer.After(RESTORE_DELAY, function() RP.Restore() end)
end
