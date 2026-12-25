local _, ns = ...

ns.WritPlanner = ns.WritPlanner or {}
local P = ns.WritPlanner

local Terms = P.Terms
local Unit = P.Unit

local HISTORY_CHUNK = 8

--- provider.history in chunks, so a running job can pause between them.
function P.History(provider, ids)
    if #ids <= HISTORY_CHUNK then return provider.history(ids) end
    local out, chunk = {}, {}
    for i, id in ipairs(ids) do
        chunk[#chunk + 1] = id
        if #chunk == HISTORY_CHUNK or i == #ids then
            for k, v in pairs(provider.history(chunk)) do out[k] = v end
            chunk = {}
            ns.Async.Yield(true)
        end
    end
    return out
end

local function HalfLife(settings)
    local n = settings.halfLife
    if type(n) ~= "number" or n ~= n or n < 1 or n > 21 then return 4 end
    return n
end
local function MedianUnit(r, dayPrices, settings, baseShort, today)
    local units = {}
    for _, day in ipairs(dayPrices) do
        local plan = P.CheapestAt(r, day.prices, settings)
        local unit = plan and plan.short <= baseShort and Unit(plan)
        if unit then
            ---@cast plan -nil
            local reliable = plan.costByItem ~= nil
            for id in pairs(plan.costByItem or {}) do
                local provenance = day.provenance[id]
                if not provenance or provenance.kind ~= "observed" then reliable = false end
            end
            units[#units + 1] = { day = day.day, value = unit, gain = plan.gain, costByItem = plan.costByItem,
                provenance = day.provenance, reliable = reliable }
        end
    end
    return ns.WritHistory.WeightedMedian(units, today, HalfLife(settings)), units
end

local function PlanItemIDs(r, plan)
    local ids = {}
    for _, t in ipairs(Terms(plan, r.bundleOf, r.input.onQuest)) do ids[#ids + 1] = t.itemID end
    return ids
end

local function JudgeLevels(options, usualUnit, settings, unitOf)
    local byLevel = {}
    for _, o in ipairs(options) do
        local unit = unitOf(o)
        local verdict = unit and ns.WritHistory.Verdict(unit, usualUnit, settings)
        if verdict then byLevel[o.level] = { tier = verdict.tier, pct = verdict.pct, unit = unit } end
    end
    return byLevel
end

function P.Today()
    local provider = ns.Prices.Provider()
    return provider and provider.today and provider.today() or 0
end

local function SourceCheck(r, settings, provider)
    local usual = ns.Prices.UsualPrices(r.input.prices, provider)
    if not usual then return { reason = "nosource" } end
    local found = P.CheapestAt(r, usual, settings)
    if not found then return { reason = "empty" } end
    if (found.short or 0) > (r.options[1].plan.short or 0) then return { reason = "short" } end
    local usualUnit = Unit(found)
    if not usualUnit then return { reason = "empty" } end
    return { method = "source", usualUnit = usualUnit,
        byLevel = JudgeLevels(r.options, usualUnit, settings, function(o) return Unit(o.plan) end) }
end

function P.PriceCheck(r, settings, history)
    local H = ns.WritHistory
    if not (r.options and r.options[1]) then return nil end
    local prices, ids = r.input.prices, {}
    for id in pairs(prices) do ids[#ids + 1] = id end
    local provider = ns.Prices.Provider()
    if not history and not (provider and provider.history) then return SourceCheck(r, settings, provider) end
    history = history or P.History(provider, ids)
    if not next(history) then return { reason = "none" } end
    local today = P.Today()
    local typical, anyDays = H.TypicalPrices(history, today, settings.historyDays, prices, HalfLife(settings))
    if anyDays == 0 then return { reason = "none" } end
    local first = r.options[1]
    local days = H.DaysCovered(history, PlanItemIDs(first.from or r, first.plan), today, settings.historyDays)
    if days < math.min(settings.minDays, settings.historyDays) then return { reason = "few", days = days } end

    local baseShort = r.options[1].plan.short or 0
    local dayUnit, daily = MedianUnit(r, H.DayPrices(history, today, settings.historyDays, prices), settings, baseShort, today)
    local usualUnit
    if settings.priceMethod == "days" then
        usualUnit = dayUnit
        if not usualUnit then return { reason = "short" } end
    else
        local usual = P.CheapestAt(r, typical, settings)
        if not usual then return { reason = "empty" } end
        if (usual.short or 0) > baseShort then return { reason = "short" } end
        usualUnit = Unit(usual)
        if not usualUnit then return { reason = "empty" } end
    end

    local byLevel = JudgeLevels(r.options, usualUnit, settings, function(o) return Unit(o.plan) end)
    return { method = settings.priceMethod == "days" and "days" or "typical", days = days, usualUnit = usualUnit, byLevel = byLevel, daily = daily, trend = ns.WritHistory.Trend(daily or {}, today) }
end


local function MarketSources(input)
    local cands = ns.WritState.BuildCandidates(input)
    local writs, crates = {}, {}
    for _, c in ipairs(cands.writs) do
        local rep = ns.Reputation.WithBonus(c.rep or 0)
        if rep > 0 then
            writs[#writs + 1] = { unit = c.cost / rep, ids = { c.ref.writID, c.ref.itemID }, name = P.WritName(c.ref),
                components = { { itemID = c.ref.writID, cost = input.prices[c.ref.writID] },
                    { itemID = c.ref.itemID, cost = input.prices[c.ref.itemID] * (c.ref.qty or 1) } }, gain = rep }
        end
    end
    for _, c in ipairs(cands.crates) do
        if c.buyCost and (c.favor or 0) > 0 then
            crates[#crates + 1] = { unit = (c.buyCost + c.fillCost) / c.favor, ids = { c.ref.itemID, c.fillBundle.itemID },
                name = P.CrateName(c.ref), components = { { itemID = c.ref.itemID, cost = c.buyCost },
                    { itemID = c.fillBundle.itemID, cost = c.fillCost } }, gain = c.favor }
        end
    end
    return writs, crates
end

--- Mean cost per unit of the cheapest share percent of sources, and the item IDs behind them.
function P.TopMean(sources, share)
    if #sources == 0 then return nil end
    table.sort(sources, function(a, b) return a.unit < b.unit end)
    local n = math.max(1, math.ceil(#sources * share / 100))
    local sum, ids, picked = 0, {}, {}
    for i = 1, n do
        sum = sum + sources[i].unit
        picked[i] = sources[i]
        for _, id in ipairs(sources[i].ids) do ids[#ids + 1] = id end
    end
    return sum / n, ids, picked, #sources
end

local function IndexAt(input, prices, which, share, cache)
    local copy = {}
    for k, v in pairs(input) do copy[k] = v end
    copy.prices = prices
    if not cache[prices] then
        local writs, crates = MarketSources(copy)
        cache[prices] = { rep = writs, favor = crates }
        ns.Async.Yield(true)
    end
    return P.TopMean(cache[prices][which], share)
end

--- One market index per kind ("rep": writs by cost per rep, "favor": crates by cost per Favor), today against usual.
function P.MarketIndex(input, settings, history, today)
    local H = ns.WritHistory
    local neutral = P.NeutralInput(input)
    local share = settings.marketShare or 25
    local ids = {}
    for id in pairs(neutral.prices) do ids[#ids + 1] = id end
    local provider = ns.Prices.Provider()
    local noHistory = not history and not (provider and provider.history)
    local usualPrices = noHistory and ns.Prices.UsualPrices(neutral.prices, provider) or nil
    history = history or (noHistory and {}) or P.History(provider, ids)
    today = today or P.Today()
    local dayPrices = next(history) and H.DayPrices(history, today, settings.historyDays, neutral.prices) or {}
    local out, cache = {}, {}
    local typical
    for _, which in ipairs({ "rep", "favor" }) do
        local unit, picked, best, total = IndexAt(neutral, neutral.prices, which, share, cache)
        local result
        if not unit then
            result = { reason = "empty" }
        elseif noHistory then
            local usual = usualPrices and IndexAt(neutral, usualPrices, which, share, cache)
            local v = usual and H.Verdict(unit, usual, settings)
            result = v and { method = "source", unit = unit, usualUnit = usual, tier = v.tier, pct = v.pct }
                or { reason = usualPrices and "empty" or "nosource" }
        elseif not next(history) then
            result = { reason = "none" }
        else
            local days = H.DaysCovered(history, picked, today, settings.historyDays)
            if days == 0 then
                result = { reason = "none" }
            elseif days < math.min(settings.minDays, settings.historyDays) then
                result = { reason = "few", days = days }
            else
                local daily, low, high = {}, nil, nil
                for _, d in ipairs(dayPrices) do
                    ns.Async.Yield(true)
                    local u, _, sources = IndexAt(neutral, d.prices, which, share, cache)
                    if u then
                        ---@cast sources -nil
                        local components, complete, sum = {}, #sources > 0, 0
                        for sourceIndex, source in ipairs(sources) do
                            if not source.components or not source.gain or source.gain <= 0 then complete = false end
                            for _, component in ipairs(source.components or {}) do
                                if type(component.cost) ~= "number" or not d.provenance[component.itemID] then
                                    complete = false
                                else
                                sum = sum + component.cost / source.gain / #sources
                                components[#components + 1] = { itemID = component.itemID, cost = component.cost,
                                    gain = source.gain, source = sourceIndex, selectedCount = #sources,
                                    contribution = component.cost / source.gain / #sources,
                                    provenance = d.provenance[component.itemID],
                                    reliable = d.provenance[component.itemID] ~= nil
                                        and d.provenance[component.itemID].kind == "observed" }
                                end
                            end
                        end
                        if math.abs(sum - u) > 1e-9 * math.max(1, math.abs(u)) then complete = false end
                        daily[#daily + 1] = { day = d.day, value = u, components = complete and components or nil }
                        if not low or u < low then low = u end
                        if not high or u > high then high = u end
                    end
                end
                local usual
                if settings.priceMethod == "days" then
                    usual = H.WeightedMedian(daily, today, HalfLife(settings))
                else
                    typical = typical or H.TypicalPrices(history, today, settings.historyDays, neutral.prices, HalfLife(settings))
                    usual = IndexAt(neutral, typical, which, share, cache)
                end
                local v = usual and H.Verdict(unit, usual, settings)
                result = v and { unit = unit, usualUnit = usual, tier = v.tier, pct = v.pct, days = days, low = low, high = high, daily = daily, trend = H.Trend(daily, today) }
                    or { reason = "empty" }
            end
        end
        result.share, result.count, result.total, result.best = share, best and #best or 0, total or 0, best
        result.window = settings.historyDays
        out[which] = result
    end
    return out
end

function P.RejudgeAtScan(pc, r, scan, settings)
    if not (pc and pc.usualUnit and r.options) then return pc end
    local out = {}
    for k, v in pairs(pc) do out[k] = v end
    out.byLevel = JudgeLevels(r.options, pc.usualUnit, settings, function(o)
        local from = o.from or r
        return Unit(P.RepriceLines(o.plan, scan, from.input, from.bundleOf))
    end)
    return out
end
