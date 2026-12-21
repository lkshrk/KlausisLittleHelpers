local _, ns = ...

ns.WritPlanner = ns.WritPlanner or {}
local P = ns.WritPlanner

local KEY = "WritCratePlanner"
local state, depth = P.state, P.depth
local Planned = P.Planned

local function Settings()
    return ns.GetSettings(KEY)
end

local MAX_ROUNDS = 3
P.LIVE_MIN_QTY = 10
local LIVE_MIN_QTY = P.LIVE_MIN_QTY

function P.StopDepth()
    depth.run = nil
    ns.Async.Cancel(P.CALC_KEY)
    if depth.queue then depth.queue:Cancel() end
end

local function NeedIDs(needs, have, tried, minQty)
    local ids = {}
    for id, n in pairs(needs) do
        if n >= (minQty or 1) and not ((have and have[id]) or (tried and tried[id])) then ids[#ids + 1] = id end
    end
    table.sort(ids)
    return ids
end
P.NeedIDs = NeedIDs

local function SameNeeds(a, b)
    for id, n in pairs(a) do if b[id] ~= n then return false end end
    for id in pairs(b) do if a[id] == nil then return false end end
    return true
end

local function PlanNeeds(r, plan)
    return ns.WritDepth.Needs(plan, r.input.owned, r.bundleOf, r.input.onQuest)
end

local function RNeeds(r)
    local all = {}
    for _, o in ipairs(r.options or {}) do
        for id, n in pairs(PlanNeeds(r, o.plan)) do all[id] = math.max(all[id] or 0, n) end
    end
    return all
end

local function FinishDepth(run)
    local D = ns.WritDepth
    local best = {}
    for _, r in ipairs(run.seen) do
        if Planned(r) then
            for _, o in ipairs(r.options) do
                local cost = D.PlanCost(o.plan, r.input.owned, run.listings, run.scan, r.bundleOf, r.input.onQuest)
                local b = best[o.level]
                if cost and (not b or cost < b.cost) then best[o.level] = { level = o.level, plan = o.plan, cost = cost, from = r, kind = o.kind } end
            end
        end
    end
    local options, buys = {}, nil
    for _, b in pairs(best) do
        local prices, marks = D.EffectivePrices(PlanNeeds(b.from, b.plan), run.listings, run.scan)
        local plan = P.RepriceLines(b.plan, prices, b.from.input, b.from.bundleOf)
        local o = { level = b.level, plan = plan, marks = marks, from = b.from, kind = b.kind }
        if b.kind == "buys" then buys = o else options[#options + 1] = o end
    end
    local r = run.seen[#run.seen] or run.base
    r.stamp = run.base.stamp
    if #options > 0 or buys then P.SetOptions(r, options, buys, state.pick) end
    r.priceCheck = P.RejudgeAtScan(run.base.priceCheck, r, run.scan, Settings())
    r.progress = nil
    r.savedPlan = run.base.savedPlan
    P.FinishResult(r, _G.GetServerTime and _G.GetServerTime())
end

local Fetch

local function EndRound(run)
    depth.run = nil
    FinishDepth(run)
end

local function Round(run, closed)
    if depth.run ~= run then return end
    run.rounds = run.rounds + 1
    local needs = RNeeds(run.latest)
    local prices = ns.WritDepth.EffectivePrices(needs, run.listings, run.scan)
    local mode, target, pick = state.mode, P.CurrentTarget(), state.pick
    P.RunCalc(function() return P.Calculate(prices, run.base, mode, target, pick) end, function(nr)
        if depth.run ~= run then return end
        run.seen[#run.seen + 1] = nr
        if not Planned(nr) then return EndRound(run) end
        local nextNeeds = RNeeds(nr)
        local missing = NeedIDs(nextNeeds, run.listings, run.tried, run.minQty)
        if run.rounds >= MAX_ROUNDS or SameNeeds(needs, nextNeeds) then return EndRound(run) end
        run.latest = nr
        if #missing == 0 then return Round(run, closed) end
        if closed or not depth.ahOpen then return EndRound(run) end
        Fetch(run, missing)
    end)
end

Fetch = function(run, ids)
    for _, id in ipairs(ids) do run.tried[id] = true end
    run.base.progress = { 0, #ids }
    P.Show(run.base)
    depth.queue:Run(ids, function(done, total)
        if depth.run ~= run then return end
        run.base.progress = { done, total }
        P.Show(run.base)
    end, function(listings, closed)
        if depth.run ~= run then return end
        for id, list in pairs(listings or {}) do run.listings[id] = list end
        Round(run, closed)
    end)
end

function P.StartDepth(r)
    local D = ns.WritDepth
    P.StopDepth()
    if not Planned(r) then return end
    local needs = RNeeds(r)
    local minQty = Settings().liveMinQty or LIVE_MIN_QTY
    local ids = NeedIDs(needs, nil, nil, minQty)
    if depth.ahOpen and depth.queue and #ids > 0 then
        local run = { base = r, latest = r, seen = { r }, listings = {}, tried = {}, scan = r.input.prices, rounds = 0,
            minQty = minQty }
        depth.run = run
        Fetch(run, ids)
    else
        local atScan = D.ShortAtScan(needs, D.ScanAvailable(needs))
        if next(atScan) then
            for _, o in ipairs(r.options) do
                o.marks = o.marks or {}
                for id, k in pairs(atScan) do o.marks[id] = o.marks[id] or { short = k, atScan = true } end
            end
            P.Show(r)
        end
    end
end
