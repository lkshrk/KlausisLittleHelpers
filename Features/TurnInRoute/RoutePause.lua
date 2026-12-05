local _, ns = ...

local P = {}
ns.RoutePause = P

local W = ns.RouteWaypoints
local route
local paused = false
local deferredUnwatch

function P.Attach(spec)
    route = spec
end

function P.IsPaused()
    return paused
end

function P.InInstance()
    return IsInInstance()
end

function P.Clear()
    if paused then paused = false; W.SetPaused(false) end
end

function P.CancelDeferred()
    if deferredUnwatch then deferredUnwatch(); deferredUnwatch = nil end
end

function P.CancelOwnedWhenLoaded(sp)
    if sp.CancelOwned() or sp.Status() ~= "pending" then return end
    P.CancelDeferred()
    deferredUnwatch = sp.Watch(function(status)
        if status == "owned" then
            sp.CancelOwned()
            P.CancelDeferred()
        elseif status == "empty" or status == "foreign" then
            P.CancelDeferred()
        end
    end)
end

local function RearmSteps(steps)
    local rearmed = false
    for _, step in ipairs(steps) do
        if step.kind == "entrance" and step.passed and step.passedBy == "instance" then
            step.passed, step.passedBy = false, nil
            rearmed = true
        end
    end
    return rearmed
end

function P.RearmEntrances()
    for _, leg in ipairs(route.legs) do
        if not leg.done and RearmSteps(leg.steps) then W.RebuildLeg(leg) end
    end
end

function P.Update()
    local inside = #route.legs > 0 and P.InInstance() or false
    if inside == paused then return end
    paused = inside
    local shortestPath = route.usingShortestPath()
    if inside then
        ns.Print("Route paused until you leave the instance.")
        if shortestPath then
            route.cancelUpdate()
            local sp = ns.ShortestPath
            if sp then P.CancelOwnedWhenLoaded(sp) end
        end
        route.refresh()
        W.SetPaused(true)
    else
        W.SetPaused(false)
        P.RearmEntrances()
        ns.Print("Route resumed.")
        if shortestPath then P.CancelDeferred() end
        route.refresh()
        if shortestPath then route.updateShortestPath() end
    end
end

local function SameInstance(a, b)
    if not b or not C_Map.GetMapInfo(a) or not C_Map.GetMapInfo(b) then return false end
    if a == b then return true end
    local group = C_Map.GetMapGroupID and C_Map.GetMapGroupID(a)
    return group ~= nil and group == C_Map.GetMapGroupID(b)
end

function P.PassEntrances()
    local pending = {}
    for _, leg in ipairs(route.legs) do
        if not leg.done then
            for _, step in ipairs(leg.steps) do
                if step.kind == "entrance" and not step.passed then pending[#pending + 1] = { leg, step } end
            end
        end
    end
    if #pending == 0 or not P.InInstance() then return end
    local here, instanceID = C_Map.GetBestMapForUnit("player"), select(8, GetInstanceInfo())
    local passed = false
    for _, entry in ipairs(pending) do
        local leg, step = entry[1], entry[2]
        local wanted = step.from.instanceID
        local match
        if wanted then match = wanted == instanceID else match = leg.stop.mapID ~= nil and SameInstance(leg.stop.mapID, here) end
        if match then
            step.passed, step.passedBy = true, "instance"
            W.DropTransit(leg, step)
            passed = true
        end
    end
    if not passed then return end
    route.refresh()
    if route.usingShortestPath() then route.updateShortestPath() end
end

function P.OnWorldChanged()
    ns.UI.Defer("KLH_RoutePause", function()
        P.Update()
        P.PassEntrances()
    end)
end
