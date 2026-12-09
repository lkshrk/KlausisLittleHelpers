local _, ns = ...

local G = {}
ns.RouteGuide = G

local DEFER_KEY = "KLH_RouteGuide"
local Refresh, Render = function() end, function() end
local target, followedLeg
local externalTarget = false
local refusedAt

G.TRANSIT_TITLE = {
    flight = function(step, number) return number .. ". Fly to " .. step.to.name end,
    boat = function(step, number) return number .. ". Sail to " .. step.to.name end,
    entrance = function(step, number) return number .. ". Enter via " .. step.from.name end,
}

function G.Navigable(stop)
    return not (stop.entrance and stop.mapID and not C_Map.GetMapInfo(stop.mapID))
end

function G.StopTitle(leg)
    local stop = leg.stop
    return leg.number .. ". " .. stop.name .. ": " .. table.concat(stop.quests, ", ")
end

function G.Attach(refresh, render)
    Refresh = refresh
    Render = function() if render then render() end end
end

local function NextPoint(leg)
    for _, step in ipairs(leg.steps) do
        local title = G.TRANSIT_TITLE[step.kind]
        if title and not step.passed and step.from and step.from.mapID then return step.from, title(step, leg.number), step end
    end
    if leg.stop.mapID and G.Navigable(leg.stop) then return leg.stop, G.StopTitle(leg), nil end
end

local function Current(t)
    return t ~= nil and not t.leg.done and not (t.step and t.step.passed)
end

-- A reached stop whose waypoint is gone is held (not re-shown on refresh) but no longer live.
local function Held()
    return Current(target) and (target.arrived or not target.gone)
end

local function Live()
    return Current(target) and not target.gone
end

local function Discard(t)
    if not (t and t.handle and not t.gone) then return end
    t.gone = true
    local ok, err = pcall(t.spec.remove, t.handle)
    if not ok then geterrorhandler()(err) end
end

local function Drop()
    local old = target
    target = nil
    if old then
        Discard(old.old)
        Discard(old)
    end
end

local function Reusable(t, leg, step, spec)
    if not (t and t.leg == leg and t.step == step and t.spec == spec and Live()) then return false end
    return t.pending or spec.valid(t.handle)
end

local function Refuse(t)
    refusedAt = { leg = t.leg, step = t.step, spec = t.spec }
end

local function Place(t, point, title)
    if target ~= t then return end
    local old = t.old
    t.old, target = nil, nil
    local handle = t.spec.show(point, title, { keepOnArrival = t.step == nil or nil })
    if not handle then
        t.failed = true
        if old and not old.gone then target = old end
        return
    end
    if handle.refused then
        t.failed = true
        Refuse(t)
        return
    end
    t.handle, t.pending = handle, nil
    t.leg.provider = t.spec
    target = t
end

function G.Show(leg, explicit)
    local spec = ns.Waypoints.Provider()
    if not spec or leg.done then return false end
    local point, title, step = NextPoint(leg)
    if not point then return false end
    local r = refusedAt
    if r and not explicit and r.leg == leg and r.step == step and r.spec == spec then return false end
    refusedAt = nil
    if Reusable(target, leg, step, spec) then return true end
    ns.Waypoints.Watch()
    local old = target
    if old and old.pending then old = old.old end
    local t = { leg = leg, spec = spec, step = step, pending = true, old = old }
    target = t
    ns.UI.Defer(DEFER_KEY, function() Place(t, point, title) end)
    return not t.failed
end

local function Advance(t)
    if not G.Show(t.leg) then
        if target == t then target = nil end
        Discard(t)
    end
end

function G.PointAt(leg)
    if G.Show(leg, true) then externalTarget = false end
end

function G.Follow(first)
    if not first then
        Drop()
        followedLeg = nil
    elseif not externalTarget and (first ~= followedLeg or not Held()) then
        G.Show(first)
        followedLeg = first
    end
end

function G.ArrowLeg()
    if Live() then return target.leg end
end

function G.Clear()
    Drop()
    followedLeg = nil
end

function G.End()
    G.Clear()
    externalTarget, refusedAt = false, nil
end

-- Providers sharing one show function share one waypoint, so the target carries over.
function G.Reguide(new)
    local t = target
    externalTarget, refusedAt = false, nil
    if t and new and t.spec.show == new.show then
        t.spec, t.leg.provider = new, new
        return
    end
    followedLeg = nil
    Drop()
end

function G.RemoveLeg(leg)
    if target and target.leg == leg then Drop() end
end

function G.DropTransit(step)
    if target and target.step == step then Drop() end
end

function G.Passed(step)
    if target and target.step == step and target.handle then Advance(target) end
end

function G.Arrived(handle)
    local t = target
    if not (t and t.handle == handle) or t.arrived then return end
    t.arrived = true
    if not t.step then
        Render()
        return
    end
    t.step.passed = true
    Advance(t)
    Refresh()
end

function G.Removed(handle)
    local t = target
    if not (t and t.handle == handle) or t.gone then return end
    t.gone = true
    if t.arrived then return end
    target = nil
    if handle.refused then Refuse(t) else externalTarget = true end
    Render()
end
