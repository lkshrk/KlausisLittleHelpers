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

function L.Chain(id, ctx)
    local seen = { [id] = true }
    local before = walk(id, ctx.prev, seen)
    local after = walk(id, ctx.next, seen)
    local ids = {}
    for i = #before, 1, -1 do ids[#ids + 1] = before[i] end
    ids[#ids + 1] = id
    for _, q in ipairs(after) do ids[#ids + 1] = q end
    if #ids < 2 then return {} end
    local out = {}
    for _, q in ipairs(ids) do
        local state = "todo"
        if q == id then state = "current" elseif ctx.completed(q) then state = "done" end
        out[#out + 1] = { id = q, name = ctx.name(q) or ("Quest " .. q), state = state }
    end
    return out
end
