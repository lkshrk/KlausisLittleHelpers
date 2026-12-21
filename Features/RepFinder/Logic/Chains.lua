local _, ns = ...

local L = ns.RepFinderLogic or {}
ns.RepFinderLogic = L

local MAX_STEPS = 25

local function walk(id, step, seen)
    local out = {}
    local cur = step(id)
    while cur and not seen[cur] and #out < MAX_STEPS do
        seen[cur] = true
        out[#out + 1] = cur
        cur = step(cur)
    end
    return out
end

function L.StepState(id, currentId, completed)
    if completed(id) then return "done" end
    return id == currentId and "current" or "todo"
end

function L.ChainAt(chain, id, completed)
    local out = {}
    for i, step in ipairs(chain) do
        out[i] = { id = step.id, name = step.name, rep = step.rep, losses = step.losses, state = L.StepState(step.id, id, completed) }
    end
    return out
end

function L.Chain(id, ctx)
    local seen = { [id] = true }
    local before = walk(id, ctx.prev, seen)
    local after = walk(id, ctx.next, seen)
    local ids = {}
    for i = #before, 1, -1 do ids[#ids + 1] = before[i] end
    ids[#ids + 1] = id
    for _, q in ipairs(after) do ids[#ids + 1] = q end
    if #ids < 2 then return {} end
    local out, cache = {}, ctx.steps
    for _, q in ipairs(ids) do
        local state = L.StepState(q, id, ctx.completed)
        local step = cache and cache[q] and cache[q][state]
        if not step then
            step = { id = q, name = ctx.name(q) or ("Quest " .. q), state = state }
            if ctx.rep then step.rep, step.losses = ctx.rep(q) end
            if cache then
                cache[q] = cache[q] or {}
                cache[q][state] = step
            end
        end
        out[#out + 1] = step
    end
    return out
end

function L.ChainRep(chain, completed)
    local remaining, total, done, unknown = 0, 0, 0, 0
    for _, step in ipairs(chain) do
        local rep = step.rep or 0
        if step.rep == nil then unknown = unknown + 1 end
        total = total + rep
        if completed(step.id) then done = done + 1 else remaining = remaining + rep end
    end
    return remaining, total, done, #chain, unknown
end

local function WalkKey(chain)
    local ids = {}
    for i, step in ipairs(chain) do ids[i] = step.id end
    return table.concat(ids, ",")
end

local function Contained(path, walks, idsOf, withStep)
    for _, key in ipairs(path[1] and withStep[path[1].id] or {}) do
        local other = walks[key]
        if #other > #path then
            local ids, all = idsOf[key], true
            for _, step in ipairs(path) do all = all and ids[step.id] end
            if all then return true end
        end
    end
    return false
end

local function SamePrefix(a, b, id)
    for i, step in ipairs(a) do
        if not b[i] or b[i].id ~= step.id then return false end
        if step.id == id then return true end
    end
    return false
end

local function OpenBefore(path, id, lookup)
    for _, step in ipairs(path) do
        if step.id == id then return false end
        if step.state ~= "done" and lookup(step.id) then return true end
    end
    return false
end

local function Representative(chain, lookup, skip, finished)
    local start, open
    for _, step in ipairs(chain) do
        local rec = (finished or step.state ~= "done") and not skip[step.id] and lookup(step.id)
        if rec then
            if rec.inProgress then return rec end
            if rec.canStart and not start then start = rec end
            open = open or rec
        end
    end
    return start or open
end

local function Longer(a, b)
    if #a ~= #b then return #a > #b end
    return a[#a].id < b[#b].id
end

local function OwnGate(rec, before)
    local reqs = {}
    for _, req in ipairs(rec.requirements or {}) do
        if not (req.kind == "quest" and before[req.questId]) then reqs[#reqs + 1] = req end
    end
    if L.HasUnmet(reqs) then return L.Reason(reqs, rec) end
end

local function MarkGates(steps, before, lookup)
    local count = 0
    for _, step in ipairs(steps) do
        local rec = step.state == "todo" and lookup(step.id)
        local reason = rec and OwnGate(rec, before)
        if reason then
            step.ownGate, step.gateReason = true, reason
            count = count + 1
        end
        before[step.id] = true
    end
    return count
end

local function BranchSteps(shown, others, repId)
    local inShown, out = {}, {}
    for _, step in ipairs(shown) do inShown[step.id] = true end
    for _, path in ipairs(others) do
        local after = false
        for _, step in ipairs(path) do
            if after and not inShown[step.id] then
                inShown[step.id] = true
                out[#out + 1] = { id = step.id, name = step.name, rep = step.rep, losses = step.losses, state = step.state == "done" and "done" or "todo" }
            end
            after = after or step.id == repId
        end
    end
    return out
end

local function Entry(rec, walks, done, lookup)
    table.sort(walks, Longer)
    local shown = walks[1]
    local others = {}
    for i = 2, #walks do others[#others + 1] = walks[i] end
    local chain = L.ChainAt(shown, rec.id, function(id) return done[id] end)
    local also = BranchSteps(shown, others, rec.id)
    local before = {}
    local gates = MarkGates(chain, before, lookup) + MarkGates(also, before, lookup)
    local members = {}
    for _, step in ipairs(chain) do members[step.id] = true end
    for _, step in ipairs(also) do members[step.id] = true end
    return { key = chain[1].id, head = chain[1].id, chain = chain, also = also, members = members, ownGates = gates, sharedWith = {} }
end

local function Single(rec)
    return { key = rec.id, head = rec.id, chain = {}, also = {}, members = { [rec.id] = true }, ownGates = 0, sharedWith = {} }
end

local function BranchStart(entry, siblings)
    for _, step in ipairs(entry.chain) do
        for _, other in ipairs(siblings) do
            if other ~= entry and not other.members[step.id] then return step.id end
        end
    end
end

local function KeyBranches(entries)
    local byHead = {}
    for _, rec in ipairs(entries) do
        local head = rec.entry.head
        byHead[head] = byHead[head] or {}
        table.insert(byHead[head], rec.entry)
    end
    for head, list in pairs(byHead) do
        if #list > 1 then
            for _, entry in ipairs(list) do
                local start = BranchStart(entry, list)
                if start then entry.key = head .. ">" .. start end
            end
        end
    end
end

local function Share(entries, done)
    local holders = {}
    for _, rec in ipairs(entries) do
        for id in pairs(rec.entry.members) do
            if not done[id] then
                holders[id] = holders[id] or {}
                holders[id][#holders[id] + 1] = rec
            end
        end
    end
    local seen = {}
    for _, list in pairs(holders) do
        ns.Async.Yield()
        for _, a in ipairs(list) do
            seen[a] = seen[a] or {}
            for _, b in ipairs(list) do
                if a ~= b and not seen[a][b] then
                    seen[a][b] = true
                    table.insert(a.entry.sharedWith, b.id)
                end
            end
        end
    end
    for _, rec in ipairs(entries) do table.sort(rec.entry.sharedWith) end
end

local function MemberRank(id, rep, lookup, repKey)
    if id == rep.id then return 0 end
    local own = lookup(id)
    local chain = own and own.chain or {}
    if #chain >= 2 and WalkKey(chain) == repKey then return 1 end
    return 2
end

local function MemberMap(entries, lookup)
    local memberOf, rank = {}, {}
    for _, rep in ipairs(entries) do
        local repKey = WalkKey(rep.entry.chain)
        for id in pairs(rep.entry.members) do
            ns.Async.Yield()
            local r = MemberRank(id, rep, lookup, repKey)
            if not memberOf[id] or r < rank[id] or (r == rank[id] and rep.id < memberOf[id]) then
                memberOf[id], rank[id] = rep.id, r
            end
        end
    end
    return memberOf
end

function L.FoldChains(recs, lookup, finished)
    local walks, byRep, order, done = {}, {}, {}, {}
    for _, rec in ipairs(recs) do
        local chain = rec.chain or {}
        local key = #chain >= 2 and WalkKey(chain)
        if key and not walks[key] then
            walks[key] = chain
            for _, step in ipairs(chain) do
                if step.state == "done" then done[step.id] = true end
            end
        end
    end
    local keys, idsOf, withStep = {}, {}, {}
    for key, path in pairs(walks) do
        local ids = {}
        for _, step in ipairs(path) do
            ids[step.id] = true
            withStep[step.id] = withStep[step.id] or {}
            withStep[step.id][#withStep[step.id] + 1] = key
        end
        idsOf[key] = ids
    end
    for key, path in pairs(walks) do
        ns.Async.Yield()
        if not Contained(path, walks, idsOf, withStep) then keys[#keys + 1] = key end
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        ns.Async.Yield()
        local path, skip = walks[key], {}
        local rep = Representative(path, lookup, skip, finished)
        while rep and byRep[rep.id] and not SamePrefix(byRep[rep.id].walks[1], path, rep.id) and OpenBefore(path, rep.id, lookup) do
            skip[rep.id] = true
            rep = Representative(path, lookup, skip, finished)
        end
        if rep then
            if not byRep[rep.id] then
                byRep[rep.id] = { rec = rep, walks = {} }
                order[#order + 1] = rep.id
            end
            table.insert(byRep[rep.id].walks, walks[key])
        end
    end
    local entries = {}
    for _, id in ipairs(order) do
        ns.Async.Yield()
        local rep = byRep[id].rec
        rep.entry = Entry(rep, byRep[id].walks, done, lookup)
        entries[#entries + 1] = rep
    end
    local covered = {}
    for _, rep in ipairs(entries) do
        for id in pairs(rep.entry.members) do covered[id] = true end
    end
    for _, rec in ipairs(recs) do
        if not covered[rec.id] then
            rec.entry = Single(rec)
            entries[#entries + 1] = rec
        end
    end
    KeyBranches(entries)
    Share(entries, done)
    return entries, MemberMap(entries, lookup)
end
