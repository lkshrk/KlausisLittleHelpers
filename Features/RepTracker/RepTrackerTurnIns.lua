local _, ns = ...

local T = {}
ns.RepTrackerTurnIns = T

local function number(value)
    if _G.issecretvalue ~= nil and _G.issecretvalue(value) then return nil end
    if type(value) == "number" then return value end
end

local function validCount(value)
    value = number(value)
    if value and value >= 1 then return value end
end

local function tableItems(entry)
    local items = {}
    for key in pairs(entry) do
        if type(key) == "number" then items[#items + 1] = key end
    end
    return items
end

local function itemsOf(quest, entry, learnedFor)
    local ids = (entry and entry.items == true) and tableItems(entry) or quest.items or {}
    local items, seen, unknown = {}, {}, false
    for _, itemID in ipairs(ids) do
        if not seen[itemID] then
            seen[itemID] = true
            local count = validCount(learnedFor and learnedFor[itemID]) or validCount(entry and entry[itemID])
            if not count then unknown = true end
            items[#items + 1] = { itemID, count }
        end
    end
    table.sort(items, function(a, b) return a[1] < b[1] end)
    return items, unknown
end

local function mergeKey(items, rep)
    local parts = { tostring(rep) }
    for _, item in ipairs(items) do parts[#parts + 1] = item[1] .. "x" .. tostring(item[2]) end
    return table.concat(parts, ",")
end

local function add(out, byKey, quest, entry, learnedFor)
    local items, unknown = itemsOf(quest, entry, learnedFor)
    if #items == 0 then return end
    local rep = number(entry and entry.rep) or quest.rep
    local key = mergeKey(items, rep)
    local found = byKey[key]
    if found then
        found.quests[#found.quests + 1] = quest.id
        return
    end
    found = { quests = { quest.id }, items = items, rep = rep, minRep = quest.minRep, maxRep = quest.maxRep, unknown = unknown }
    byKey[key] = found
    out[#out + 1] = found
end

function T.Build(repeatables, counts, learned, skip)
    counts, learned, skip = counts or {}, learned or {}, skip or {}
    local sorted = {}
    for _, quest in ipairs(repeatables or {}) do sorted[#sorted + 1] = quest end
    table.sort(sorted, function(a, b) return a.id < b.id end)
    local out, byKey = {}, {}
    for _, quest in ipairs(sorted) do
        if not skip[quest.id] then add(out, byKey, quest, counts[quest.id], learned[quest.id]) end
    end
    return out
end

function T.RepOf(t, observed)
    for _, questID in ipairs(t.quests) do
        local seen = observed and observed[questID]
        local rep = type(seen) == "table" and number(seen.rep)
        if rep and rep > 0 then return rep end
    end
    return t.rep
end

function T.CapOf(t, observed)
    local cap
    for _, questID in ipairs(t.quests) do
        local seen = observed and observed[questID]
        local standing = type(seen) == "table" and seen.rep == 0 and number(seen.standing)
        if standing and (not cap or standing < cap) then cap = standing end
    end
    return cap
end

function T.Allowed(t, s, observed)
    s = number(s)
    if not s then return false end
    local cap = T.CapOf(t, observed)
    return s >= (t.minRep or -math.huge) and s < (t.maxRep or math.huge) and s < (cap or math.huge) and s < ns.Reputation.CAP
end

local function perSet(t)
    local sum = 0
    for _, item in ipairs(t.items) do sum = sum + item[2] end
    return sum
end

local function ranked(turnIns, observed)
    local list = {}
    for _, t in ipairs(turnIns or {}) do
        local rep = number(T.RepOf(t, observed))
        if not t.unknown and rep and rep > 0 then list[#list + 1] = { t = t, rep = rep, ratio = rep / perSet(t) } end
    end
    table.sort(list, function(a, b)
        if a.ratio ~= b.ratio then return a.ratio > b.ratio end
        return a.t.quests[1] < b.t.quests[1]
    end)
    return list
end

local function sets(t, left)
    local n = math.huge
    for _, item in ipairs(t.items) do n = math.min(n, math.floor((left[item[1]] or 0) / item[2])) end
    return n
end

function T.Value(turnIns, held, s, observed)
    local left, perItem = {}, {}
    for itemID, count in pairs(held or {}) do left[itemID] = number(count) end
    s = number(s)
    if not s then return 0, s, left, perItem end
    local value, start = 0, s
    for _, entry in ipairs(ranked(turnIns, observed)) do
        local t, size = entry.t, perSet(entry.t)
        while sets(t, left) > 0 and T.Allowed(t, s, observed) do
            value, s = value + entry.rep, s + entry.rep
            for _, item in ipairs(t.items) do
                left[item[1]] = left[item[1]] - item[2]
                perItem[item[1]] = (perItem[item[1]] or 0) + entry.rep * item[2] / size
            end
        end
    end
    local room = math.max(0, ns.Reputation.CAP - start)
    if value > room then
        for itemID, rep in pairs(perItem) do perItem[itemID] = rep * room / value end
        value, s = room, start + room
    end
    return value, s, left, perItem
end

function T.LootValue(turnIns, looted, observed)
    local left, value = {}, 0
    for itemID, count in pairs(looted or {}) do left[itemID] = number(count) end
    for _, entry in ipairs(ranked(turnIns, observed)) do
        local n = sets(entry.t, left)
        if n > 0 and n < math.huge then
            value = value + n * entry.rep
            for _, item in ipairs(entry.t.items) do left[item[1]] = left[item[1]] - n * item[2] end
        end
    end
    return value
end

function T.Options(turnIns, sAfter, observed)
    local list = {}
    for _, entry in ipairs(ranked(turnIns, observed)) do
        if T.Allowed(entry.t, sAfter, observed) then
            local cap = math.min(entry.t.maxRep or math.huge, T.CapOf(entry.t, observed) or math.huge)
            list[#list + 1] = { t = entry.t, rep = entry.rep, cap = cap < math.huge and cap or nil,
                room = cap < math.huge and cap - number(sAfter) or nil }
        end
    end
    return list
end

function T.Gives(option, short)
    short = math.max(0, number(short) or 0)
    if option.room and option.room < short then return option.room, true end
    return short, false
end

function T.Need(option, short, left, itemID)
    for _, item in ipairs(option.t.items) do
        if item[1] == itemID then
            local gives, capped = T.Gives(option, short)
            return math.max(0, math.ceil(gives / option.rep) * item[2] - (number(left and left[itemID]) or 0)), capped
        end
    end
end

function T.ItemIDs(turnIns)
    local ids = {}
    for _, t in ipairs(turnIns or {}) do
        for _, item in ipairs(t.items) do ids[item[1]] = true end
    end
    return ids
end
