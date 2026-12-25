local _, ns = ...

ns.WritPlanner = ns.WritPlanner or {}
local P = ns.WritPlanner

local KEY = "WritCratePlanner"
local FRIENDLY = 5

local function Settings()
    return ns.GetSettings(KEY)
end

local LEVELS = { 0, 0.05, 0.1, 0.2, 0.4 }

local BUY_PENALTY = 1e7

local function BasePlan(S, writs, target, receipts, pending, crates)
    if pending and #pending > 0 then return ns.WritQuests.RepPlan(S, writs, target, receipts, pending, crates) end
    return S.RepPlan(writs, target, receipts)
end

local function LineGain(line)
    local count = line.count or 1
    return count > 0 and ns.Reputation.WithBonus(line.gain / count) * count or 0
end

local function RaisedGain(plan)
    local gain = 0
    for _, line in ipairs(plan.lines) do
        if line.kind ~= "crate" then gain = gain + LineGain(line) end
    end
    for _, q in ipairs(plan.quests or {}) do gain = gain + ns.Reputation.WithBonus(q.rep) end
    return gain
end

local function Raise(plan, target)
    if ns.Reputation.BonusPercent() == 0 then return plan end
    plan.gain, plan.target = RaisedGain(plan), target
    plan.short = math.max(0, target - plan.gain)
    for _, line in ipairs(plan.lines) do
        if line.kind ~= "crate" then line.gain = LineGain(line) end
    end
    return plan
end

local ROUNDING_TRIES = 4

-- Each hand-in loses a fraction to rounding, so the base target grows until the real one is covered.
local function RepPlan(S, writs, target, ...)
    local percent = ns.Reputation.BonusPercent()
    if percent == 0 then return BasePlan(S, writs, target, ...) end
    local base = math.ceil(target * 100 / (100 + percent))
    local plan
    for _ = 1, ROUNDING_TRIES do
        plan = BasePlan(S, writs, base, ...)
        local missing = target - RaisedGain(plan)
        if missing <= 0 or plan.short > 0 then break end
        base = base + math.max(1, missing)
    end
    return plan
end

function P.FewestBuys(S, writs, target, receipts, pending, crates)
    local heavy = {}
    for i, w in ipairs(writs) do
        heavy[i] = { ref = w.ref, cost = w.cost + BUY_PENALTY, rep = w.rep, zone = w.zone }
    end
    local plan = RepPlan(S, heavy, target, receipts, pending, crates)
    for _, line in ipairs(plan.lines) do
        if line.kind == "writ" then
            local penalty = BUY_PENALTY * (line.count or 1)
            line.cost = line.cost - penalty
            plan.cost = plan.cost - penalty
        end
    end
    return plan
end

local function Buys(r, plan)
    return #P.ShoppingTerms(plan, r.input.owned, r.bundleOf, r.input.onQuest)
end

local function WithBuysOption(r, options, buysOption)
    local fewest
    for _, o in ipairs(options) do
        o.buys = Buys(o.from or r, o.plan)
        if not fewest or o.buys < fewest then fewest = o.buys end
    end
    if buysOption and #buysOption.plan.lines > 0 then
        buysOption.buys = Buys(buysOption.from or r, buysOption.plan)
        if not fewest or buysOption.buys < fewest then options[#options + 1] = buysOption end
    end
    return options
end

local function OptionView(r, o)
    return setmetatable({ plan = o.plan, option = o }, { __index = o.from or r })
end

local function SelectOption(r, pick)
    local options = r.options
    if not options or #options == 0 then return end
    local at
    for i, o in ipairs(options) do
        if pick ~= nil and o.level == pick then at = i end
    end
    local o = options[at or 1]
    r.selected, r.plan = at, o.plan
    r.view = at and OptionView(r, o) or nil
end
P.SelectOption = SelectOption

--- The marks of the option a view stands for, else of the result's picked or first option.
local function MarksOf(r)
    local o = rawget(r, "option") or (r.options and r.options[r.selected or 1])
    return o and o.marks
end
P.MarksOf = MarksOf

local function SetOptions(r, options, buys, pick)
    r.options = WithBuysOption(r, P.Frontier(options), buys)
    SelectOption(r, pick)
end
P.SetOptions = SetOptions

local function ReceiptInput(input, standing, settings, cands)
    if (standing.standingID or 0) < FRIENDLY then return nil end
    local ownedEmpty, crateCost, crateRef = P.EmptyCrates(input)
    if ownedEmpty == 0 and not crateCost then return nil end
    return {
        favorBalance = standing.favor or 0, useBalance = settings.useFavorForReceipts == true,
        crateCost = crateCost, crateRef = crateRef, crates = cands.crates, ownedEmpty = ownedEmpty,
    }
end

local function BundlesOf(cands)
    local bundleOf = {}
    for _, c in ipairs(cands.crates) do bundleOf[c.ref] = c.fillBundle end
    return bundleOf
end
P.BundlesOf = BundlesOf

local function CheapestRep(r, input, cands, settings)
    local receipts = ReceiptInput(input, r.standing, settings, cands)
    return RepPlan(ns.WritSearch, cands.writs, r.target, receipts, input.quests, cands.crates), receipts
end

local function CheapestPlan(r, input, cands, settings)
    if r.mode == "favor" then
        local pending = input.quests
        if pending and #pending > 0 then
            return ns.WritQuests.FavorPlan(ns.WritSearch, cands.crates, r.target, pending, cands.writs)
        end
        return ns.WritSearch.FavorPlan(cands.crates, r.target)
    end
    return CheapestRep(r, input, cands, settings)
end

function P.CheapestAt(r, prices, settings)
    local input = {}
    for k, v in pairs(r.input) do input[k] = v end
    input.prices = prices
    local cands = ns.WritState.BuildCandidates(input)
    local plan = CheapestPlan(r, input, cands, settings or Settings())
    if not plan or #plan.lines == 0 then return nil end
    plan = P.RepriceLines(plan, prices, input, BundlesOf(cands))
    return r.mode == "favor" and plan or Raise(plan, r.target)
end

function P.Unit(plan)
    return plan.gain > 0 and plan.cost / plan.gain or nil
end

local function RepOptions(r, settings, pick)
    local S, input, cands = ns.WritSearch, r.input, r.cands
    local plan, receipts = CheapestRep(r, input, cands, settings)
    local options = {}
    for _, level in ipairs(LEVELS) do
        local copy = {}
        for k, v in pairs(plan) do copy[k] = v end
        local tied = S.Tiebreak(copy, cands.writs, level)
        if RaisedGain(tied) < r.target and RaisedGain(plan) >= r.target then tied = plan end
        options[#options + 1] = { level = level, plan = Raise(P.RepriceLines(tied, input.prices, input, r.bundleOf), r.target) }
    end
    local fewest = P.FewestBuys(S, cands.writs, r.target, receipts, input.quests, cands.crates)
    local buys = { level = -1, kind = "buys", plan = Raise(P.RepriceLines(fewest, input.prices, input, r.bundleOf), r.target) }
    SetOptions(r, options, buys, pick)
end

function P.Calculate(prices, base, mode, targetText, pick)
    local settings = Settings()
    local input = ns.WritState.Snapshot(settings)
    if prices then input.prices = prices end
    local cands = ns.WritState.BuildCandidates(input)
    local standing = ns.WritState.Standing()
    mode = base and base.mode or mode
    local r = { mode = mode, input = input, cands = cands, standing = standing, bundleOf = BundlesOf(cands) }
    r.allDone = #cands.writs == 0 and #cands.unpriced == 0 and cands.done ~= nil
    if base then
        r.target = base.target
    else
        r.target = P.ParseAmount(targetText)
    end
    if not r.target or r.target <= 0 then return r end

    if mode == "favor" then
        local plan = P.RepriceLines(CheapestPlan(r, input, cands, settings), input.prices, input, r.bundleOf)
        SetOptions(r, { { level = 0, plan = plan } }, nil, pick)
    else
        RepOptions(r, settings, pick)
    end
    return r
end
