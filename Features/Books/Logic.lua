local _, ns = ...

local L = {}
ns.BooksLogic = L

local function bookData()
    return ns.Data and ns.Data.Books or { zones = {}, continents = {}, milestones = {}, list = {} }
end

local function isTrue(t, key)
    return t ~= nil and t[key] == true
end

function L.State(book, facts)
    if book.notLive then return "notLive" end
    if isTrue(facts.completed, book.quest) then return "done" end
    if isTrue(facts.inLog, book.quest) then return "inLog" end
    if facts.items and (facts.items[book.item] or 0) > 0 then return "inBags" end
    return "missing"
end

function L.States(books, facts)
    local states = {}
    for _, book in ipairs(books) do states[book.quest] = L.State(book, facts) end
    return states
end

function L.Progress(books, states, facts)
    local p = { total = 0, handedIn = 0, found = 0, remaining = 0, toHandIn = 0 }
    for _, book in ipairs(books) do
        local state = states[book.quest]
        if state ~= "notLive" then
            p.total = p.total + 1
            if state == "done" then
                p.handedIn = p.handedIn + 1
            elseif state == "inLog" then
                p.found = p.found + 1
                if isTrue(facts.complete, book.quest) then p.toHandIn = p.toHandIn + 1 end
            elseif state == "inBags" then
                p.found = p.found + 1
            else
                p.remaining = p.remaining + 1
            end
        end
    end
    for _, m in ipairs(bookData().milestones) do
        if not isTrue(facts.completed, m.quest) then
            p.next = {
                books = m.books,
                quest = m.quest,
                name = m.name,
                need = math.max(0, m.books - p.handedIn),
                ready = p.handedIn >= m.books,
            }
            if m.level and m.level > (facts.level or 0) then p.next.level = m.level end
            break
        end
    end
    return p
end

local function continentOf(book, zones)
    local spot = book.spots[1]
    local zone = spot and zones[spot.mapID]
    return zone and zone.continent
end

local function zoneName(book, zones)
    local spot = book.spots[1]
    local zone = spot and zones[spot.mapID]
    return zone and zone.name or ""
end

local function rowLess(zones)
    return function(a, b)
        local an, bn = a.notLive and 1 or 0, b.notLive and 1 or 0
        if an ~= bn then return an < bn end
        local az, bz = zoneName(a, zones), zoneName(b, zones)
        if az ~= bz then return az < bz end
        return a.name < b.name
    end
end

function L.Groups(books, states, opts)
    opts = opts or {}
    local data = bookData()
    local zones = opts.zones or data.zones
    local groups, byId = {}, {}
    for id, name in pairs(opts.continents or data.continents) do
        local g = { id = id, name = name, shown = 0, total = 0, done = 0, collapsed = isTrue(opts.collapsed, id), rows = {} }
        groups[#groups + 1] = g
        byId[id] = g
    end
    table.sort(groups, function(a, b)
        local ap, bp = a.id == opts.continent and 0 or 1, b.id == opts.continent and 0 or 1
        if ap ~= bp then return ap < bp end
        return a.name < b.name
    end)
    local other = { id = "other", name = "Other zones", shown = 0, total = 0, done = 0, collapsed = isTrue(opts.collapsed, "other"), rows = {} }
    for _, book in ipairs(books) do
        local g = byId[continentOf(book, zones)] or other
        local state = states[book.quest]
        if state ~= "notLive" then
            g.total = g.total + 1
            if state == "done" then g.done = g.done + 1 end
        end
        if not (opts.hideDone and state == "done") then g.rows[#g.rows + 1] = book end
    end
    if other.total > 0 or #other.rows > 0 then groups[#groups + 1] = other end
    local less = rowLess(zones)
    for _, g in ipairs(groups) do
        table.sort(g.rows, less)
        for _, book in ipairs(g.rows) do
            if not book.notLive then g.shown = g.shown + 1 end
        end
    end
    return groups
end

local function known(fn, mapID)
    return fn == nil or fn(mapID)
end

function L.MarkTargets(books, states, knownMap)
    local targets, seen, unlocated = {}, {}, 0
    local function add(quest, mapID, x, y, title)
        local key = string.format("%d:%.4f:%.4f", mapID, x, y)
        local t = seen[key]
        if t then
            if t.quests[#t.quests] ~= quest then t.quests[#t.quests + 1] = quest end
            return
        end
        t = { mapID = mapID, x = x, y = y, title = title, quests = { quest } }
        seen[key] = t
        targets[#targets + 1] = t
    end
    for _, book in ipairs(books) do
        if states[book.quest] == "missing" then
            local located = false
            for _, spot in ipairs(book.spots) do
                if known(knownMap, spot.mapID) then
                    located = true
                    add(book.quest, spot.mapID, spot.x, spot.y, spot.maybe and (book.name .. " (reported)") or book.name)
                end
            end
            local path = book.path
            if path and known(knownMap, path.mapID) then
                located = true
                add(book.quest, path.mapID, path.x, path.y, book.name .. " (" .. path.name .. ")")
            end
            if not located then unlocated = unlocated + 1 end
        end
    end
    return targets, unlocated
end

function L.RouteStops(books, states, scope, continent, zones, knownMap)
    local stops, unknown = {}, 0
    if scope == "here" and continent == nil then return stops, unknown end
    for _, book in ipairs(books) do
        if states[book.quest] == "missing" then
            local spot
            for _, s in ipairs(book.spots) do
                if not s.maybe and known(knownMap, s.mapID) then
                    spot = s
                    break
                end
            end
            local ref = spot or book.spots[1]
            local z = ref and zones[ref.mapID]
            if scope ~= "here" or (z and z.continent == continent) then
                if spot then
                    stops[#stops + 1] = {
                        mapID = spot.mapID, x = spot.x, y = spot.y,
                        name = book.name, zone = z and z.name, hint = book.hint,
                        quests = { book.name }, questIds = { book.quest },
                    }
                else
                    unknown = unknown + 1
                end
            end
        end
    end
    return stops, unknown
end

function L.NewlyFound(before, after)
    local found = {}
    if not before then return found end
    for quest, state in pairs(after) do
        if before[quest] == "missing" and (state == "inBags" or state == "inLog") then
            found[#found + 1] = quest
        end
    end
    table.sort(found)
    return found
end
