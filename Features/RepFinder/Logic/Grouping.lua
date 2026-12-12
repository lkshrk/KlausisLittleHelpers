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

local function LacksProfession(rec)
    return rec.profession ~= nil and rec.profession.missing == true and not rec.inProgress
end

function L.InheritProfessions(recs)
    local changed = true
    while changed do
        changed = false
        for _, rec in pairs(recs) do
            if not LacksProfession(rec) and rec.state ~= "log" and rec.state ~= "progress" then
                for _, pre in ipairs(rec.prereqs or {}) do
                    local other = recs[pre]
                    if other and LacksProfession(other) then
                        rec.profession, changed = other.profession, true
                        break
                    end
                end
            end
        end
    end
    local n = 0
    for _, rec in pairs(recs) do
        if LacksProfession(rec) then n = n + 1 end
    end
    return n
end

function L.Group(recs)
    local out = { zones = {}, repeatable = {}, later = {}, professions = {}, available = 0, repeatableNow = 0, open = #recs }
    local byName, byProfession = {}, {}
    for _, rec in ipairs(recs) do
        if LacksProfession(rec) then
            local name = rec.profession.name or "Other professions"
            local group = byProfession[name]
            if not group then
                group = { name = name, quests = {} }
                byProfession[name] = group
                out.professions[#out.professions + 1] = group
            end
            group.quests[#group.quests + 1] = rec
            out.open = out.open - 1
        elseif rec.canStart or rec.inProgress then
            if rec.repeatable then
                out.repeatable[#out.repeatable + 1] = rec
                if rec.canStart and not rec.inProgress then out.repeatableNow = out.repeatableNow + 1 end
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
    for _, group in ipairs(out.professions) do table.sort(group.quests, byTime) end
    table.sort(out.professions, function(a, b) return a.name < b.name end)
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

L.OVERVIEW_KINDS = {
    { key = "forever", name = "Forever" },
    { key = "classic", name = "Classic" },
    { key = "cities", name = "Cities" },
    { key = "writs", name = "Writs" },
    { key = "battlegrounds", name = "Battlegrounds" },
    { key = "currencies", name = "Currencies" },
}

L.OVERVIEW_FILTERS = {
    { key = "all", text = "All" },
    { key = "discovered", text = "Discovered" },
    { key = "quests", text = "To pick up now" },
}

local KIND_KEYS = {}
for _, kind in ipairs(L.OVERVIEW_KINDS) do KIND_KEYS[kind.key] = true end

local function shownAsChain(entry)
    local chain = entry.entry and entry.entry.chain or entry.chain or {}
    return #chain >= 2 and entry.chainRep ~= nil
end

function L.RepNow(fm)
    local rep, count = 0, 0
    for _, zone in ipairs(fm.groups and fm.groups.zones or {}) do
        for _, entry in ipairs(zone.quests) do
            if entry.canStart and not entry.inProgress and not entry.repeatable then
                count = count + 1
                rep = rep + (shownAsChain(entry) and entry.chainRep.remaining or entry.rep or 0)
            end
        end
    end
    return rep, count
end

local function kindOf(fm)
    local group = fm.faction.group
    return KIND_KEYS[group] and group or "classic"
end

local function matches(fm, needle)
    return string.find((fm.faction.name or ""):lower(), needle, 1, true) ~= nil
end

local function byStanding(a, b)
    if (a.exalted and true or false) ~= (b.exalted and true or false) then return not a.exalted end
    local ra, rb = a.repNow or 0, b.repNow or 0
    if ra ~= rb then return ra > rb end
    local na, nb = (a.faction.name or ""):lower(), (b.faction.name or ""):lower()
    if na ~= nb then return na < nb end
    return a.faction.id < b.faction.id
end

function L.OverviewLayout(factions, opts)
    opts = opts or {}
    local needle = opts.search and opts.search ~= "" and opts.search:lower() or nil
    local filter = opts.filter or "all"
    local collapsed = opts.collapsed or {}
    local byId = {}
    for _, fm in ipairs(factions or {}) do byId[fm.faction.id] = fm end
    local shelf, starred = {}, {}
    for _, id in ipairs(opts.favourites or {}) do
        local fm = byId[id]
        if fm and not starred[id] then
            starred[id] = true
            if not needle or matches(fm, needle) then shelf[#shelf + 1] = fm end
        end
    end
    local byKind, totals = {}, {}
    for _, kind in ipairs(L.OVERVIEW_KINDS) do byKind[kind.key], totals[kind.key] = {}, 0 end
    for _, fm in ipairs(factions or {}) do
        local keep
        if not starred[fm.faction.id] then totals[kindOf(fm)] = totals[kindOf(fm)] + 1 end
        if starred[fm.faction.id] then
            keep = false
        elseif needle then
            keep = matches(fm, needle)
        else
            keep = not (filter == "discovered" and not fm.discovered)
                and not (filter == "quests" and (fm.available or 0) + (fm.repeatableNow or 0) <= 0)
                and not (opts.hideCompleted and (fm.exalted or fm.allDone))
        end
        if keep then
            local list = byKind[kindOf(fm)]
            list[#list + 1] = fm
        end
    end
    local out = { shelf = shelf, groups = {}, order = {}, empty = false }
    local shown = 0
    for _, fm in ipairs(shelf) do out.order[#out.order + 1] = fm end
    for _, kind in ipairs(L.OVERVIEW_KINDS) do
        local list = byKind[kind.key]
        if #list > 0 then shown = shown + #list end
        if #list > 0 or (not needle and totals[kind.key] > 0) then
            table.sort(list, byStanding)
            local isCollapsed = not needle and collapsed[kind.key] == true
            out.groups[#out.groups + 1] = { key = kind.key, name = kind.name, factions = list, total = totals[kind.key], collapsed = isCollapsed }
            if not isCollapsed then
                for _, fm in ipairs(list) do out.order[#out.order + 1] = fm end
            end
        end
    end
    out.empty = #shelf == 0 and shown == 0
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
    local profession = groups.professions and groups.professions[1]
    return profession and profession.quests[1].id or nil
end
