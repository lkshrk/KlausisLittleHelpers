addon("Features/WritCrate/WritCrateSearch.lua"); addon("Features/WritCrate/WritCrateQuests.lua")
local S, Q = ns.WritSearch, ns.WritQuests

local function Keys(list)
    local out = {}
    for i, q in ipairs(list) do out[i] = q.key end
    return table.concat(out, ",")
end

eq(Keys(Q.Pending("A", { done = {} })), "", "without Shipping Label nothing is offered")
eq(Keys(Q.Pending("A", { done = { [98247] = true } })), "hired,special")
eq(Keys(Q.Pending("H", { done = { [98248] = true, [100361] = true } })), "special")
eq(Keys(Q.Pending("H", { done = { [100361] = true, [100363] = true } })), "", "both done")
eq(Keys(Q.Pending("A", { onQuest = { [100360] = true } })), "hired,special", "on the quest counts as offered")
eq(Keys(Q.Pending(nil, { done = {} })), "", "unknown side")
local part = Q.Pending("A", { done = { [100360] = true }, progress = { [100362] = 2 } })
eq(part[1].need, 1, "quest log progress lowers the need")
eq(Q.Pending("A", { done = { [100360] = true }, progress = { [100362] = 5 } })[1].need, 0)

local log = { done = { [98248] = true }, on = { [100361] = true } }
local oldLog = _G.C_QuestLog
_G.C_QuestLog = {
    IsQuestFlaggedCompleted = function(id) return log.done[id] or false end,
    IsOnQuest = function(id) return log.on[id] or false end,
    GetQuestObjectives = function() return { { numFulfilled = 2, numRequired = 3 } } end,
}
local read = Q.Read("H")
eq(Keys(read), "hired,special"); eq(read[1].need, 1, "read from the quest log"); eq(read[2].need, 3)
eq(#Q.Read("A"), 0)
_G.C_QuestLog = oldLog

local function Writ(id, cost, rep, zone)
    return { ref = { questID = id, name = "W" .. id }, cost = cost, rep = rep, zone = zone }
end
local writs = {}
for i = 1, 40 do writs[i] = Writ(i, 100 * i, 175, "Z" .. (i % 4)) end
local crates = {
    { ref = { name = "C1" }, favor = 5, fillCost = 50, owned = 1, buyCost = 30 },
    { ref = { name = "C2" }, favor = 10, fillCost = 400, owned = 0, buyCost = 100 },
}
local special = Q.Pending("A", { done = { [100360] = true } })
local both = Q.Pending("A", { done = { [98247] = true } })

local plain = S.RepPlan(writs, 5000, nil)
local plan = Q.RepPlan(S, writs, 5000, nil, special, crates)
eq(plan.short, 0); eq(plan.target, 5000)
eq(#plan.quests, 1); eq(plan.quests[1].key, "special")
ok(plan.cost < plain.cost, "the quest rep replaces bought writs")
ok(plan.gain >= 5000, "the credit counts toward the gain")
local n = 0
for _, line in ipairs(plan.lines) do if line.kind == "writ" then n = n + line.count end end
ok(n >= 3, "at least three writs are planned for Special Deliveries")

plan = Q.RepPlan(S, writs, 4000, nil, special, crates)
n = 0
for _, line in ipairs(plan.lines) do if line.kind == "writ" then n = n + line.count end end
eq(n, 3, "a target the quest covers still plans its three writs")
eq(plan.cost, 600, "the three cheapest")
eq(plan.gain, 4000 + 3 * 175); eq(plan.zones, 3)

plan = Q.RepPlan(S, writs, 175, nil, special, crates)
eq(plan.quests, nil, "a small target is cheaper without the quest"); eq(plan.cost, 100)

plan = Q.RepPlan(S, writs, 7000, nil, both, crates)
eq(#plan.quests, 2)
local crateCount, crateCost = 0, 0
for _, line in ipairs(plan.lines) do
    if line.kind == "crate" then crateCount, crateCost = crateCount + line.count, crateCost + line.cost end
end
eq(crateCount, 3, "You're Hired! plans three crates")
eq(crateCost, 50 + 80 + 80, "the owned crate first, then the cheapest to buy")
eq(plan.cost, 600 + 210); eq(plan.short, 0)

local onlyHired = Q.RepPlan(S, {}, 3000, nil, both, crates)
eq(#onlyHired.quests, 1, "without writs only You're Hired! is taken"); eq(onlyHired.short, 0)
local none = Q.RepPlan(S, writs, 3000, nil, both, {})
eq(none.quests, nil, "no crates: the chain cannot start")

local ready = Q.Pending("A", { done = { [100360] = true }, progress = { [100362] = 3 } })
plan = Q.RepPlan(S, writs, 4000, nil, ready, crates)
eq(#plan.lines, 0, "a finished objective needs nothing bought"); eq(plan.short, 0); eq(plan.gain, 4000)

local favorPlain = S.FavorPlan(crates, 60)
plan = Q.FavorPlan(S, crates, 60, both, writs)
eq(plan.short, 0); ok(plan.cost < favorPlain.cost, "quest Favor replaces crates")
eq(plan.quests[1].key, "hired")
crateCount = 0
for _, line in ipairs(plan.lines) do if line.kind == "crate" then crateCount = crateCount + line.count end end
ok(crateCount >= 3, "three crates for You're Hired!")
plan = Q.FavorPlan(S, crates, 5, both, writs)
eq(plan.quests, nil, "one crate is cheaper than three"); eq(plan.cost, 50)

addon("Core/UI.lua")
ns.RegisterFeature = function() end
addon("Features/WritCrate/WritPlanCore.lua"); addon("Features/WritCrate/WritPlanOptions.lua"); addon("Features/WritCrate/WritPlanRows.lua"); addon("Features/WritCrate/WritPlanText.lua")
local P = ns.WritPlanner
eq(P.QuestLine(both[1], "rep"), "You're Hired!: +3,000 rep (hand in 3 stocked crates)")
eq(P.QuestLine(both[2], "favor"), "Special Deliveries: +30 Favor (fulfill 3 writs)")
eq(P.QuestLine(part[1], "rep"), "Special Deliveries: +4,000 rep (fulfill 1 writ)")
eq(P.QuestLine(ready[1], "rep"), "Special Deliveries: +4,000 rep (ready to hand in)")
local text = P.Summary({ mode = "rep", target = 4000, plan = Q.RepPlan(S, writs, 4000, nil, ready, crates) }).text
ok(text:find("Quests cover it", 1, true) and text:find("Special Deliveries", 1, true), "a plan of quests alone says so")
local fewest = P.FewestBuys(S, writs, 5000, nil, special, crates)
eq(#fewest.quests, 1); ok(fewest.cost < 1e6, "the buy penalty is removed from padded writs too")

do
    eq(Q.SealedHeld(nil), 0)
    eq(Q.SealedHeld({ [262888] = 2, [262890] = 1, [5] = 9 }), 3, "the three sealed writ items are counted")
    local writPlan = { lines = { { kind = "crate" }, { kind = "writ" } } }
    eq(P.SealedText(writPlan, { owned = { [262889] = 1 } }),
        "Open your 1 sealed writ first: each holds a writ you then need not buy.")
    ok(P.SealedText(writPlan, { owned = { [262888] = 2 } }):find("2 sealed writs", 1, true))
    eq(P.SealedText(writPlan, { owned = {} }), nil, "none held: no note")
    eq(P.SealedText({ lines = { { kind = "crate" } } }, { owned = { [262888] = 2 } }), nil, "a plan without writs: no note")
end

do
    local open = Q.Pending("A", { done = { [98247] = true }, onQuest = {}, progress = {} })
    eq(open[1].inLog, false)
    local ref = P.QuestRef(open[1], "rep")
    eq(ref.lines[#ref.lines].left, "Accept it first: only hand-ins made while it is in your log are sure to count.")
    eq(ref.lines[#ref.lines].grey, true)
    local taken = Q.Pending("A", { done = { [98247] = true }, onQuest = { [100360] = true }, progress = { [100360] = 1 } })
    eq(taken[1].inLog, true)
    eq(#P.QuestRef(taken[1], "rep").lines, 3, "a quest in the log has no such line")
end
