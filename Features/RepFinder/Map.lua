local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R
local Wp = ns.Waypoints

function R.Located(npc)
    return npc and npc.mapID and npc or nil
end

function R.MapNpc(rec)
    if not rec or rec.state == "done" then return nil end
    if rec.inProgress and rec.finisher then return rec.finisher end
    return rec.giver or (rec.awaitsItem and R.Located(rec.dropFrom)) or nil
end

function R.MapPoint(npc, hint)
    if not npc then return nil end
    if npc.mapID and npc.x and npc.y and ns.Waypoints.MapKnown(npc.mapID) then
        return npc, npc.via and ((npc.title or npc.name) .. " via " .. npc.via) or npc.name
    end
    local e = hint and hint.entrance
    if e and ns.Waypoints.MapKnown(e.mapID) then return e, npc.name .. " via " .. e.name end
    return nil
end

function R.MapTarget(rec)
    local npc = R.MapNpc(rec)
    if not npc then return nil end
    local hint
    if npc == rec.giver then hint = rec.hint else hint = R.HintFor(npc) end
    return R.MapPoint(npc, hint)
end

function R.CanShowOnMap(rec)
    return R.MapTarget(rec) ~= nil
end

function R.ShowOnMap(rec)
    local point, title = R.MapTarget(rec)
    if point then Wp.Show(point, title, { deferKey = "KLH_RepFinderMap" }) end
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

function R.VendorPoint(vendor)
    local npc = vendor and vendor.npc
    if not npc then return nil end
    return R.MapPoint(npc, R.HintFor(npc))
end

function R.CanShowVendorOnMap(vendor)
    return R.VendorPoint(vendor) ~= nil
end

function R.ShowVendorOnMap(vendor)
    local point, title = R.VendorPoint(vendor)
    if point then Wp.Show(point, title, { deferKey = "KLH_RepFinderVendor" }) end
end
