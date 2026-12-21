local _, ns = ...

ns.WritQuests = ns.WritQuests or {}
local Q = ns.WritQuests

Q.NEED = 3

local CHAIN = {
    A = { label = 98247, hired = 100360, special = 100362 },
    H = { label = 98248, hired = 100361, special = 100363 },
}
local SPEC = {
    hired = { name = "You're Hired!", rep = 3000, favor = 25, kind = "crate" },
    special = { name = "Special Deliveries", rep = 4000, favor = 30, kind = "writ" },
}

Q.SEALED_WRITS = { 262888, 262889, 262890 }

function Q.SealedHeld(owned)
    local n = 0
    for _, itemID in ipairs(Q.SEALED_WRITS) do n = n + (owned and owned[itemID] or 0) end
    return n
end

function Q.Title(q)
    local quest = _G.C_QuestLog
    local title = quest and quest.GetTitleForQuestID and ns.Plain.Text(quest.GetTitleForQuestID(q.questID))
    return title and title ~= "" and title or q.name
end

function Q.Ids(faction)
    return CHAIN[faction]
end

--- The quests still open, in chain order; state = { done, onQuest, progress } by quest id.
function Q.Pending(faction, state)
    local ids, out = CHAIN[faction], {}
    if not (ids and state) then return out end
    local done, onQuest, progress = state.done or {}, state.onQuest or {}, state.progress or {}
    local function add(key)
        local spec, id = SPEC[key], ids[key]
        out[#out + 1] = {
            key = key, questID = id, name = spec.name, rep = spec.rep, favor = spec.favor, kind = spec.kind,
            need = math.max(0, Q.NEED - (progress[id] or 0)),
            inLog = onQuest[id] and true or false,
        }
    end
    if done[ids.special] then return out end
    if not done[ids.hired] then
        if not (done[ids.label] or onQuest[ids.hired]) then return out end
        add("hired")
    end
    add("special")
    return out
end

function Q.Read(faction)
    local ids, quest = CHAIN[faction], _G.C_QuestLog
    if not (ids and quest) then return {} end
    local Plain = ns.Plain
    local state = { done = {}, onQuest = {}, progress = {} }
    for _, id in pairs(ids) do
        if quest.IsQuestFlaggedCompleted and Plain.Flag(quest.IsQuestFlaggedCompleted(id)) then state.done[id] = true end
        if quest.IsOnQuest and Plain.Flag(quest.IsOnQuest(id)) then
            state.onQuest[id] = true
            local objectives = quest.GetQuestObjectives and quest.GetQuestObjectives(id)
            local first = type(objectives) == "table" and objectives[1]
            state.progress[id] = type(first) == "table" and Plain.Number(first.numFulfilled) or nil
        end
    end
    return Q.Pending(faction, state)
end

local function Count(plan, kind)
    local n = 0
    for _, line in ipairs(plan.lines) do
        if line.kind == kind then n = n + (line.count or 1) end
    end
    return n
end

local function ByCost(a, b)
    return a.cost < b.cost
end

local function PadWrits(plan, writs, need, gains)
    local missing = need - Count(plan, "writ")
    if missing <= 0 then return true end
    local used, free = {}, {}
    for _, line in ipairs(plan.lines) do
        if line.kind == "writ" then used[line.ref] = true end
    end
    for _, w in ipairs(writs) do
        if not used[w.ref] then free[#free + 1] = w end
    end
    if #free < missing then return false end
    table.sort(free, ByCost)
    for i = 1, missing do
        local w = free[i]
        plan.lines[#plan.lines + 1] = {
            kind = "writ", ref = w.ref, count = 1, cost = w.cost, gain = w.rep, owned = false, zone = w.zone,
        }
        plan.cost = plan.cost + w.cost
        if gains then plan.gain = plan.gain + w.rep end
    end
    if gains then
        local zones, n = {}, 0
        for _, line in ipairs(plan.lines) do
            local z = line.kind == "writ" and (line.zone or line.ref)
            if z and not zones[z] then zones[z], n = true, n + 1 end
        end
        plan.zones = n
    end
    return true
end

local function PadCrates(plan, crates, need, gains)
    local missing = need - Count(plan, "crate")
    if missing <= 0 then return true end
    local usedOwned, lineOf = {}, {}
    for _, line in ipairs(plan.lines) do
        if line.kind == "crate" then
            lineOf[line.ref] = lineOf[line.ref] or {}
            lineOf[line.ref][line.owned and 1 or 2] = line
            if line.owned then usedOwned[line.ref] = (usedOwned[line.ref] or 0) + (line.count or 1) end
        end
    end
    local units = {}
    for _, c in ipairs(crates) do
        for _ = 1, math.min(missing, (c.owned or 0) - (usedOwned[c.ref] or 0)) do
            units[#units + 1] = { crate = c, owned = true, cost = c.fillCost }
        end
        if c.buyCost then
            for _ = 1, missing do units[#units + 1] = { crate = c, owned = false, cost = c.buyCost + c.fillCost } end
        end
    end
    if #units < missing then return false end
    table.sort(units, ByCost)
    for i = 1, missing do
        local u = units[i]
        local c = u.crate
        lineOf[c.ref] = lineOf[c.ref] or {}
        local line = lineOf[c.ref][u.owned and 1 or 2]
        if not line then
            line = { kind = "crate", ref = c.ref, count = 0, cost = 0, gain = 0, owned = u.owned, confirmed = c.confirmed }
            lineOf[c.ref][u.owned and 1 or 2] = line
            plan.lines[#plan.lines + 1] = line
        end
        line.count, line.cost, line.gain = line.count + 1, line.cost + u.cost, line.gain + c.favor
        plan.cost = plan.cost + u.cost
        if gains then plan.gain = plan.gain + c.favor end
    end
    return true
end

local function Better(a, b)
    if not b then return true end
    local fa, fb = a.short == 0, b.short == 0
    if fa ~= fb then return fa end
    if fa then return a.cost < b.cost end
    return a.gain > b.gain or (a.gain == b.gain and a.cost < b.cost)
end

local function Best(pending, field, target, build, pad)
    local best, credit = nil, 0
    for n = 0, #pending do
        if n > 0 then credit = credit + pending[n][field] end
        local plan, ok = build(math.max(0, target - credit)), true
        for i = 1, n do ok = ok and pad(plan, pending[i]) end
        if ok then
            plan.target, plan.gain = target, plan.gain + credit
            plan.short = math.max(0, target - plan.gain)
            if n > 0 then
                plan.quests = {}
                for i = 1, n do plan.quests[i] = pending[i] end
            end
            if Better(plan, best) then best = plan end
        end
    end
    return best
end

function Q.RepPlan(S, writs, target, receipts, pending, crates)
    local cover = {}
    return Best(pending, "rep", target, function(t) return S.RepPlan(writs, t, receipts, cover) end, function(plan, q)
        if q.kind == "crate" then return PadCrates(plan, crates, q.need, false) end
        return PadWrits(plan, writs, q.need, true)
    end)
end

function Q.FavorPlan(S, crates, target, pending, writs)
    return Best(pending, "favor", target, function(t) return S.FavorPlan(crates, t) end, function(plan, q)
        if q.kind == "crate" then return PadCrates(plan, crates, q.need, true) end
        return PadWrits(plan, writs, q.need, false)
    end)
end
