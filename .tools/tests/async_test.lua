addon("Core/Async.lua")
local A = ns.Async

local queue, caught, now, reads = {}, {}, 0, 0
_G.C_Timer = { After = function(_, fn) queue[#queue + 1] = fn end }
_G.geterrorhandler = function() return function(e) caught[#caught + 1] = e end end
_G.debugprofilestop = nil

local function Flush()
    local steps = 0
    while queue[1] do
        table.remove(queue, 1)()
        steps = steps + 1
    end
    return steps
end

local function Clock()
    _G.debugprofilestop = function() reads = reads + 1; return now end
end

eq(A.BUDGET, 4, "a slice runs about 4 ms")
A.Yield()
ok(true, "Yield outside a job returns")

local result
A.Run("plain", function()
    for _ = 1, 1000 do A.Yield() end
    return "built"
end, function(good, value) result = { good, value } end)
eq(result and result[2], "built", "without a clock a job finishes in its first slice")
eq(result[1], true); eq(#queue, 0, "and queues no next slice"); eq(A.Running("plain"), false)

Clock()
local done
A.Run("budget", function()
    for _ = 1, 100 do
        now = now + 1
        A.Yield()
    end
    return 100
end, function(good, value) done = { good, value } end)
eq(done, nil, "a job over budget yields"); eq(A.Running("budget"), true); eq(#queue, 1, "and queues its next slice")
eq(reads, 2, "the clock is read at the slice start and after 32 Yield calls")
local slices = 1 + Flush()
eq(slices, 4, "100 ms of work in 1 ms steps ends at every 32nd Yield call")
eq(done and done[2], 100, "onDone gets the result"); eq(A.Running("budget"), false)

done = nil
A.Run("cheap", function()
    for _ = 1, 100 do
        now = now + 0.01
        A.Yield()
    end
    return true
end, function(good) done = good end)
eq(done, true, "a job under budget finishes in one slice"); eq(#queue, 0)

local stalled = coroutine.wrap(function()
    now = now + 100
    for _ = 1, 64 do A.Yield() end
    return "ran through"
end)
eq(stalled(), "ran through", "Yield in a coroutine the runner is not resuming never yields")

local function Slow(tag, log)
    return function()
        now = now + 10
        for _ = 1, A.CHECK_EVERY do A.Yield() end
        log[#log + 1] = tag
        return tag
    end
end

local err
A.Run("fail", function()
    now = now + 10
    for _ = 1, A.CHECK_EVERY do A.Yield() end
    error("broken", 0)
end, function(good, value) err = { good, value } end)
eq(err, nil, "the failing job has yielded once")
Flush()
eq(err and err[1], false, "onDone is told about the error"); eq(err[2], "broken")
eq(caught[#caught], "broken", "and the error goes to the error handler"); eq(A.Running("fail"), false)

local log, told = {}, {}
A.Run("again", Slow("first", log), function(_, v) told[#told + 1] = v end)
A.Run("again", Slow("second", log), function(_, v) told[#told + 1] = "second:" .. v end)
A.Run("again", Slow("third", log), function(_, v) told[#told + 1] = "third:" .. v end)
eq(#log, 0, "starting a running key runs nothing at once")
Flush()
eq(#log, 2, "the key runs once more after the current job"); eq(log[1], "first"); eq(log[2], "third", "with the latest arguments")
eq(told[1], "third:third", "the outdated first result is not handed out"); eq(#told, 1)

log, told = {}, {}
local function Keep() A.Run("steady", Slow("next", log), function(_, v) told[#told + 1] = v end) end
A.Run("steady", Slow("one", log), function(_, v) told[#told + 1] = v end)
Keep()
for _ = 1, 3 do
    table.remove(queue, 1)()
    Keep()
end
ok(#told >= 1, "steady reruns still hand out a result: " .. #told)
Flush()

local nils = { A.Try(function() return 1, nil, nil end) }
eq(select("#", A.Try(function() return 1, nil, nil end)), 4, "Try keeps trailing nil results")
eq(nils[2], 1)

local inCombat = true
local deferred = {}
_G.InCombatLockdown = function() return inCombat end
ns.UI = { Defer = function(key, fn) deferred[#deferred + 1] = { key, fn } end }
local fought
A.Run("combat", function()
    for _ = 1, 64 do now = now + 1; A.Yield() end
    return "after"
end, function(_, v) fought = v end)
eq(#queue, 0, "in combat the next slice is not queued for the next frame")
eq(#deferred, 1, "it waits for the end of combat"); eq(deferred[1][1], "KLH_Async_combat")
inCombat = false
deferred[1][2]()
Flush()
eq(fought, "after", "and finishes afterwards")
_G.InCombatLockdown, ns.UI = nil, nil

local checks = 0
_G.debugprofilestop = function() checks = checks + 1; return now end
A.Run("check", function()
    checks = 0
    for _ = 1, 3 do A.Yield(true) end
    return checks
end, function(_, v) told.check = v end)
eq(told.check, 3, "Yield(true) reads the clock every call")

log, told = {}, {}
A.Run("cancel", Slow("cancelled", log), function() told[#told + 1] = true end)
eq(A.Running("cancel"), true)
A.Cancel("cancel")
eq(A.Running("cancel"), false, "a cancelled job is not running")
Flush()
eq(#log, 0, "a cancelled job never resumes"); eq(#told, 0, "and its onDone is not called")
A.Run("cancel", function() return "fresh" end, function(_, v) told[#told + 1] = v end)
eq(told[1], "fresh", "the key starts again after a cancel")

local inner
A.Run("outer", function()
    A.Run("inner", function() for _ = 1, 64 do now = now + 1; A.Yield() end return "inner" end, function(_, v) inner = v end)
    return "outer"
end)
eq(inner, nil, "a job started inside another runs under its own key")
Flush()
eq(inner, "inner")

local before = #caught
A.Run("loud", function() return 1 end, function() error("onDone broke", 0) end)
eq(caught[#caught], "onDone broke", "an onDone error is reported"); eq(#caught, before + 1); eq(A.Running("loud"), false)

local good, a, b = A.Try(function(x) return x, "two" end, "one")
ok(good and a == "one" and b == "two", "Try outside a job calls straight through")
good, a = A.Try(function() error("bad", 0) end)
ok(not good and a == "bad", "Try returns an error instead of raising")

local tried
A.Run("try", function()
    local fine, value = A.Try(function()
        for _ = 1, 100 do now = now + 1; A.Yield() end
        error("late", 0)
    end)
    tried = { fine, value }
    return "kept going"
end, function(_, v) done = v end)
eq(tried, nil, "Yield inside Try pauses the job")
ok(Flush() > 1, "over several slices")
ok(tried and tried[1] == false and tried[2] == "late", "the error comes back to the job")
eq(done, "kept going", "and the job finishes")

do
    eq(A.Left(), A.BUDGET, "without GetTime every slice gets the full budget")
    local frame = 1
    _G.GetTime = function() return frame end
    _G.debugprofilestop = function() return now end
    local counts = { first = 0, second = 0 }
    local function Steps(key)
        return function()
            for _ = 1, 1000 do
                now = now + 0.1
                counts[key] = counts[key] + 1
                A.Yield(true)
            end
        end
    end
    A.Run("first", Steps("first"))
    eq(counts.first, 40, "a job alone has the frame's whole budget")
    A.Run("second", Steps("second"))
    eq(counts.second, 20, "a second job in a spent frame still gets its fair share, not just one step")
    frame = 2
    table.remove(queue, 1)()
    eq(counts.first, 60, "next frame the first keeps a share for the second, which has not run yet")
    table.remove(queue, 1)()
    eq(counts.second, 40, "and the second gets the rest: two jobs, one budget")
    A.Cancel("first"); A.Cancel("second")
    queue = {}
    _G.GetTime = nil
end

do
    _G.debugprofilestop = function() return now end
    local caught0, innerDone = #caught, nil
    A.Run("outerDone", function()
        A.Run("innerDone", function() return "quick" end, function()
            now = now + 10
            A.Yield(true)
            innerDone = true
        end)
        return "outer"
    end)
    Flush()
    ok(innerDone, "a nested job's onDone runs outside the enclosing job, so Yield there does nothing")
    eq(#caught, caught0, "and nothing yields across its pcall")

    local plain
    A.Run("plainTry", function()
        local co = coroutine.create(function()
            return A.Try(function()
                now = now + 10
                A.Yield(true)
                return "through"
            end)
        end)
        plain = { coroutine.resume(co) }
    end)
    Flush()
    ok(plain[1] and plain[2] == true and plain[3] == "through", "Try in a coroutine that is not the job behaves like pcall")
end

do
    local frame = 10
    _G.GetTime = function() return frame end
    _G.debugprofilestop = function() return now end
    local childSteps = 0
    A.Run("parent", function()
        now = now + 3
        A.Run("child", function()
            for _ = 1, 1000 do now = now + 0.1; childSteps = childSteps + 1; A.Yield() end
        end)
    end)
    eq(childSteps, 32, "a job started inside another gets only what the parent left this frame")
    A.Cancel("child"); queue = {}

    frame = 11
    A.Run("parent2", function()
        now = now + 1
        A.Run("child2", function() now = now + 1 end)
    end)
    eq(A.Left(), 2, "nested time is charged once")

    frame = 20
    local heavy = 0
    A.Run("heavy", function()
        for _ = 1, 1000 do now = now + 0.1; heavy = heavy + 1; A.Yield(true) end
    end)
    eq(heavy, 40)
    eq(A.Left("scan"), 2, "a consumer outside the jobs gets a fair share of a spent frame")
    A.Spend(2, "scan")
    frame = 20.02
    table.remove(queue, 1)()
    eq(heavy, 60, "and the job leaves it that share next frame")
    eq(A.Left("scan"), 2)
    A.Spend(2, "scan")
    frame = 21
    table.remove(queue, 1)()
    eq(heavy, 100, "a consumer silent for longer than Async.STALE stops counting")
    A.Spend(0, "scan")
    frame = 21.02
    A.Release("scan")
    table.remove(queue, 1)()
    eq(heavy, 140, "a released consumer stops counting at once")
    A.Cancel("heavy"); queue = {}

    frame = 22
    A.Run("short", function() now = now + 3 end)
    eq(A.Left("late"), 2, "a job that ran and ended this frame still takes its share from a later consumer")
    A.Release("late")
    _G.GetTime = nil
end

do
    local fighting, waits, ran = true, {}, 0
    _G.InCombatLockdown = function() return fighting end
    ns.UI = { Defer = function(key, fn) waits[#waits + 1] = { key, fn } end }
    A.Run("combatStart", function() ran = ran + 1 end)
    eq(ran, 0, "in combat even the first slice waits")
    ok(A.Running("combatStart")); eq(waits[1] and waits[1][1], "KLH_Async_combatStart")
    fighting = false
    waits[1][2]()
    eq(ran, 1, "and runs when combat ends"); eq(A.Running("combatStart"), false)
    _G.InCombatLockdown, ns.UI = nil, nil
end
