local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local listener, watched, pending = {}, nil, false

local function RedrawSoon()
    if pending then return end
    pending = true
    C_Timer.After(0, function()
        pending = false
        if R.window and R.window:IsShown() and R.Redraw then R.Redraw() end
    end)
end

local function Watch(TomTom)
    if watched == TomTom or not TomTom.RegisterCallback then return end
    watched = TomTom
    TomTom.RegisterCallback(listener, "WaypointRemoved", RedrawSoon)
    TomTom.RegisterCallback(listener, "WaypointAdded", RedrawSoon)
end

local function TargetOf(rec)
    if rec.inProgress then return nil end
    if rec.canStart then return rec.giver, rec.hint end
    if rec.awaitsItem and not rec.repeatable then
        local drop = R.Located(rec.dropFrom)
        return drop, drop and R.HintFor(drop)
    end
end

function R.MarkTargets(fm)
    local out, seen, unlocated = {}, {}, 0
    local groups = fm and fm.groups or {}
    local recs = {}
    for _, zone in ipairs(groups.zones or {}) do
        for _, rec in ipairs(zone.quests or {}) do recs[#recs + 1] = rec end
    end
    for _, rec in ipairs(groups.later or {}) do recs[#recs + 1] = rec end
    local representatives = #recs
    for i = 1, representatives do
        local rec = recs[i]
        for id in pairs(rec.entry and rec.entry.members or {}) do
            local member = fm.recs and fm.recs[id] or fm.extra and fm.extra[id]
            if member and not member.repeatable then recs[#recs + 1] = member end
        end
    end
    for _, rec in ipairs(recs) do
        local npc, hint = TargetOf(rec)
        local point, title
        if npc then point, title = R.MapPoint(npc, hint) end
        local key = point and point.x and point.y and (point.mapID .. ":" .. point.x .. ":" .. point.y)
        if key and not seen[key] then
            seen[key] = true
            out[#out + 1] = { mapID = point.mapID, x = point.x, y = point.y, title = title }
        elseif npc and not key then
            unlocated = unlocated + 1
        end
    end
    return out, unlocated
end

local function Exists(TomTom, t)
    return TomTom.WaypointExists and TomTom:WaypointExists(t.mapID, t.x, t.y, t.title)
end

function R.Unmarked(targets)
    local TomTom = _G.TomTom
    if not TomTom then return targets end
    Watch(TomTom)
    local out = {}
    for _, t in ipairs(targets) do
        if not Exists(TomTom, t) then out[#out + 1] = t end
    end
    return out
end

function R.MarkAll(fm, onDone)
    local id = fm and fm.faction and fm.faction.id
    if not R.HasTomTom() then return end
    local targets = R.Unmarked(R.MarkTargets(fm))
    if not id or #targets == 0 then return end
    local inline = true
    ns.UI.Defer("KLH_RepFinderMarks_" .. id, function()
        if R.HasTomTom() then
            local tt = _G.TomTom
            Watch(tt)
            for _, t in ipairs(targets) do
                if not Exists(tt, t) then
                    tt:AddWaypoint(t.mapID, t.x, t.y,
                        { title = t.title, from = "KlausisLittleHelpers", persistent = false, crazy = false })
                end
            end
        end
        if onDone and not inline then onDone() end
    end)
    inline = false
end
