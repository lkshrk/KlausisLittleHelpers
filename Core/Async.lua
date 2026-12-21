local _, ns = ...

local Async = {}
ns.Async = Async

Async.BUDGET = 4
Async.CHECK_EVERY = 32
Async.STALE = 0.5

local consumers = {}
local ANON = {}

local jobs = {}
local current, sliceStart, sliceBudget, calls = nil, nil, Async.BUDGET, 0
local frameAt, frameSpent, rootStart, frameUsers = nil, 0, nil, {}

local function Clock()
    local clock = _G.debugprofilestop
    if type(clock) == "function" then return clock() end
end

-- GetTime is fixed within a frame; without it every slice gets the full budget.
local function Shared()
    local get = _G.GetTime
    if type(get) ~= "function" then return false end
    local at = get()
    if at ~= frameAt then frameAt, frameSpent, frameUsers = at, 0, {} end
    return true
end

local function Others(me)
    local seen, n, pending = {}, 0, 0
    local function Count(name, waiting)
        if name == me or seen[name] then return end
        seen[name], n = true, n + 1
        if waiting and frameUsers[name] == nil then pending = pending + 1 end
    end
    for key, job in pairs(jobs) do
        if not job.held then Count(key, true) end
    end
    for name, at in pairs(consumers) do
        if frameAt - at > Async.STALE then consumers[name] = nil else Count(name, true) end
    end
    for name in pairs(frameUsers) do Count(name, false) end
    return n, pending
end

-- What `me` (a job key or a named consumer) may spend now: the rest of the frame less the shares of consumers still to run, never less than its own fair share.
function Async.Left(me)
    if not Shared() then return Async.BUDGET end
    if me == nil then me = ANON end
    if me ~= ANON and jobs[me] == nil and consumers[me] == nil then consumers[me] = frameAt end
    local used, now = frameSpent, rootStart and Clock()
    if now then used = used + now - rootStart end
    local others, pending = Others(me)
    local share = Async.BUDGET / (others + 1)
    return math.max(Async.BUDGET - used - share * pending, share - (frameUsers[me] or 0), 0)
end

local function Charge(ms, who)
    if type(ms) ~= "number" or ms < 0 then ms = 0 end
    frameSpent = frameSpent + ms
    frameUsers[who] = (frameUsers[who] or 0) + ms
end

function Async.Spend(ms, me)
    if not Shared() then return end
    if me ~= nil then consumers[me] = frameAt end
    Charge(ms, me == nil and ANON or me)
end

function Async.Release(me)
    consumers[me] = nil
end

local function Report(err)
    local handler = _G.geterrorhandler and _G.geterrorhandler()
    if handler then handler(err) end
end

-- check reads the clock now; for loops whose every step may be slow.
function Async.Yield(check)
    if not current or coroutine.running() ~= current then return end
    calls = calls + 1
    if not check and calls < Async.CHECK_EVERY then return end
    calls = 0
    local now = Clock()
    if now and sliceStart and now - sliceStart >= sliceBudget then coroutine.yield() end
end

local function Pack(...)
    return { n = select("#", ...), ... }
end

-- Calls fn like pcall; fn must not call coroutine.yield itself, but its Yield calls still pause the surrounding job.
function Async.Try(fn, ...)
    local outer = current
    local co = coroutine.create(fn)
    local function Resume(...)
        current = outer and coroutine.running() == outer and co or nil
        local result = Pack(coroutine.resume(co, ...))
        current = outer
        return result
    end
    local result = Resume(...)
    while result[1] and coroutine.status(co) ~= "dead" do
        coroutine.yield()
        result = Resume()
    end
    if not result[1] then return false, result[2] end
    return true, unpack(result, 2, result.n)
end

local Step

local function Finish(key, job, ok, value)
    jobs[key] = nil
    if not ok then Report(value) end
    local skip = ok and job.again ~= nil and not job.skipped
    if job.onDone and not skip then
        local saved = current
        current = nil
        local good, err = pcall(job.onDone, ok, value)
        current = saved
        if not good then Report(err) end
    end
    local again = job.again
    if again then
        Async.Run(key, again.fn, again.onDone)
        -- At most one result in a row is dropped, so steady reruns still draw.
        if jobs[key] then jobs[key].skipped = skip end
    end
end

local function InCombat()
    return _G.InCombatLockdown and _G.InCombatLockdown() and ns.UI and ns.UI.Defer and true or false
end

local function Later(key, job)
    local function Next() Step(key, job) end
    if InCombat() then
        job.held = true
        ns.UI.Defer("KLH_Async_" .. key, Next)
    else
        C_Timer.After(0, Next)
    end
end

Step = function(key, job)
    if jobs[key] ~= job then return end
    job.held = nil
    local prev, prevStart, prevBudget, prevCalls = current, sliceStart, sliceBudget, calls
    local root = rootStart == nil
    local start = Clock()
    local budget = Async.BUDGET
    if not root and start and prevStart then
        budget = math.max(prevBudget - (start - prevStart), 0)
    elseif root then
        budget = Async.Left(key)
    end
    if root then rootStart = start end
    current, sliceStart, sliceBudget, calls = job.co, start, budget, 0
    local ok, value = coroutine.resume(job.co)
    current, sliceStart, sliceBudget, calls = prev, prevStart, prevBudget, prevCalls
    if root then rootStart = nil end
    if Shared() then Charge(root and start and Clock() - start or 0, key) end
    if jobs[key] ~= job then return end
    if ok and coroutine.status(job.co) ~= "dead" then return Later(key, job) end
    Finish(key, job, ok, value)
end

function Async.Run(key, fn, onDone)
    local job = jobs[key]
    if job then
        job.again = { fn = fn, onDone = onDone }
        return
    end
    job = { co = coroutine.create(fn), onDone = onDone }
    jobs[key] = job
    if InCombat() then return Later(key, job) end
    Step(key, job)
end

function Async.Running(key)
    return jobs[key] ~= nil
end

function Async.Waiting(key)
    local job = jobs[key]
    return job ~= nil and job.held == true
end

function Async.Cancel(key)
    jobs[key] = nil
end
