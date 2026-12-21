addon("Features/WritCrate/WritCrateSearch.lua")
addon("Features/WritCrate/WritCrateQuests.lua")
local S, Q = ns.WritSearch, ns.WritQuests

local seed
local function Rand(lo, hi)
    seed = seed * 16807 % 2147483647
    return lo + seed % (hi - lo + 1)
end

local REPS = { 150, 175, 200, 250, 300, 350 }

local function Inputs(s)
    seed = s
    local writs = {}
    for i = 1, 150 do
        local z = Rand(0, 12)
        writs[i] = { ref = { id = i }, cost = Rand(2000, 82000), rep = REPS[Rand(1, #REPS)], zone = z > 0 and ("Z" .. z) or nil }
    end
    local crates = {}
    for i = 1, 12 do
        crates[i] = { ref = { id = 1000 + i }, favor = Rand(2, 8) * 5, fillCost = Rand(1000, 30000),
            buyCost = Rand(0, 3) > 0 and Rand(2000, 20000) or nil, owned = Rand(0, 2), confirmed = true }
    end
    return writs, crates
end

local function Num(v)
    return v == nil and "-" or ("%.17g"):format(v)
end

local function Plan(out, plan)
    if not plan then out[#out + 1] = "nil"; return end
    out[#out + 1] = table.concat({ "P", Num(plan.cost), Num(plan.gain), Num(plan.short), Num(plan.zones),
        Num(plan.cheapestCost), plan.quests and #plan.quests or "-" }, ",")
    for _, l in ipairs(plan.lines) do
        out[#out + 1] = table.concat({ l.kind, l.ref and l.ref.id or "-", Num(l.count), Num(l.cost), Num(l.gain),
            tostring(l.owned), l.zone or "-", Num(l.bought) }, ",")
    end
    if plan.favor then
        out[#out + 1] = table.concat({ "F", Num(plan.favor.need), Num(plan.favor.fromBalance), Num(plan.favor.fromCrates) }, ",")
    end
end

local function Hash(text)
    local h = 7
    for i = 1, #text do h = (h * 31 + text:byte(i)) % 2147483647 end
    return h .. ":" .. #text
end

local LEVELS = { 0, 0.05, 0.1, 0.2, 0.4 }
local PENDING = { { kind = "writ", need = 2, rep = 500 }, { kind = "crate", need = 1, rep = 250 } }

local function RepCase(writs, crates, target, receipts, pending)
    local function Build(w)
        if pending then return Q.RepPlan(S, w, target, receipts, pending, crates) end
        return S.RepPlan(w, target, receipts)
    end
    local out = {}
    local plan = Build(writs)
    Plan(out, plan)
    for _, level in ipairs(LEVELS) do
        local copy = {}
        for k, v in pairs(plan) do copy[k] = v end
        Plan(out, S.Tiebreak(copy, writs, level))
    end
    local heavy = {}
    for i, w in ipairs(writs) do heavy[i] = { ref = w.ref, cost = w.cost + 1e7, rep = w.rep, zone = w.zone } end
    Plan(out, Build(heavy))
    return table.concat(out, "\n")
end

local function Cases()
    local got = {}
    for _, s in ipairs({ 1, 2, 3 }) do
        local writs, crates = Inputs(s)
        local receipts = { crates = crates, crateCost = 50000, ownedEmpty = 2, favorBalance = 30, useBalance = true }
        for _, target in ipairs({ 3000, 10000, 21000 }) do
            local parts = {}
            parts[1] = RepCase(writs, crates, target, nil, nil)
            parts[2] = RepCase(writs, crates, target, receipts, nil)
            parts[3] = RepCase(writs, crates, target, nil, PENDING)
            parts[4] = RepCase(writs, crates, target, receipts, PENDING)
            got[("rep %d %d"):format(s, target)] = Hash(table.concat(parts, "\n#\n"))
        end
        for _, target in ipairs({ 300, 1200 }) do
            local out = {}
            Plan(out, S.FavorPlan(crates, target))
            Plan(out, Q.FavorPlan(S, crates, target, { { kind = "crate", need = 2, favor = 40 } }, writs))
            got[("favor %d %d"):format(s, target)] = Hash(table.concat(out, "\n"))
        end
    end
    return got
end

local PINNED = {
    ["favor 1 1200"] = "782449222:267",
    ["favor 1 300"] = "1184497626:258",
    ["favor 2 1200"] = "303317028:237",
    ["favor 2 300"] = "1504592032:232",
    ["favor 3 1200"] = "1507172501:239",
    ["favor 3 300"] = "1447733553:166",
    ["rep 1 10000"] = "1116670139:31758",
    ["rep 1 21000"] = "1048641396:66841",
    ["rep 1 3000"] = "1335104551:9069",
    ["rep 2 10000"] = "1316577463:31870",
    ["rep 2 21000"] = "686026227:67045",
    ["rep 2 3000"] = "549936068:9028",
    ["rep 3 10000"] = "2016160000:34182",
    ["rep 3 21000"] = "1712890466:68377",
    ["rep 3 3000"] = "952347705:10235",
}

local got = Cases()
local keys = {}
for k in pairs(got) do keys[#keys + 1] = k end
table.sort(keys)
for _, k in ipairs(keys) do
    if os.getenv("KLH_PIN_PRINT") then print(("    [%q] = %q,"):format(k, got[k])) end
    eq(got[k], PINNED[k], "plans unchanged for " .. k)
end

local writs = Inputs(9)
for _, target in ipairs({ 4000, 12000 }) do
    local plan = S.RepPlan(writs, target, nil)
    for _, level in ipairs(LEVELS) do
        local copy = {}
        for k, v in pairs(plan) do copy[k] = v end
        local tied = S.Tiebreak(copy, writs, level)
        local seen, n = {}, 0
        for _, l in ipairs(tied.lines) do
            local z = l.zone or l.ref
            if l.kind == "writ" and not seen[z] then seen[z], n = true, n + 1 end
        end
        eq(tied.zones, n, "tiebreak zone count matches its lines")
        ok(tied.zones <= plan.zones, "tiebreak never adds zones")
        ok(tied.cost <= tied.cheapestCost * (1 + level) + 1e-6, "tiebreak stays within its threshold")
    end
end
