local _, ns = ...

local D = ns.CraftDemand
local L = D.Logic
local Scan = {}
D.Scan = Scan

Scan.STEP = 200
Scan.TIP_SECONDS = 5

local infos, waiting, tips, tried = {}, {}, {}, {}
local serial = 0
local relearn
local listeners = {}

local function Notify(sort)
    for _, fn in pairs(listeners) do
        local ok, problem = pcall(fn, sort)
        if not ok then _G.geterrorhandler()(problem) end
    end
end

function Scan.Later(fn)
    _G.C_Timer.After(0, fn)
end

-- In combat the next slice waits for its end, as an ns.Async job does.
local function Next(key, fn)
    Scan.Later(function()
        if _G.InCombatLockdown and _G.InCombatLockdown() and ns.UI and ns.UI.Defer then return ns.UI.Defer(key, fn) end
        fn()
    end)
end

local function Clock()
    local clock = _G.debugprofilestop
    if type(clock) == "function" then return clock end
end

local SCAN, RELEARN = "KLH_CraftDemandScan", "KLH_CraftDemandRelearn"

local function Charge(clock, began, me)
    if clock and began then ns.Async.Spend(clock() - began, me) end
end

function Scan.OnChange(owner, fn)
    listeners[owner] = fn
end

local function Now()
    return type(_G.time) == "function" and _G.time() or 0
end

local function Reader()
    local reader = D.Tsm.Reader()
    reader.knows, reader.bound = D.Catalog.Known, D.Catalog.Bound
    return reader
end

local function Stored(sort)
    if tried[sort] or not L.IsSort(sort) then return nil end
    tried[sort] = true
    local scans = ns.CharData("craftDemand").scans
    local ok, info = pcall(D.Store.Unpack, type(scans) == "table" and scans[sort] or nil, D.Catalog.Entries(), sort)
    if not (ok and info) then return nil end
    infos[sort] = info
    return info
end

local function Keep(sort, info)
    if info.failed or info.setup then return end
    info.at, info.sig, info.mark = Now(), D.Store.Signature(sort, info.texts, info.matCost), D.Catalog.Mark()
    local char = ns.CharData("craftDemand")
    if type(char.scans) ~= "table" then char.scans = {} end
    char.scans[sort] = D.Store.Pack(info)
end

function Scan.Info(sort)
    return infos[sort] or Stored(sort)
end

function Scan.Outdated(sort, now)
    local info = Scan.Info(sort)
    if not (info and info.complete and info.at) then return nil end
    return D.Store.Outdated(info, now or Now(), D.Store.Signature(sort, D.Tsm.Texts(), D.Tsm.MatCost()), D.Catalog.Mark())
end

function Scan.Passed(sort)
    local info = Scan.Info(sort)
    if not info or info.setup or not info.complete then return nil end
    return info.passed
end

local function Finish(sort)
    local list = waiting[sort]
    waiting[sort] = nil
    for _, fn in ipairs(list or {}) do
        local ok, problem = pcall(fn, infos[sort])
        if not ok then _G.geterrorhandler()(problem) end
    end
end

local function Run(sort, mine)
    local info = infos[sort]
    if mine ~= serial or not info or info.run ~= mine then return end
    local clock = Clock()
    local began = clock and clock()
    local ok, done = pcall(L.Step, info, Scan.STEP, clock, ns.Async.Left(SCAN))
    Charge(clock, began, SCAN)
    if not ok then
        _G.geterrorhandler()(done)
        info.complete, info.failed = true, true
    end
    if info.complete then
        local kept, problem = pcall(Keep, sort, info)
        if not kept then _G.geterrorhandler()(problem) end
    end
    Notify(sort)
    if info.complete then
        ns.Async.Release(SCAN)
        return Finish(sort)
    end
    Next("KLH_CraftDemandScan_" .. sort, function() Run(sort, mine) end)
end

function Scan.Start(sort, onDone, fresh)
    if not L.IsSort(sort) then return nil end
    local info = infos[sort] or (not fresh and Stored(sort)) or nil
    if onDone then
        waiting[sort] = waiting[sort] or {}
        table.insert(waiting[sort], onDone)
    end
    if info and info.complete then
        Finish(sort)
        return info
    end
    if info then return info end
    info = L.Begin(D.Catalog.Entries(), sort, Reader())
    info.run = serial
    infos[sort] = info
    if info.setup then
        info.complete = true
        Notify(sort)
        Finish(sort)
        return info
    end
    local mine = serial
    Next("KLH_CraftDemandScan_" .. sort, function() Run(sort, mine) end)
    Notify(sort)
    return info
end

local function Relearn(job)
    local info = infos[job.sort]
    if relearn ~= job then return end
    if info ~= job.info or not job.alive() then
        relearn = nil
        return
    end
    local clock = Clock()
    local began = clock and clock()
    local deadline = began and began + ns.Async.Left(RELEARN)
    for n = 1, Scan.STEP do
        local item = job.ids[job.at]
        if not item or deadline and n > 1 and clock() >= deadline then break end
        job.at = job.at + 1
        local e = info.byItem[item]
        local learned = L.Learned(D.Tsm.Value(L.COST, item), D.Catalog.Recipes(item), D.Catalog.Known)
        if e.learned ~= learned then e.learned, job.changed = learned, true end
    end
    Charge(clock, began, RELEARN)
    if job.ids[job.at] then return Next(RELEARN, function() Relearn(job) end) end
    ns.Async.Release(RELEARN)
    relearn = nil
    if job.changed then
        info.flags = (info.flags or 0) + 1
        local char = ns.CharData("craftDemand")
        if type(char.scans) ~= "table" then char.scans = {} end
        char.scans[job.sort] = D.Store.Pack(info)
        Notify(job.sort)
    end
    if job.again then Scan.Relearn(job.sort, job.alive) end
end

function Scan.Relearn(sort, alive)
    local info = infos[sort]
    if relearn then
        relearn.again = true
        return false
    end
    if not (info and info.complete) or info.setup or info.failed or not D.Tsm.Available() then return false end
    local ids = {}
    for item in pairs(info.byItem) do
        if type(item) == "number" then ids[#ids + 1] = item end
    end
    table.sort(ids)
    local job = { sort = sort, info = info, ids = ids, at = 1, alive = alive }
    relearn = job
    Next("KLH_CraftDemandRelearn", function() Relearn(job) end)
    return true
end

function Scan.Refresh(sort)
    serial = serial + 1
    relearn = nil
    infos, tips, tried = {}, {}, {}
    if sort then return Scan.Start(sort, nil, true) end
end

function Scan.Tip(item, sort, now)
    local key = sort .. ":" .. item
    local kept = tips[key]
    if kept and now - kept.at < Scan.TIP_SECONDS then return kept.eval end
    local info = Scan.Info(sort)
    local e = info and info.complete and not info.setup and not info.failed and not Scan.Outdated(sort) and info.byItem[item] or nil
    local alone
    if not e then
        alone = L.Begin({}, sort, Reader())
        e = L.Eval(item, L.Profile(sort), alone.value, L.Context(alone, D.Catalog.Recipes(item)))
    end
    if not e.cost and not e.costRead and e.tier and e.tier >= L.TIER.LOSS then
        alone = alone or L.Begin({}, sort, Reader())
        L.ReadCost(e, item, alone.value, L.Context(alone, D.Catalog.Recipes(item)))
    end
    tips[key] = { at = now, eval = e }
    return e
end
