local _, ns = ...

local L = ns.RepFinderLogic or {}
ns.RepFinderLogic = L

function L.FactionsFor(side)
    local out = {}
    for _, faction in ipairs(ns.Data.RepFactions) do
        if faction.side == nil or faction.side == side then out[#out + 1] = faction end
    end
    return out
end

function L.FactionById(id)
    for _, faction in ipairs(ns.Data.RepFactions) do
        if faction.id == id then return faction end
    end
end

function L.IsLive(faction, questId)
    for _, range in ipairs(faction.notLive or {}) do
        if questId >= range[1] and questId <= range[2] then return false end
    end
    return true
end

local function timeOf(rec)
    return rec.time or math.huge
end

local function byTime(a, b)
    local ta, tb = timeOf(a), timeOf(b)
    if ta ~= tb then return ta < tb end
    return a.id < b.id
end

local UNKNOWN = {}

function L.Group(recs)
    local out = { zones = {}, repeatable = {}, later = {}, available = 0, open = #recs }
    local byName = {}
    for _, rec in ipairs(recs) do
        if rec.canStart or rec.inProgress then
            if rec.repeatable then
                out.repeatable[#out.repeatable + 1] = rec
            else
                local name = rec.giver and rec.giver.zone
                local key = name or UNKNOWN
                local zone = byName[key]
                if not zone then
                    zone = { name = name or "Other", unknown = not name or nil, quests = {} }
                    byName[key] = zone
                    out.zones[#out.zones + 1] = zone
                end
                zone.quests[#zone.quests + 1] = rec
                if rec.canStart and not rec.inProgress then out.available = out.available + 1 end
            end
        else
            out.later[#out.later + 1] = rec
        end
    end
    for _, zone in ipairs(out.zones) do
        table.sort(zone.quests, byTime)
        zone.time = timeOf(zone.quests[1])
    end
    table.sort(out.zones, function(a, b)
        if a.time ~= b.time then return a.time < b.time end
        return a.name < b.name
    end)
    table.sort(out.repeatable, byTime)
    table.sort(out.later, byTime)
    return out
end

function L.OrderFactions(list)
    local items = {}
    for i, entry in ipairs(list) do items[i] = { entry = entry, index = i } end
    table.sort(items, function(a, b)
        local oa, ob = a.entry.open > 0, b.entry.open > 0
        if oa ~= ob then return oa end
        if a.entry.available ~= b.entry.available then return a.entry.available > b.entry.available end
        return a.index < b.index
    end)
    local out = {}
    for i, item in ipairs(items) do out[i] = item.entry end
    return out
end

L.OVERVIEW_GROUPS = {
    { key = "available", name = "Quests available" },
    { key = "idle", name = "Nothing to pick up right now" },
    { key = "completed", name = "Completed" },
}

function L.OverviewKey(fm)
    if fm.exalted then return "completed" end
    if (fm.available or 0) > 0 then return "available" end
    return "idle"
end

function L.OverviewGroups(factions, hideCompleted)
    local byKey, out = {}, {}
    for _, spec in ipairs(L.OVERVIEW_GROUPS) do byKey[spec.key] = { key = spec.key, name = spec.name, factions = {} } end
    for _, fm in ipairs(factions or {}) do
        local list = byKey[L.OverviewKey(fm)].factions
        list[#list + 1] = fm
    end
    for _, spec in ipairs(L.OVERVIEW_GROUPS) do
        local g = byKey[spec.key]
        if #g.factions > 0 and not (hideCompleted and spec.key == "completed") then out[#out + 1] = g end
    end
    return out
end

function L.FirstQuest(groups)
    for _, zone in ipairs(groups.zones) do
        for _, rec in ipairs(zone.quests) do
            if rec.canStart then return rec.id end
        end
    end
    local first = groups.zones[1]
    if first then return first.quests[1].id end
    if groups.repeatable[1] then return groups.repeatable[1].id end
    if groups.later[1] then return groups.later[1].id end
    return nil
end
