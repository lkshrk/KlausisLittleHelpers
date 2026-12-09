local _, ns = ...

local Wp = {}
ns.Waypoints = Wp

local FROM = "KlausisLittleHelpers"
local listener, watched = {}, nil
local owners, order, pending, mapKnown = {}, {}, {}, {}

function Wp.HasTomTom()
    return _G.TomTom and _G.TomTom.AddWaypoint and true or false
end

local function Notify(owner)
    if pending[owner] then return end
    pending[owner] = true
    C_Timer.After(0, function()
        pending[owner] = nil
        owners[owner]()
    end)
end

local function Changed()
    for _, owner in ipairs(order) do Notify(owner) end
end

-- TomTom may load after us, so the callbacks are registered on first use.
local function Watch(TomTom)
    if watched == TomTom or not TomTom.RegisterCallback then return end
    watched = TomTom
    TomTom.RegisterCallback(listener, "WaypointRemoved", Changed)
    TomTom.RegisterCallback(listener, "WaypointAdded", Changed)
end

function Wp.OnChanged(owner, fn)
    if not owners[owner] then order[#order + 1] = owner end
    owners[owner] = fn
end

local function ExistsIn(TomTom, t)
    return TomTom.WaypointExists and TomTom:WaypointExists(t.mapID, t.x, t.y, t.title) and true or false
end

function Wp.MapKnown(mapID)
    mapID = ns.Plain.Number(mapID)
    if not mapID then return false end
    local known = mapKnown[mapID]
    if known == nil then
        local info = C_Map.GetMapInfo(mapID)
        if ns.Plain.IsSecret(info) then return true end
        known = info ~= nil
        mapKnown[mapID] = known
    end
    return known
end

function Wp.Unmarked(targets)
    local TomTom = _G.TomTom
    if not TomTom then return targets end
    Watch(TomTom)
    local out = {}
    for _, t in ipairs(targets) do
        if not ExistsIn(TomTom, t) then out[#out + 1] = t end
    end
    return out
end

function Wp.AddAll(targets, deferKey, onDone)
    assert(deferKey, "Waypoints.AddAll needs a deferKey")
    local inline = true
    ns.UI.Defer(deferKey, function()
        if Wp.HasTomTom() then
            local TomTom = _G.TomTom
            Watch(TomTom)
            for _, t in ipairs(targets) do
                if not ExistsIn(TomTom, t) then
                    TomTom:AddWaypoint(t.mapID, t.x, t.y, { title = t.title, from = FROM, persistent = false, crazy = false })
                end
            end
        end
        if onDone and not inline then onDone() end
    end)
    inline = false
end

local function ArrowBusy(TomTom)
    local RP = ns.RoutePlanner
    if RP and RP.Active and RP.Active() then return true end
    return TomTom.IsCrazyArrowEmpty ~= nil and not TomTom:IsCrazyArrowEmpty()
end

function Wp.Show(point, title, opts)
    assert(opts and opts.deferKey, "Waypoints.Show needs opts.deferKey")
    ns.UI.Defer(opts.deferKey, function()
        if Wp.HasTomTom() then
            local TomTom = _G.TomTom
            if not ExistsIn(TomTom, { mapID = point.mapID, x = point.x, y = point.y, title = title }) then
                TomTom:AddWaypoint(point.mapID, point.x, point.y,
                    { title = title, from = FROM, persistent = false, crazy = not ArrowBusy(TomTom) })
            end
        elseif C_Map.CanSetUserWaypointOnMap(point.mapID) then
            C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(point.mapID, point.x, point.y))
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
        OpenWorldMap(point.mapID)
    end)
end
