addon("Core/Waypoints.lua")
local Wp = ns.Waypoints
local setting = "auto"
ns.GetSettings = function() return { provider = setting } end
ns.UI = { Defer = function(_, fn) fn() end }

local saved = {}
for _, k in ipairs({ "C_Timer", "debugprofilestop" }) do saved[k] = { rawget(_G, k) } end
local timers, clock = {}, 0
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function Frames()
    local n = 0
    while #timers > 0 and n < 200 do
        n = n + 1
        table.remove(timers, 1)()
    end
    return n
end

local marked, up = {}, { a = true, b = true }
local function Spec(key, order)
    return { key = key, label = key, order = order, caps = { marks = true, arrow = true },
        available = function() return up[key] end, show = function() end, remove = function() end, valid = function() end,
        clearArrow = function() end, arrowEmpty = function() return true end, setArrow = function() end, clearAll = function() end,
        exists = function(t) return marked[key .. t.title] ~= nil end,
        mark = function(t) clock = clock + 1; marked[key .. t.title] = true; return t.title end }
end
Wp.Register(Spec("a", 1))
Wp.Register(Spec("b", 2))
local function Count(key)
    local n = 0
    for k in pairs(marked) do if k:sub(1, #key) == key then n = n + 1 end end
    return n
end
local function Targets(n, from)
    local list = {}
    for i = 1, n do list[i] = { mapID = 1, x = i / 100, y = 0.5, title = "T" .. ((from or 0) + i) } end
    return list
end

_G.debugprofilestop = function() return clock end
local done = 0
Wp.AddAll(Targets(40), "KLH_Test", function() done = done + 1 end)
local first = Count("a")
ok(first > 0 and first < 40, "Mark all places only the marks that fit in its frame: " .. first)
local frames = Frames()
ok(frames >= 5, "and the rest over the next frames: " .. frames)
eq(Count("a"), 40, "every target is marked")
eq(done, 1, "the caller hears once when the marks are all there")

done = 0
Wp.AddAll(Targets(3, 100), "KLH_Test", function() done = done + 1 end)
eq(Count("a"), 43, "a short list fits in its frame")
Frames()
eq(done, 0, "and needs no callback, as before")

Wp.AddAll(Targets(40, 200), "KLH_Test")
Wp.AddAll(Targets(40, 200), "KLH_Test")
Frames()
eq(Count("a"), 83, "a second Mark all while one runs marks each target once")

Wp.AddAll(Targets(40, 300), "KLH_Test")
local before = Count("a")
up.a = false
Frames()
eq(Count("a"), before, "a provider change stops the marks of the old provider")
eq(Count("b"), 0, "and does not move them to the new one")
up.a = true

local legs = {}
for i = 1, 30 do legs[i] = i end
local seen, ends = {}, {}
local now = Wp.Spread("KLH_TestSpread", legs, function(i) clock = clock + 1; seen[#seen + 1] = i; return 2 end,
    function(inline) ends[#ends + 1] = inline end)
ok(now > 0 and now < 60 and now == #seen * 2, "Spread returns what ran in this frame: " .. now)
Frames()
eq(#seen, 30, "Spread runs every item")
eq(ends[1], false, "and says when it ended in a later frame")
seen = {}
Wp.Spread("KLH_TestSpread", legs, function(i) clock = clock + 1; seen[#seen + 1] = i end)
Wp.Spread("KLH_TestSpread", { 99 }, function(i) seen[#seen + 1] = i end)
Frames()
eq(seen[#seen], 99, "a new Spread on the same key replaces the running one")
ok(#seen < 31, "which stops: " .. #seen)

local heard, sinkOf = 0, nil
local watched = Spec("c", 0)
watched.watch = function(sink) sinkOf = sink end
local mark = watched.mark
watched.mark = function(t) local h = mark(t); sinkOf.added(h); return h end
up.c = true
Wp.Register(watched)
Wp.OnChanged("spreadTest", function() heard = heard + 1 end)
Frames()
heard = 0
Wp.AddAll(Targets(40, 400), "KLH_Test")
eq(Frames() >= 5 and Count("c"), 40, "a watched provider gets every mark over several frames")
eq(heard, 1, "OnChanged owners hear a spread Mark all once, at the end")
heard = 0
Wp.AddAll(Targets(2, 500), "KLH_Test")
Frames()
eq(heard, 1, "and a short one once too")
heard = 0
sinkOf.removed("T401")
Frames()
eq(heard, 1, "a change outside a spread is heard as before")

local doneA, doneB, start = 0, 0, Count("c")
Wp.AddAll(Targets(30, 600), "KLH_Test_A", function() doneA = doneA + 1 end)
Wp.AddAll(Targets(30, 700), "KLH_Test_B", function() doneB = doneB + 1 end)
Frames()
eq(Count("c") - start, 60, "two Mark alls under their own keys both mark every target")
eq(doneA + doneB, 2, "and both callers hear when theirs are there")

do
    local lock = rawget(_G, "InCombatLockdown")
    local fighting, waiting = false, {}
    _G.InCombatLockdown = function() return fighting end
    ns.UI.Defer = function(_, fn) if fighting then waiting[#waiting + 1] = fn else fn() end end
    start = Count("c")
    Wp.AddAll(Targets(40, 800), "KLH_Test")
    ok(Count("c") - start < 40, "a long spread is still running: " .. (Count("c") - start))
    fighting = true
    Frames()
    local stalled = Count("c")
    ok(stalled - start < 40 and #waiting == 1, "a spread waits out combat")
    heard = 0
    sinkOf.removed("T801")
    Frames()
    eq(Count("c"), stalled, "and adds nothing while it waits")
    eq(heard, 1, "and a mark removed by hand in combat is heard at once")
    fighting = false
    heard = 0
    for _, fn in ipairs(waiting) do fn() end
    Frames()
    eq(Count("c") - start, 40, "the spread ends after combat")
    eq(heard, 1, "and its marks are heard once")
    ns.UI.Defer = function(_, fn) fn() end
    _G.InCombatLockdown = lock
end

for k, v in pairs(saved) do _G[k] = v[1] end

do
    local combat, held = true, {}
    local lock, defer = _G.InCombatLockdown, ns.UI.Defer
    _G.InCombatLockdown = function() return combat end
    ns.UI.Defer = function(_, fn) held[#held + 1] = fn end
    local combatMarks = {}
    local n = Wp.Spread("KLH_TestCombat", { 1, 2, 3 }, function(i) combatMarks[#combatMarks + 1] = i; return 1 end)
    eq(n, 1, "in combat the first item is still done at once"); eq(#combatMarks, 1)
    combat = false
    for _, fn in ipairs(held) do fn() end
    Frames()
    eq(#combatMarks, 3, "and the rest once combat ends")
    _G.InCombatLockdown, ns.UI.Defer = lock, defer
end
