local _, ns = ...

local T = {}
ns.RepTrackerTurnIns = T

local number = ns.Plain.Number

local function tableItems(entry)
    local items = {}
    for key in pairs(entry) do
        if type(key) == "number" then items[#items + 1] = key end
    end
    return items
end

local function itemsOf(quest, entry, learnedFor)
    local ids = {}
    for _, itemID in ipairs((entry and entry.items == true) and tableItems(entry) or quest.items or {}) do ids[#ids + 1] = itemID end
    for _, extra in ipairs(ns.QuestItemCounts.ExtraOf(entry)) do ids[#ids + 1] = extra.id end
    local items, seen, unknown = {}, {}, false
    for _, itemID in ipairs(ids) do
        if not seen[itemID] then
            seen[itemID] = true
            local count = ns.QuestItemCounts.Pick(learnedFor, entry, itemID)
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
    local rep = ns.Reputation.WithBonus(number(entry and entry.rep) or quest.rep)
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
        if rep and rep > 0 then return ns.Reputation.Rescale(rep, number(seen.bonus)) end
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

local function allocate(list, looted, whole)
    local left, value, per = {}, 0, {}
    for itemID, count in pairs(looted or {}) do left[itemID] = number(count) or 0 end
    for i, entry in ipairs(list) do
        local n = math.huge
        for _, item in ipairs(entry.t.items) do n = math.min(n, (left[item[1]] or 0) / item[2]) end
        if whole then n = math.floor(n) end
        per[i] = 0
        if n > 0 and n < math.huge then
            per[i] = n * entry.rep
            value = value + per[i]
            for _, item in ipairs(entry.t.items) do left[item[1]] = left[item[1]] - n * item[2] end
        end
    end
    return value, per
end

function T.LootValue(turnIns, looted, observed)
    return (allocate(ranked(turnIns, observed), looted, true))
end

local function openAt(list, s, observed)
    local open = {}
    for _, entry in ipairs(list) do
        if T.Allowed(entry.t, s, observed) then open[#open + 1] = entry end
    end
    return open
end

function T.DropValue(turnIns, looted, s, observed)
    s = number(s)
    if not s then return 0 end
    return (allocate(openAt(ranked(turnIns, observed), s, observed), looted, false))
end

local function capOf(t, observed)
    local CAP = ns.Reputation.CAP
    return math.min(t.maxRep or CAP, T.CapOf(t, observed) or CAP, CAP)
end

function T.DropTime(turnIns, looted, seconds, s, target, observed)
    seconds, s, target = number(seconds), number(s), number(target)
    if not seconds or seconds <= 0 or not s or not target then return end
    local list, time = ranked(turnIns, observed), 0
    while s < target do
        local open = openAt(list, s, observed)
        local value, per = allocate(open, looted, false)
        if value <= 0 then return nil, s end
        local stop = target
        for i, entry in ipairs(open) do
            if per[i] > 0 then stop = math.min(stop, capOf(entry.t, observed)) end
        end
        for _, entry in ipairs(list) do
            local minRep = entry.t.minRep
            if minRep and minRep > s then stop = math.min(stop, minRep) end
        end
        time = time + (stop - s) * seconds / value
        s = stop
    end
    return time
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
