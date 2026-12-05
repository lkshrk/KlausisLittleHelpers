local _, ns = ...

local SPG = {}
ns.RouteShortestPath = SPG

local KEY = "TurnInRoute"
local W, Pause, TV = ns.RouteWaypoints, ns.RoutePause, ns.RouteTravel

local legs = {}
local Refresh, StartRoute, RouteStart
local shortestPath = false
local pendingUpdate = false
local unwatch, cancelUpdate
local routeGeneration, updateGeneration = 0, 0
local fallbackSettings = {}

function SPG.Attach(spec)
    legs, Refresh, StartRoute, RouteStart = spec.legs, spec.refresh, spec.start, spec.routeStart
end

function SPG.Using()
    return shortestPath
end

function SPG.SetFallback(settings)
    fallbackSettings = { hearth = settings.useHearth, teleports = settings.useTeleports, waypoints = settings.waypoints }
end

function SPG.Adopt(settings)
    shortestPath = true
    routeGeneration = routeGeneration + 1
    SPG.SetFallback(settings)
end

local function StopWatching()
    if unwatch then unwatch(); unwatch = nil end
end

function SPG.CancelUpdate()
    updateGeneration = updateGeneration + 1
    if cancelUpdate then cancelUpdate(); cancelUpdate = nil end
end

function SPG.Leave(cancelOwned)
    local sp = ns.ShortestPath
    shortestPath = false
    pendingUpdate = false
    routeGeneration = routeGeneration + 1
    SPG.CancelUpdate()
    StopWatching()
    if cancelOwned and sp then Pause.CancelOwnedWhenLoaded(sp) end
end

function SPG.Fallback(cancelOwned)
    SPG.Leave(cancelOwned)
    local stops, previous = {}, {}
    for _, leg in ipairs(legs) do
        if not leg.done then stops[#stops + 1] = leg.stop; previous[leg.stop] = leg end
    end
    if #stops == 0 then Refresh(); return end
    local plan = TV.Plan(stops, fallbackSettings)
    local included = {}
    for _, entry in ipairs(plan.route) do included[entry.stop] = true end
    for _, entry in ipairs(plan.route) do
        for _, step in ipairs(previous[entry.stop].steps) do
            if step.kind == "entrance" then entry.steps[#entry.steps + 1] = step end
        end
    end
    for _, stop in ipairs(stops) do
        if not included[stop] then plan.route[#plan.route + 1] = { stop = stop, steps = previous[stop].steps } end
    end
    plan.start = plan.start or RouteStart()
    StartRoute(plan, { waypoints = W.Has() and (fallbackSettings.waypoints or "add") or false, keepWindow = true })
end

function SPG.Watch(sp)
    local routeToken = routeGeneration
    unwatch = sp.Watch(function(status)
        if not shortestPath or routeToken ~= routeGeneration or Pause.IsPaused() then return end
        if status == "owned" then
            if pendingUpdate then SPG.Update() end
        elseif status ~= "pending" then
            SPG.Fallback(true)
        end
    end)
end

function SPG.SettingsChanged()
    local settings = ns.GetSettings(KEY)
    if settings.useShortestPath ~= false then return end
    if shortestPath then
        SPG.SetFallback(settings)
        SPG.Fallback(true)
    end
end

function SPG.Update()
    local sp = ns.ShortestPath
    if not shortestPath or not sp or Pause.IsPaused() then return end
    SPG.CancelUpdate()
    local generation = updateGeneration
    if #legs == 0 then SPG.Leave(true); return end
    if sp.Status and sp.Status() == "pending" then pendingUpdate = true; return end
    pendingUpdate = false
    local route = {}
    for _, leg in ipairs(legs) do
        if not leg.done then
            local at
            for _, step in ipairs(leg.steps) do
                if step.kind == "entrance" and not step.passed then at = step.from end
            end
            if at or W.Navigable(leg.stop) then route[#route + 1] = { stop = leg.stop, at = at or leg.stop } end
        end
    end
    if #route == 0 then SPG.Leave(true); return end
    local waiting = true
    local cancel = sp.Start({ route = route }, function(_, answer) answer(false) end, function(accepted)
        waiting = false
        if not shortestPath or generation ~= updateGeneration then return end
        cancelUpdate = nil
        if not accepted then SPG.Fallback(true) end
    end)
    if waiting and generation == updateGeneration then cancelUpdate = cancel end
end
