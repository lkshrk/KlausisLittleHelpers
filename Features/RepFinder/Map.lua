local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

function R.Located(npc)
    return npc and npc.mapID and npc or nil
end

function R.HasTomTom()
    return _G.TomTom and _G.TomTom.AddWaypoint and true or false
end

function R.MapNpc(rec)
    if not rec then return nil end
    if rec.inProgress and rec.finisher then return rec.finisher end
    return rec.giver or R.Located(rec.dropFrom)
end

function R.MapPoint(npc, hint)
    if not npc then return nil end
    if npc.mapID and npc.x and npc.y and C_Map.GetMapInfo(npc.mapID) then return npc, npc.name end
    local e = hint and hint.entrance
    if e and C_Map.GetMapInfo(e.mapID) then return e, npc.name .. " via " .. e.name end
    return nil
end

local function MapTarget(rec)
    local npc = R.MapNpc(rec)
    if not npc then return nil end
    local hint
    if npc == rec.giver then hint = rec.hint else hint = R.HintFor(npc) end
    return R.MapPoint(npc, hint)
end

function R.CanShowOnMap(rec)
    return MapTarget(rec) ~= nil
end

local function ArrowBusy(TomTom)
    local RP = ns.RoutePlanner
    if RP and RP.Active and RP.Active() then return true end
    return TomTom.IsCrazyArrowEmpty ~= nil and not TomTom:IsCrazyArrowEmpty()
end

function R.ShowOnMap(rec)
    local point, title = MapTarget(rec)
    if not point then return end
    ns.UI.Defer("KLH_RepFinderMap", function()
        local TomTom = _G.TomTom
        if R.HasTomTom() then
            if not (TomTom.WaypointExists and TomTom:WaypointExists(point.mapID, point.x, point.y, title)) then
                TomTom:AddWaypoint(point.mapID, point.x, point.y,
                    { title = title, from = "KlausisLittleHelpers", persistent = false, crazy = not ArrowBusy(TomTom) })
            end
        elseif C_Map.CanSetUserWaypointOnMap(point.mapID) then
            C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(point.mapID, point.x, point.y))
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
        OpenWorldMap(point.mapID)
    end)
end

local function PrereqRec(req)
    local giver = req and req.giver
    if not giver then return nil end
    return { id = req.questId, name = req.need, giver = giver, hint = R.HintFor(giver) }
end

function R.CanShowPrereqOnMap(req)
    return R.CanShowOnMap(PrereqRec(req))
end

function R.ShowPrereqOnMap(req)
    local rec = PrereqRec(req)
    if rec then R.ShowOnMap(rec) end
end
