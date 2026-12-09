addon("Features/Books/Data/Books.lua")
addon("Features/Books/Logic.lua")
local B = ns.Data.Books
local L = ns.BooksLogic

local function byQuest(q)
    for _, b in ipairs(B.list) do if b.quest == q then return b end end
end
local function facts(t)
    t = t or {}
    return { completed = t.completed or {}, inLog = t.inLog or {}, complete = t.complete or {},
        items = t.items or {}, continent = t.continent, level = t.level or 60 }
end

local rumi, dreamers = byQuest(79093), byQuest(78143)
local dead = byQuest(79953)

eq(L.State(rumi, facts({ completed = { [79093] = true }, items = { [rumi.item] = 1 } })), "done", "done beats bags")
eq(L.State(rumi, facts({ inLog = { [79093] = true }, items = { [rumi.item] = 1 } })), "inLog", "inLog beats bags")
eq(L.State(rumi, facts({ items = { [rumi.item] = 1 } })), "inBags", "bags")
eq(L.State(rumi, facts()), "missing", "missing")
eq(L.State(dead, facts({ completed = { [79953] = true } })), "notLive", "notLive wins")

local before = L.States(B.list, facts({ items = { [rumi.item] = 1 } }))
local after = L.States(B.list, facts({ items = { [rumi.item] = 0 } }))
eq(before[79093], "inBags", "before delete")
eq(after[79093], "missing", "deleted item is missing again")
eq(#L.NewlyFound(after, before), 1, "newly found one")
eq(L.NewlyFound(after, before)[1], 79093, "newly found rumi")
eq(#L.NewlyFound(before, after), 0, "lost is not found")
local inLogStates = L.States(B.list, facts({ inLog = { [79093] = true } }))
eq(L.NewlyFound(after, inLogStates)[1], 79093, "newly found in log")
eq(#L.NewlyFound(inLogStates, before), 0, "inLog to inBags is not new")

local function doneFacts(n, extra)
    local c = {}
    local i = 0
    for _, b in ipairs(B.list) do
        if not b.notLive and i < n then c[b.quest] = true; i = i + 1 end
    end
    for q in pairs(extra or {}) do c[q] = true end
    return facts({ completed = c })
end

local f = doneFacts(4)
local p = L.Progress(B.list, L.States(B.list, f), f)
eq(p.total, 38, "total live"); eq(p.handedIn, 4, "handedIn"); eq(p.remaining, 34, "remaining")
eq(p.next.books, 10, "next books"); eq(p.next.need, 6, "need"); eq(p.next.ready, false, "not ready")
eq(p.next.quest, 78150, "next quest"); eq(p.next.name, "Friend of the Library", "next name")
eq(p.next.level, nil, "no level")

f = doneFacts(10)
p = L.Progress(B.list, L.States(B.list, f), f)
eq(p.next.need, 0, "need 0"); eq(p.next.ready, true, "ready at 10")

f = doneFacts(10, { [78150] = true })
p = L.Progress(B.list, L.States(B.list, f), f)
eq(p.next.books, 20, "next 20"); eq(p.next.ready, false, "20 not ready")

f = doneFacts(25, { [78150] = true, [79536] = true })
f.level = 30
p = L.Progress(B.list, L.States(B.list, f), f)
eq(p.next.books, 25, "next 25"); eq(p.next.level, 35, "level gate")
f.level = 35
p = L.Progress(B.list, L.States(B.list, f), f)
eq(p.next.level, nil, "level met")

f = doneFacts(0, { [78150] = true, [79536] = true, [82208] = true, [84394] = true })
p = L.Progress(B.list, L.States(B.list, f), f)
eq(p.next, nil, "all milestones done")

f = facts({ inLog = { [79093] = true, [79092] = true }, complete = { [79093] = true },
    items = { [byQuest(79094).item] = 2 } })
p = L.Progress(B.list, L.States(B.list, f), f)
eq(p.found, 3, "found"); eq(p.toHandIn, 1, "toHandIn"); eq(p.remaining, 35, "remaining with found")

local states = L.States(B.list, facts())
local g = L.Groups(B.list, states, { continent = 1414 })
eq(g[1].id, 1414, "Kalimdor first"); eq(g[2].id, 1415, "Eastern Kingdoms second")
g = L.Groups(B.list, states, {})
eq(g[1].name, "Eastern Kingdoms", "by name without continent")
eq(g[1].total + g[2].total, 38, "group totals")
eq(g[1].shown + g[2].shown, 38, "shown counts live books only")
eq(#g[1].rows + #g[2].rows, 40, "notLive rows still listed")
local lastRows = {}
for _, grp in ipairs(g) do
    local prevZone, prevName
    for _, b in ipairs(grp.rows) do
        if b.notLive then
            lastRows[#lastRows + 1] = b
        else
            ok(#lastRows == 0, "notLive last")
            local zn = B.zones[b.spots[1].mapID].name
            if prevZone == zn then ok(prevName < b.name, "name order") else ok(prevZone == nil or prevZone < zn, "zone order") end
            prevZone, prevName = zn, b.name
        end
    end
    lastRows = {}
end

local doneStates = L.States(B.list, facts({ completed = { [79091] = true, [79092] = true, [79094] = true } }))
local on = L.Groups(B.list, doneStates, { hideDone = true })
local off = L.Groups(B.list, doneStates, { hideDone = false })
local onTotal, offTotal, offDone, onDone = 0, 0, 0, 0
for i = 1, 2 do
    eq(on[i].total, off[i].total, "total unchanged")
    eq(on[i].done, off[i].done, "done unchanged")
    onTotal = onTotal + on[i].shown; offTotal = offTotal + off[i].shown
    onDone = onDone + on[i].done; offDone = offDone + off[i].done
    local live = 0
    for _, b in ipairs(on[i].rows) do if not b.notLive then live = live + 1 end end
    eq(on[i].shown, live, "shown is the live row count")
end
eq(offTotal - onTotal, 3, "hideDone drops done rows"); eq(offDone, 3, "done count")
local col = L.Groups(B.list, doneStates, { continent = 1414, collapsed = { [1414] = true } })
eq(col[1].collapsed, true, "collapsed flag"); eq(col[2].collapsed, false, "other not collapsed")

local missing = L.States(B.list, facts({ completed = { [79094] = true } }))
local targets, unlocated = L.MarkTargets(B.list, missing, nil)
local titles = {}
for _, t in ipairs(targets) do titles[t.title] = t end
ok(titles[rumi.name .. " (reported)"], "maybe spot marked")
ok(titles[dreamers.name .. " (" .. dreamers.path.name .. ")"], "path marked")
ok(not titles[byQuest(79094).name], "found book not marked")
ok(not titles[dead.name], "notLive not marked")
eq(unlocated, 0, "all located")

local fake = {
    { quest = 1, item = 1, name = "A", spots = { { mapID = 1429, x = 0.5, y = 0.5 } } },
    { quest = 2, item = 2, name = "B", spots = { { mapID = 1429, x = 0.5, y = 0.5 } } },
}
local fs = { [1] = "missing", [2] = "missing" }
local shared = L.MarkTargets(fake, fs, nil)
eq(#shared, 1, "deduped")
eq(shared[1].quests[1], 1); eq(shared[1].quests[2], 2, "a shared point names every book at it")
local _, un = L.MarkTargets(B.list, missing, function(m) return m ~= 1432 end)
ok(un >= 1, "unlocated counted")
eq(select(2, L.MarkTargets(fake, fs, function() return false end)), 2, "all unlocated")

local zones = B.zones
local here = L.RouteStops(B.list, missing, "here", 1414, zones)
ok(#here > 0, "kalimdor stops")
for _, s in ipairs(here) do eq(zones[s.mapID].continent, 1414, "only Kalimdor") end
local all, none = L.RouteStops(B.list, missing, "all", nil, zones)
eq(#all, 37, "all minus found"); eq(none, 0, "none unknown")
local rumiStops = 0
for _, s in ipairs(all) do
    if s.questIds[1] == 79093 then rumiStops = rumiStops + 1; eq(s.mapID, 1432, "rumi in Loch Modan"); eq(s.zone, "Loch Modan", "zone name") end
end
eq(rumiStops, 1, "rumi one stop")
eq(#L.RouteStops(B.list, missing, "here", nil, zones), 0, "no continent no stops")
local _, unk = L.RouteStops(B.list, missing, "all", nil, zones, function(m) return m ~= 1432 end)
ok(unk >= 1, "unknown counted")
local first = all[1]
eq(first.quests[1], first.name, "stop quests"); ok(first.questIds[1], "stop quest id")

local function countIn(groups, quest)
    local n = 0
    for _, grp in ipairs(groups) do
        for _, b in ipairs(grp.rows) do if b.quest == quest then n = n + 1 end end
    end
    return n
end
for _, cont in ipairs({ false, 1414 }) do
    local gs = L.Groups(B.list, states, { continent = cont or nil })
    for _, b in ipairs(B.list) do eq(countIn(gs, b.quest), 1, "book in exactly one group " .. b.quest) end
end

local sz = { [10] = { name = "Z1", continent = 7 }, [11] = { name = "Z2", continent = 8 }, [12] = { name = "Z3" } }
local sc = { [7] = "Seven", [8] = "Eight" }
local seeded = {
    { quest = 1, item = 1, name = "A", spots = { { mapID = 10, x = 0.1, y = 0.1 } } },
    { quest = 2, item = 2, name = "B", spots = { { mapID = 11, x = 0.1, y = 0.1 } } },
    { quest = 3, item = 3, name = "C", spots = { { mapID = 12, x = 0.1, y = 0.1 } } },
}
local ss = { [1] = "missing", [2] = "done", [3] = "missing" }
local sg = L.Groups(seeded, ss, { zones = sz, continents = sc, continent = 8 })
eq(sg[1].name, "Eight", "seeded continent first"); eq(sg[2].name, "Seven", "seeded second")
eq(sg[3].name, "Other zones", "no-continent book stays visible"); eq(sg[3].rows[1].quest, 3, "other row")
eq(sg[3].total, 1, "other total"); eq(#sg, 3, "three groups")
eq(#L.Groups({ seeded[1] }, { [1] = "missing" }, { zones = sz, continents = sc }), 2, "no other group when empty")

local pathBook = { quest = 5, item = 5, name = "P", spots = { { mapID = 10, x = 0.1, y = 0.1 } },
    path = { mapID = 11, x = 0.2, y = 0.2, name = "Gate" } }
local pt, pu = L.MarkTargets({ pathBook }, { [5] = "missing" }, function(m) return m == 11 end)
eq(pu, 0, "known path is not unlocated"); eq(pt[1].title, "P (Gate)", "path marked")
local multi = { quest = 7, item = 7, name = "M", spots = { { mapID = 11, x = 0.1, y = 0.1 }, { mapID = 11, x = 0.5, y = 0.5, maybe = true } },
    path = { mapID = 11, x = 0.2, y = 0.2, name = "Gate" } }
local mt = L.MarkTargets({ multi }, { [7] = "missing" }, nil)
eq(#mt, 3, "two spots and a path")
for _, t in ipairs(mt) do eq(t.quests[1], 7, "each target names its book") end

local split = { quest = 6, item = 6, name = "S", spots = { { mapID = 10, x = 0.1, y = 0.1 }, { mapID = 11, x = 0.3, y = 0.3 } } }
local st = L.RouteStops({ split }, { [6] = "missing" }, "here", 7, sz, function(m) return m == 11 end)
eq(#st, 0, "stop continent follows the chosen spot")
st = L.RouteStops({ split }, { [6] = "missing" }, "here", 8, sz, function(m) return m == 11 end)
eq(#st, 1, "chosen spot continent matches")

local bare = { quest = 9, item = 9, name = "Bare", spots = {} }
local bs = { [9] = "missing" }
local bstops, bunk = L.RouteStops({ bare }, bs, "all", nil, sz)
eq(#bstops, 0, "no stop without spots"); eq(bunk, 1, "spotless book counted unknown")
local btargets, bun = L.MarkTargets({ bare }, bs, nil)
eq(#btargets, 0, "no targets without spots"); eq(bun, 1, "spotless book unlocated")
local bg = L.Groups({ bare }, bs, { zones = sz, continents = sc })
eq(bg[#bg].name, "Other zones", "spotless book in Other zones"); eq(bg[#bg].rows[1].quest, 9, "spotless row")
