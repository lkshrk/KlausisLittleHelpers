local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local Wp = ns.Waypoints

R.Unmarked = Wp.Unmarked

local function RedrawShown()
    if R.window and R.window:IsShown() and R.Redraw then R.Redraw() end
end

function R.RefreshMarks()
    local page = R.window and R.window:IsShown() and R.window.page
    if not (page and page:IsShown() and page.fm) then return end
    page.markAll:Refresh()
    page.detail.mapButton:Update(page.detail.rec)
end

Wp.OnChanged(R, R.RefreshMarks)
Wp.OnProviderChanged(R, RedrawShown)

local function TargetOf(rec)
    if rec.inProgress then return nil end
    if rec.canStart then return rec.giver, rec.hint end
    if rec.awaitsItem and not rec.repeatable then
        local drop = R.Located(rec.dropFrom)
        return drop, drop and R.HintFor(drop)
    end
end

function R.GiverStops(fm)
    local stops, byKey, unlocated = {}, {}, 0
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
            if member and not member.repeatable and not member.sharedFrom then recs[#recs + 1] = member end
        end
    end
    local counted = {}
    for _, rec in ipairs(recs) do
        local duplicate = rec.id and counted[rec.id]
        if rec.id then counted[rec.id] = true end
        local npc, hint
        if not duplicate then npc, hint = TargetOf(rec) end
        local point, title
        if npc then point, title = R.MapPoint(npc, hint) end
        local key = point and point.x and point.y and (point.mapID .. ":" .. point.x .. ":" .. point.y)
        if key then
            local stop = byKey[key]
            if not stop then
                stop = { mapID = point.mapID, x = point.x, y = point.y, name = title, title = title, hint = hint and hint.text,
                    quests = {}, questIds = {}, levels = {} }
                byKey[key] = stop
                stops[#stops + 1] = stop
            end
            if rec.id and not duplicate then
                local n = #stop.questIds + 1
                stop.questIds[n], stop.quests[n], stop.levels[n] = rec.id, rec.name or ("Quest " .. rec.id), tonumber(rec.level) or false
            end
        elseif npc then
            unlocated = unlocated + 1
        end
    end
    return stops, unlocated
end

function R.MarkTargets(fm)
    local stops, unlocated = (R.GiverPlan or R.GiverStops)(fm)
    local out = {}
    for i, stop in ipairs(stops) do
        out[i] = { mapID = stop.mapID, x = stop.x, y = stop.y, title = stop.title }
    end
    return out, unlocated
end

function R.MarkAll(fm, onDone)
    local id = fm and fm.faction and fm.faction.id
    if not Wp.Can("marks") then return end
    local targets = R.Unmarked(R.MarkTargets(fm))
    if not id or #targets == 0 then return end
    Wp.AddAll(targets, "KLH_RepFinderMarks_" .. id, onDone)
end
