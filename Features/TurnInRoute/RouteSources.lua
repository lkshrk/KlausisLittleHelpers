local _, ns = ...

local Src = {}
ns.RouteSources = Src

local W, Pause, TV = ns.RouteWaypoints, ns.RoutePause, ns.RouteTravel
local POPUP = "KLH_ROUTE_REPLACE_SHORTEST_PATH"
local DEFAULT_WORDS = {
    noun = { "turn-in", "turn-ins" }, verb = "Turn in", windowTitle = "Quest Route", empty = "Nothing to turn in.",
    refreshTip = "Route your turn-ins again.", finishedText = "Refresh routes your next turn-ins.",
    stopIcon = "questActive",
}
local SPEC_FIELDS = { "title", "order", "collect", "hidden", "done", "noun", "empty", "verb", "windowTitle", "refreshTip", "finishedText", "stopIcon" }

local sources = {}
local planGeneration, cancelPlan, pending, planKeys = 0, nil, false, nil
local function Settled(replaced)
    pending = false
    if ns.RoutePlanner.PlanningSettled then ns.RoutePlanner.PlanningSettled(replaced) end
end
function Src.Pending()
    return pending
end
local confirmPopup

local function CloseConfirmation()
    if not confirmPopup then return end
    confirmPopup = nil
    if _G.StaticPopup_Hide then _G.StaticPopup_Hide(POPUP) end
end

local function ConfirmReplacement(_, answer)
    CloseConfirmation()
    if not (_G.StaticPopupDialogs and _G.StaticPopup_Show) then answer(false); return end
    _G.StaticPopupDialogs[POPUP] = _G.StaticPopupDialogs[POPUP] or {
        text = "Shortest Path already has a route. Replace it with this one?",
        button1 = _G.YES or "Yes", button2 = _G.NO or "No",
        OnAccept = function(_, data) if data then data.reply(true) end end,
        OnCancel = function(_, data) if data then data.reply(false) end end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    local data = {}
    data.reply = function(accepted)
        if confirmPopup ~= data then return end
        confirmPopup = nil
        answer(accepted)
    end
    confirmPopup = data
    if not _G.StaticPopup_Show(POPUP, nil, nil, data) then
        confirmPopup = nil
        answer(false)
    end
end

local function LocationKey(stop)
    return tostring(stop.mapID) .. ":" .. math.floor((stop.x or 0) * 1000 + 0.5) .. ":" .. math.floor((stop.y or 0) * 1000 + 0.5)
end

function Src.Merge(lists)
    local merged, byLocation = {}, {}
    for _, list in ipairs(lists) do
        for _, stop in ipairs(list) do
            local key = LocationKey(stop)
            local into = byLocation[key]
            if not into then
                into = {}
                for field, value in pairs(stop) do into[field] = value end
                into.quests, into.questIds, into.levels = {}, {}, {}
                byLocation[key] = into
                merged[#merged + 1] = into
            end
            for k, id in ipairs(stop.questIds or {}) do
                into.questIds[#into.questIds + 1] = id
                into.levels[#into.questIds] = (stop.levels and stop.levels[k]) or false
                into.quests[#into.quests + 1] = stop.quests and stop.quests[k] or ("Quest " .. id)
            end
        end
    end
    return merged
end

function Src.Register(key, spec)
    local source = { key = key, refresh = spec.refresh == true or nil, questLog = spec.questLog ~= false }
    for _, field in ipairs(SPEC_FIELDS) do source[field] = spec[field] end
    source.title, source.order = spec.title or key, spec.order or 0
    sources[key] = source
end

function Src.Words(keys)
    local source = keys and #keys == 1 and sources[keys[1]] or nil
    local words = {}
    for field, default in pairs(DEFAULT_WORDS) do words[field] = source and source[field] or default end
    return words, source
end
function Src.Get(key)
    return sources[key]
end

function Src.List()
    local list = {}
    for _, source in pairs(sources) do
        if not source.hidden then list[#list + 1] = { key = source.key, title = source.title, order = source.order } end
    end
    table.sort(list, function(x, y)
        if x.order ~= y.order then return x.order < y.order end
        return x.key < y.key
    end)
    return list
end

function Src.Collect(keys)
    local lists, unknown, failed = {}, 0, {}
    for _, key in ipairs(keys) do
        local source = sources[key]
        if source then
            local good, stops, missing = pcall(source.collect)
            if good and type(stops) == "table" then
                lists[#lists + 1] = stops
                unknown = unknown + (tonumber(missing) or 0)
            else
                failed[#failed + 1] = source.title
                local handler = _G.geterrorhandler
                if handler then handler()(stops) end
            end
        end
    end
    local merged, count = Src.Merge(lists), 0
    for _, stop in ipairs(merged) do count = count + #stop.questIds end
    return merged, unknown, count, failed
end

function Src.WaypointSteps(mode, hasOldRoute)
    local steps = {}
    if hasOldRoute then steps[#steps + 1] = "remove-route" end
    if mode ~= "add" and mode ~= "replace" then return steps end
    if mode == "replace" then steps[#steps + 1] = "clear-all" end
    steps[#steps + 1] = "add"
    return steps
end

function Src.Intent()
    return planGeneration
end
function Src.PlanReadsQuestLog()
    for _, key in ipairs(planKeys or {}) do
        local source = sources[key]
        if not source or source.questLog then return true end
    end
    return false
end
local function CancelPending(settle)
    planGeneration = planGeneration + 1
    if cancelPlan then cancelPlan(); cancelPlan = nil end
    CloseConfirmation()
    if settle then Settled(false) end
end

function Src.CancelPlanning(pendingOnly)
    local wasPending = cancelPlan ~= nil
    if pendingOnly and not wasPending then return false end
    CancelPending(true)
    return wasPending, planKeys
end

function Src.PlanSources(keys, settings, done, getSettings)
    CancelPending(false)
    local generation = planGeneration
    pending, planKeys = true, { unpack(keys) }
    settings = settings or {}
    local words = Src.Words(keys)
    local noun = words.noun
    local stops, unknown, _, failed = Src.Collect(keys)
    local function Noun(n) return n == 1 and noun[1] or noun[2] end
    local function Count(n) return n .. " " .. Noun(n) end
    local function Summary(routed, total, guided)
        local time = total < 60 and "under a minute" or ("about %d min"):format(math.ceil(total / 60))
        return ("Route to %s, %s%s."):format(Count(routed), time, guided and ", guided by Shortest Path" or "")
    end
    local function Missing(unreachable, unknownCount)
        local out = ""
        if unreachable > 0 then out = out .. (" %d %s can't be reached."):format(unreachable, Noun(unreachable)) end
        if unknownCount > 0 then
            out = out .. (" %d %s %s no known location."):format(unknownCount, Noun(unknownCount), unknownCount == 1 and "has" or "have")
        end
        return out
    end
    local function Failed(message)
        if #failed > 0 then return message .. (" Couldn't read quests from %s."):format(table.concat(failed, ", ")) end
        return message
    end
    local finished = false
    local function cancel()
        if finished then return end
        finished = true
        if generation == planGeneration then CancelPending(true) end
    end
    local function fallback()
        if finished or generation ~= planGeneration then return end
        finished = true
        cancelPlan = nil
        local plan = TV.Plan(stops, { hearth = settings.useHearth, teleports = settings.useTeleports })
        plan.count, plan.unknown = plan.count + unknown, plan.unknown + unknown
        local message, started
        local collectionFailed = #failed > 0
        if plan.count == 0 then
            message = #failed > 0 and ("Couldn't read quests from %s."):format(table.concat(failed, ", ")) or words.empty
            if not ns.RoutePlanner.Active() then ns.RoutePlanner.ShowEmpty(keys, #failed > 0 and message or nil) end
            if #failed > 0 then failed = {} end
        elseif #plan.route == 0 then
            local n = plan.count
            if plan.unknown == n then
                message = n == 1 and ("No known location for the 1 %s."):format(noun[1]) or ("No known location for any of the %d %s."):format(n, noun[2])
            else
                message = n == 1 and ("Can't reach the 1 %s from here."):format(noun[1]) or ("Can't reach any of the %d %s from here."):format(n, noun[2])
            end
        else
            local mode = W.Has() and (settings.waypoints or "add") or false
            ns.RouteState.SetMeta(keys)
            ns.RoutePlanner.Start(plan, { waypoints = mode })
            message = Summary(plan.routed, plan.total) .. Missing(plan.unreachable, plan.unknown)
            started = true
        end
        Settled(started or (plan.count == 0 and not collectionFailed))
        message = Failed(message)
        if done then done(message, started) end
        return message, started
    end
    local sp = ns.ShortestPath
    local mapID = settings.useShortestPath ~= false and sp and sp.Available() and C_Map.GetBestMapForUnit("player")
    local position = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    if position and #stops > 0 and done then
        local x, y = position:GetXY()
        local ordering = true
        local cancelOrder = sp.Order({ mapID = mapID, x = x, y = y }, stops, function(plan)
            ordering = false
            if finished or generation ~= planGeneration then return end
            cancelPlan = nil
            local currentSettings = getSettings and getSettings()
            if currentSettings and (currentSettings ~= settings or currentSettings.useShortestPath == false) then
                settings = currentSettings
                fallback()
                return
            end
            if not plan or #plan.route == 0 or not sp.Start then fallback(); return end
            local wx, wy, instance = TV.PlayerPosition()
            plan.start.kind, plan.start.name = "start", "Start"
            plan.start.wx, plan.start.wy, plan.start.instance = wx, wy, instance
            for _, leg in ipairs(plan.route) do
                local stop = leg.stop
                stop.kind, stop.zone = "stop", TV.MapName(stop.mapID, stop.zone)
                stop.wx, stop.wy, stop.instance = TV.Locate(stop)
            end
            local waiting = true
            local function confirmReplacement(journey, answer)
                ConfirmReplacement(journey, function(accepted)
                    local live = getSettings and getSettings()
                    if generation ~= planGeneration or (live and (live ~= settings or live.useShortestPath == false)) then
                        answer(false)
                        return
                    end
                    answer(accepted)
                end)
            end
            local cancelStart = sp.Start(plan, confirmReplacement, function(accepted, reason)
                waiting = false
                if finished or generation ~= planGeneration then return end
                cancelPlan = nil
                local liveSettings = getSettings and getSettings()
                if liveSettings and (liveSettings ~= settings or liveSettings.useShortestPath == false) then
                    if accepted then sp.CancelOwned() end
                    settings = liveSettings
                    fallback()
                    return
                end
                if not accepted then
                    if reason == "busy" or reason == "unknown" then
                        ns.Print("Shortest Path is busy, so KLH guides this route.")
                    end
                    fallback()
                    return
                end
                finished = true
                local SPG = ns.RouteShortestPath
                Pause.CancelDeferred()
                if SPG.Using() then SPG.Leave(false) end
                W.RemoveRoute()
                SPG.Adopt(settings)
                ns.RouteState.SetMeta(keys)
                ns.RoutePlanner.Start(plan, { waypoints = false, shortestPath = true })
                SPG.Watch(sp)
                Settled(true)
                local message = Summary(plan.routed, plan.total, true) .. Missing(plan.unreachable or 0, (plan.unknown or 0) + unknown)
                done(Failed(message), true)
            end)
            if waiting and not finished then cancelPlan = cancelStart end
        end)
        if ordering and not finished then cancelPlan = cancelOrder end
    else
        local message, started = fallback()
        if not done then return message, started end
    end
    return cancel
end
