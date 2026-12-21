local _, ns = ...

local W = {}
ns.RouteWaypoints = W

local Wp, G = ns.Waypoints, ns.RouteGuide
local legs = {}
local Refresh = function() end
local Wanted = function() return false end
local followedLeg, targetLeg, arrowUid
local pendingLeg, pendingUid, pendingAmbiguous
local observed, callbackOwner, removedArrowUid
local externalTarget = false
local paused = false
local ownRemoval = false
local listening = false
local goneQueue, goneQueued = {}, false

W.Navigable = G.Navigable

function W.Attach(routeLegs, refresh, wanted, render)
    legs, Refresh, Wanted = routeLegs, refresh, wanted
    W.Render = render
    G.Attach(refresh, render)
end

function W.Guided()
    return Wp.Provider() ~= nil
end

function W.Marks()
    return Wp.Can("marks")
end

function W.Guidance()
    local spec = Wp.Provider()
    if spec then return { label = spec.label, arrow = spec.caps.arrow == true, arrowName = spec.arrowName or spec.label } end
end

local function Marker()
    local spec = Wp.Provider()
    if spec and spec.caps.marks then return spec end
end

local function Single()
    local spec = Wp.Provider()
    return spec ~= nil and not spec.caps.marks
end

local function ValidWaypoint(uid)
    local spec = Marker()
    return uid ~= nil and spec ~= nil and spec.valid(uid)
end

local function ClearArrow()
    local arrowSet = arrowUid
    followedLeg, targetLeg, arrowUid = nil, nil, nil
    local spec = Marker()
    if arrowSet and spec and observed == spec then spec.clearArrow() end
end

function W.SetPaused(value)
    paused = value
    if value then
        ClearArrow()
        G.Clear()
    end
end

function W.ArrowTo(leg)
    if paused or leg.done then return end
    if Single() then return G.Show(leg) end
    W.Init(callbackOwner)
    local spec = Marker()
    if not spec or observed ~= spec or leg.provider ~= spec then return end
    local uid = leg.uid
    for _, transit in ipairs(leg.transit) do
        if ValidWaypoint(transit.uid) then
            uid = transit.uid
            break
        end
    end
    if ValidWaypoint(uid) then
        pendingLeg, pendingUid, pendingAmbiguous = leg, uid, false
        spec.setArrow(uid)
        if pendingAmbiguous then targetLeg, arrowUid, externalTarget = nil, nil, true end
        pendingLeg, pendingUid, pendingAmbiguous = nil, nil, nil
        return targetLeg == leg and arrowUid == uid
    end
end

function W.PointAt(leg)
    if Single() then
        if not paused and not leg.done then G.PointAt(leg) end
        return
    end
    W.ArrowTo(leg)
end

local function LiveArrow()
    return targetLeg and not targetLeg.done and ValidWaypoint(arrowUid)
end

function W.ArrowLeg()
    if paused then return end
    if Single() then return G.ArrowLeg() end
    if LiveArrow() then return targetLeg end
end

function W.FollowArrow(first)
    if paused then return end
    if Single() then return G.Follow(first) end
    if first and (first.uid or #first.transit > 0) then W.Init(callbackOwner) end
    if not first then
        ClearArrow()
    elseif not externalTarget and (first ~= followedLeg or not LiveArrow()) and (first.uid or #first.transit > 0) then
        W.ArrowTo(first)
        followedLeg = first
    end
end

local function RemoveOwn(spec, uid)
    if not (spec and uid ~= nil and spec.valid(uid)) then return end
    ownRemoval = true
    spec.remove(uid)
    ownRemoval = false
end

local function RemoveMarks(leg)
    for _, transit in ipairs(leg.transit) do RemoveOwn(leg.provider, transit.uid) end
    RemoveOwn(leg.provider, leg.uid)
end

function W.RemoveLeg(leg)
    if targetLeg == leg then ClearArrow() end
    G.RemoveLeg(leg)
    RemoveMarks(leg)
end

local MARKS_JOB = "KLH_RouteMarks"

function W.NewRoute()
    G.End()
end

function W.RemoveRoute()
    ClearArrow()
    G.End()
    for _, leg in ipairs(legs) do
        if not leg.done then W.RemoveLeg(leg) end
    end
end

function W.ClearAll()
    local spec = Marker()
    if not spec then return end
    ownRemoval = true
    local cleared, err = pcall(spec.clearAll)
    ownRemoval = false
    if not cleared then error(err, 0) end
end

function W.DropTransit(leg, step)
    G.DropTransit(step)
    for i, transit in ipairs(leg.transit) do
        if transit.step == step then
            RemoveOwn(leg.provider, transit.uid)
            table.remove(leg.transit, i)
            return
        end
    end
end

local function TakeFlight(leg, step)
    for _, transit in ipairs(leg.transit) do
        if transit.step == step and transit.uid then RemoveOwn(leg.provider, transit.uid); transit.uid = nil end
    end
    step.passed, step.taken = true, true
    G.Passed(step)
    Refresh()
end

function W.OnTaxiTaken()
    local TV = ns.RouteTravel
    local node = TV and TV.TakeTaxiTarget and TV.TakeTaxiTarget()
    if not UnitOnTaxi("player") then return end
    local leg = ns.RouteAutoFly.Leg(legs, W.ArrowLeg())
    if not leg then return end
    for _, step in ipairs(leg.steps) do
        local hops = step.hops
        if step.kind == "flight" and not step.taken and type(hops) == "table" and hops[#hops] == node then
            return TakeFlight(leg, step)
        end
    end
    if node ~= nil then return end
    for _, transit in ipairs(leg.transit) do
        if transit.kind == "flight" and ValidWaypoint(transit.uid) then return TakeFlight(leg, transit.step) end
    end
end

local function OnWaypointGone(uid)
    if ownRemoval or uid == nil then return end
    for _, leg in ipairs(legs) do
        if not leg.done then
            if leg.uid == uid then
                leg.uid = nil
                if uid == arrowUid or uid == removedArrowUid then
                    removedArrowUid = nil
                    Refresh()
                end
                return
            end
            for _, transit in ipairs(leg.transit) do
                if transit.uid == uid then
                    transit.uid = nil
                    transit.step.passed = true
                    Refresh()
                    return
                end
            end
        end
    end
end

local function FlushGone()
    goneQueued = false
    local queue = goneQueue
    goneQueue = {}
    for _, uid in ipairs(queue) do OnWaypointGone(uid) end
end

local function QueueGone(uid)
    if ownRemoval or uid == nil then return end
    goneQueue[#goneQueue + 1] = uid
    if not goneQueued then
        goneQueued = true
        C_Timer.After(0, FlushGone)
    end
end

local function OnWaypointsReloaded()
    wipe(goneQueue)
    local changed = false
    for _, leg in ipairs(legs) do
        if not leg.done then
            local spec = leg.provider
            local function Stale(uid) return uid ~= nil and not (spec and spec.valid(uid)) end
            local stale = Stale(leg.uid)
            for _, transit in ipairs(leg.transit) do
                if Stale(transit.uid) then stale = true end
            end
            if stale then
                W.RebuildLeg(leg)
                changed = true
            end
        end
    end
    if changed then Refresh() end
end

local function OnArrowChanged(uid)
    if Single() then
        if W.Render then W.Render() end
        return
    end
    if pendingUid and uid ~= pendingUid then pendingAmbiguous = true end
    if pendingUid and uid == pendingUid and not pendingAmbiguous then
        targetLeg, arrowUid, externalTarget = pendingLeg, uid, false
    else
        if not uid and arrowUid then removedArrowUid = arrowUid end
        targetLeg, arrowUid, externalTarget = nil, nil, uid ~= nil
    end
    if not pendingUid and W.Render then W.Render() end
end

local function AddMark(spec, point, title, keepOnArrival)
    if not point.mapID then return nil end
    return spec.mark(point, title, { keepOnArrival = keepOnArrival, silent = true, world = false })
end

function W.AddLeg(leg)
    leg.marking = nil
    local spec = Marker()
    if not spec then return 0 end
    leg.provider = spec
    local stop, count = leg.stop, 0
    for _, step in ipairs(leg.steps) do
        local title = G.TRANSIT_TITLE[step.kind]
        if title and not step.passed then
            local uid = AddMark(spec, step.from, title(step, leg.number))
            if uid then
                leg.transit[#leg.transit + 1] = { kind = step.kind, uid = uid, step = step }
                count = count + 1
            end
        end
    end
    leg.uid = W.Navigable(stop) and AddMark(spec, stop, G.StopTitle(leg), true) or nil
    return count + (leg.uid and 1 or 0)
end

function W.RebuildLeg(leg)
    leg.marking = nil
    if targetLeg == leg then ClearArrow() end
    RemoveMarks(leg)
    leg.uid = nil
    wipe(leg.transit)
    if Wanted() and W.Marks() then W.AddLeg(leg) end
end

-- Marks as many legs as fit in this frame and the rest over the next ones; returns the marks placed now.
function W.MarkLegs(list)
    for _, leg in ipairs(list) do leg.marking = true end
    return Wp.Spread(MARKS_JOB, list, function(leg)
        if leg.marking and not leg.done then return W.AddLeg(leg) end
    end, function(inline) if not inline then Refresh() end end)
end

local function Quietly(fn, ...)
    ownRemoval = true
    local ok, err = pcall(fn, ...)
    ownRemoval = false
    if not ok then geterrorhandler()(err) end
end

function W.Reguide(old, new)
    local arrowSet = arrowUid
    followedLeg, targetLeg, arrowUid, removedArrowUid = nil, nil, nil, nil
    if arrowSet and old and observed == old then Quietly(old.clearArrow) end
    observed = nil
    wipe(goneQueue)
    for _, leg in ipairs(legs) do
        if not leg.done then
            local spec = leg.provider
            if spec and spec.caps.marks then
                for _, transit in ipairs(leg.transit) do Quietly(RemoveOwn, spec, transit.uid) end
                Quietly(RemoveOwn, spec, leg.uid)
            end
            leg.provider, leg.uid = nil, nil
            wipe(leg.transit)
        end
    end
    Quietly(G.Reguide, new)
    if Wanted() and new and new.caps.marks then
        for _, leg in ipairs(legs) do
            if not leg.done then W.AddLeg(leg) end
        end
    end
    W.Init(callbackOwner)
end

local handlers = {
    removed = function(uid)
        QueueGone(uid)
        G.Removed(uid)
    end,
    arrived = function(uid)
        OnWaypointGone(uid)
        G.Arrived(uid)
    end,
    arrow = OnArrowChanged,
    reloaded = OnWaypointsReloaded,
}

function W.Init(owner)
    callbackOwner = owner or callbackOwner
    if not callbackOwner then return end
    if not listening then
        listening = true
        Wp.Listen(W, handlers)
    end
    local spec = Marker()
    if observed == spec then return end
    observed = nil
    targetLeg, arrowUid, removedArrowUid = nil, nil, nil
    if not spec then return end
    Wp.Watch()
    observed = spec
    externalTarget = not spec.arrowEmpty()
end
