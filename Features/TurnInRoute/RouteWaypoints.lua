local _, ns = ...

local W = {}
ns.RouteWaypoints = W

local legs = {}
local Refresh = function() end
local Wanted = function() return false end
local followedLeg, targetLeg, arrowUid
local pendingLeg, pendingUid, pendingAmbiguous
local observedTomTom, callbackOwner, removedArrowUid
local externalTarget = false
local warnedUnsupported = false
local paused = false
local ownRemoval = false
local goneQueue, goneQueued = {}, false
local OWNER = "KlausisLittleHelpers"

function W.Attach(routeLegs, refresh, wanted, render)
    legs, Refresh, Wanted = routeLegs, refresh, wanted
    W.Render = render
end

function W.Has()
    local tomtom, addons = _G.TomTom, _G.C_AddOns
    if not tomtom or not addons or type(addons.GetAddOnMetadata) ~= "function" then return false end
    if type(addons.IsAddOnLoaded) == "function" and not addons.IsAddOnLoaded("TomTom") then return false end
    local version = addons.GetAddOnMetadata("TomTom", "Version")
    if not version and type(addons.IsAddOnLoaded) ~= "function" then return false end
    local major, minor, patch, suffix = tostring(version or ""):match("^v?(%d+)%.(%d+)%.(%d+)(.*)$")
    major, minor, patch = tonumber(major), tonumber(minor), tonumber(patch)
    local channel = suffix and (suffix == "" or suffix == "-release" or suffix == "-beta" or suffix:match("^%-beta%.%d+$"))
    local supported = channel and major and (major > 4 or (major == 4 and (minor > 4 or (minor == 4 and patch >= 0))))
    if supported then
        local methods = { "AddWaypoint", "RemoveWaypoint", "IsValidWaypoint", "DefaultCallbacks", "SetCrazyArrow", "ClearCrazyArrowPoint", "IsCrazyArrowEmpty", "RegisterCallback" }
        for _, method in ipairs(methods) do
            if type(tomtom[method]) ~= "function" then supported = false; break end
        end
    end
    if supported then return true end
    if not warnedUnsupported then
        warnedUnsupported = true
        ns.Print("TomTom route integration requires TomTom 4.4.0-beta or newer. Update TomTom and reload; routing still works without TomTom.")
    end
    return false
end

local function ValidWaypoint(uid)
    return uid ~= nil and W.Has() and _G.TomTom:IsValidWaypoint(uid)
end

local function Suppressed()
    return ns.RoutePlanner and ns.RoutePlanner.UsingShortestPath and ns.RoutePlanner.UsingShortestPath()
end

local function ClearArrow()
    local TomTom = _G.TomTom
    local arrowSet = arrowUid
    followedLeg, targetLeg, arrowUid = nil, nil, nil
    if arrowSet and observedTomTom == TomTom and W.Has() and TomTom.ClearCrazyArrowPoint then
        local suppress = TomTom.SuppressFeature and pcall(TomTom.SuppressFeature, TomTom, OWNER, "arrow.setclosest")
        local cleared, err = pcall(TomTom.ClearCrazyArrowPoint, TomTom, false)
        if suppress then pcall(TomTom.ReleaseFeature, TomTom, OWNER, "arrow.setclosest") end
        if not cleared then error(err, 0) end
    end
end

function W.SetPaused(value)
    paused = value
    if value then ClearArrow() end
end

function W.ArrowTo(leg)
    if Suppressed() or paused or leg.done then return end
    W.Init(callbackOwner)
    if not observedTomTom or observedTomTom ~= _G.TomTom then return end
    local uid = leg.uid
    for _, transit in ipairs(leg.transit) do
        if ValidWaypoint(transit.uid) then
            uid = transit.uid
            break
        end
    end
    if ValidWaypoint(uid) then
        pendingLeg, pendingUid, pendingAmbiguous = leg, uid, false
        _G.TomTom:SetCrazyArrow(uid, uid.arrivaldistance, uid.title)
        if pendingAmbiguous then targetLeg, arrowUid, externalTarget = nil, nil, true end
        pendingLeg, pendingUid, pendingAmbiguous = nil, nil, nil
        return targetLeg == leg and arrowUid == uid
    end
end

function W.PointAt(leg)
    W.ArrowTo(leg)
end

local function LiveArrow()
    return targetLeg and not targetLeg.done and ValidWaypoint(arrowUid)
end

function W.ArrowLeg()
    if not paused and not Suppressed() and LiveArrow() then return targetLeg end
end

function W.FollowArrow(first)
    if paused or Suppressed() then return end
    if first and (first.uid or #first.transit > 0) then W.Init(callbackOwner) end
    if not first then
        ClearArrow()
    elseif not externalTarget and (first ~= followedLeg or not LiveArrow()) and (first.uid or #first.transit > 0) then
        W.ArrowTo(first)
        followedLeg = first
    end
end

local function RemoveOwn(uid)
    if not ValidWaypoint(uid) then return end
    ownRemoval = true
    pcall(_G.TomTom.RemoveWaypoint, _G.TomTom, uid)
    ownRemoval = false
end

function W.RemoveLeg(leg)
    if targetLeg == leg then ClearArrow() end
    for _, transit in ipairs(leg.transit) do RemoveOwn(transit.uid) end
    RemoveOwn(leg.uid)
end

function W.RemoveRoute()
    ClearArrow()
    for _, leg in ipairs(legs) do
        if not leg.done then W.RemoveLeg(leg) end
    end
end

function W.ClearAll()
    local uids, all = {}, _G.TomTom.waypoints
    for _, entries in pairs(type(all) == "table" and all or {}) do
        if type(entries) == "table" then
            for _, uid in pairs(entries) do uids[#uids + 1] = uid end
        end
    end
    for _, uid in ipairs(uids) do RemoveOwn(uid) end
end

function W.DropTransit(leg, step)
    for i, transit in ipairs(leg.transit) do
        if transit.step == step then
            RemoveOwn(transit.uid)
            table.remove(leg.transit, i)
            return
        end
    end
end

local function TakeFlight(leg, step)
    for _, transit in ipairs(leg.transit) do
        if transit.step == step and transit.uid then RemoveOwn(transit.uid); transit.uid = nil end
    end
    step.passed, step.taken = true, true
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
            local stale = (leg.uid and not ValidWaypoint(leg.uid)) or false
            for _, transit in ipairs(leg.transit) do
                if transit.uid and not ValidWaypoint(transit.uid) then stale = true end
            end
            if stale then
                W.RebuildLeg(leg)
                changed = true
            end
        end
    end
    if changed then Refresh() end
end

local function AddWaypoint(point, title, keepOnArrival)
    if not point.mapID then return nil end
    local TomTom = _G.TomTom
    local opts = { title = title, from = "KlausisLittleHelpers", persistent = false, crazy = false, silent = true, world = false }
    if keepOnArrival then opts.cleardistance = 0 end
    opts.callbacks = TomTom:DefaultCallbacks(opts)
    for distance, callback in pairs(opts.callbacks.distance) do
        opts.callbacks.distance[distance] = function(event, uid, ...)
            callback(event, uid, ...)
            if not TomTom:IsValidWaypoint(uid) then OnWaypointGone(uid) end
        end
    end
    return TomTom:AddWaypoint(point.mapID, point.x, point.y, opts)
end

local TRANSIT_TITLE = {
    flight = function(step, number) return number .. ". Fly to " .. step.to.name end,
    boat = function(step, number) return number .. ". Sail to " .. step.to.name end,
    entrance = function(step, number) return number .. ". Enter via " .. step.from.name end,
}

function W.Navigable(stop)
    return not (stop.entrance and stop.mapID and not C_Map.GetMapInfo(stop.mapID))
end

function W.AddLeg(leg)
    if Suppressed() then return 0 end
    local stop, count = leg.stop, 0
    for _, step in ipairs(leg.steps) do
        local title = TRANSIT_TITLE[step.kind]
        if title and not step.passed then
            local uid = AddWaypoint(step.from, title(step, leg.number))
            if uid then
                leg.transit[#leg.transit + 1] = { kind = step.kind, uid = uid, step = step }
                count = count + 1
            end
        end
    end
    leg.uid = W.Navigable(stop) and AddWaypoint(stop, leg.number .. ". " .. stop.name .. ": " .. table.concat(stop.quests, ", "), true) or nil
    return count + (leg.uid and 1 or 0)
end

function W.RebuildLeg(leg)
    W.RemoveLeg(leg)
    leg.uid = nil
    wipe(leg.transit)
    if Wanted() and W.Has() then W.AddLeg(leg) end
end

function W.Init(owner)
    callbackOwner = owner or callbackOwner
    local TomTom = _G.TomTom
    if not callbackOwner then return end
    if observedTomTom == TomTom then return end
    observedTomTom = nil
    targetLeg, arrowUid, removedArrowUid = nil, nil, nil
    if not W.Has() then return end
    observedTomTom = TomTom
    externalTarget = not TomTom:IsCrazyArrowEmpty()
    TomTom.RegisterCallback(callbackOwner, "ArrowTargetChanged", function(_, uid)
        if pendingUid and uid ~= pendingUid then pendingAmbiguous = true end
        if pendingUid and uid == pendingUid and not pendingAmbiguous then
            targetLeg, arrowUid, externalTarget = pendingLeg, uid, false
        else
            if not uid and arrowUid then removedArrowUid = arrowUid end
            targetLeg, arrowUid, externalTarget = nil, nil, uid ~= nil
        end
        if not pendingUid and W.Render then W.Render() end
    end)
    TomTom.RegisterCallback(callbackOwner, "WaypointRemoved", function(_, uid) QueueGone(uid) end)
    TomTom.RegisterCallback(callbackOwner, "WaypointsReloaded", OnWaypointsReloaded)
end
