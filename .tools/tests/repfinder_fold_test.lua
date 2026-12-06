addon("Features/RepFinder/Logic/Requirements.lua"); addon("Features/RepFinder/Logic/Chains.lua"); addon("Features/RepFinder/Logic/Grouping.lua")
local L = ns.RepFinderLogic

local function Steps(ids, current, done)
    local out = {}
    for i, id in ipairs(ids) do
        out[i] = { id = id, name = "Q" .. id, rep = 100, state = id == current and "current" or (done[id] and "done" or "todo") }
    end
    return out
end

local function Rec(id, walk, done, extra)
    local r = { id = id, name = "Q" .. id, giver = { zone = "Riverglades" }, canStart = true, inProgress = false, requirements = {},
        chain = walk and Steps(walk, id, done) or {} }
    for k, v in pairs(extra or {}) do r[k] = v end
    return r
end

local function After(id) return { kind = "quest", met = false, need = "Q" .. id, questId = id } end
local function Blocked(...) return { canStart = false, requirements = { ... }, reason = "blocked" } end

local function Fold(recs, extra)
    local byId = {}
    for _, r in ipairs(recs) do byId[r.id] = r end
    for _, r in ipairs(extra or {}) do byId[r.id] = r end
    return L.FoldChains(recs, function(id) return byId[id] end)
end

local function Ids(list)
    local out = {}
    for i, x in ipairs(list) do out[i] = x.id end
    table.sort(out)
    return table.concat(out, ",")
end

local function StepIds(chain)
    local out = {}
    for i, s in ipairs(chain or {}) do out[i] = s.id end
    return table.concat(out, ",")
end

do
    local walk, none = { 1, 2, 3 }, {}
    local recs = { Rec(1, walk, none), Rec(2, walk, none, Blocked(After(1))), Rec(3, walk, none, Blocked(After(2))) }
    local entries, memberOf = Fold(recs)
    eq(Ids(entries), "1", "a 3-step chain is one entry, not three rows")
    local e = entries[1].entry
    eq(e.key, 1, "keyed by the chain head"); eq(StepIds(e.chain), "1,2,3")
    eq(e.chain[1].state, "current"); eq(e.chain[2].state, "todo"); eq(e.chain[3].state, "todo")
    ok(e.members[1] and e.members[2] and e.members[3], "every step is a member")
    eq(memberOf[2], 1); eq(memberOf[3], 1); eq(memberOf[1], 1)
    eq(e.chain[2].ownGate, nil, "a step blocked only by the step before it has no own gate"); eq(e.chain[3].ownGate, nil)
    eq(e.ownGates, 0)
    local g = L.Group(entries)
    eq(#g.zones, 1); eq(g.zones[1].name, "Riverglades"); eq(#g.zones[1].quests, 1)
    eq(#g.later, 0, "later steps never land in Not available yet"); eq(g.available, 1)
end

do
    local walk, none = { 1, 2, 3 }, {}
    local recs = { Rec(1, walk, none), Rec(2, walk, none, { inProgress = true, canStart = false }), Rec(3, walk, none, Blocked(After(2))) }
    eq(Fold(recs)[1].id, 2, "a step in the log is the representative")
    recs = { Rec(1, walk, none, Blocked({ kind = "reputation", met = false, need = "Honored" })), Rec(2, walk, none), Rec(3, walk, none, Blocked(After(2))) }
    local entries = Fold(recs)
    eq(Ids(entries), "2", "else the first step that can start")
    eq(entries[1].entry.chain[1].ownGate, true, "an earlier pending step with its own gate is marked")
    eq(entries[1].entry.chain[1].gateReason, "Requires Honored")
    recs = { Rec(1, walk, none, Blocked({ kind = "level", met = false, need = 40 })), Rec(2, walk, none, Blocked(After(1))), Rec(3, walk, none, Blocked(After(2))) }
    entries = Fold(recs)
    eq(Ids(entries), "1", "else the first step not done")
    local g = L.Group(entries)
    eq(#g.later, 1, "Not available yet counts entries"); eq(#g.zones, 0); eq(g.available, 0)
end

do
    local walk, done = { 1, 2, 3 }, { [1] = true }
    local recs = { Rec(2, walk, done), Rec(3, walk, done, Blocked(After(2))) }
    local entries = Fold(recs)
    eq(Ids(entries), "2", "after a turn-in the next step represents the chain")
    eq(entries[1].entry.key, 1, "the key stays the head, so the chain stays expanded")
    eq(entries[1].entry.chain[1].state, "done"); eq(entries[1].entry.chain[2].state, "current")
    recs = { Rec(2, walk, done, { giver = { zone = "Wetlands" } }), Rec(3, walk, done, Blocked(After(2))) }
    eq(L.Group(Fold(recs)).zones[1].name, "Wetlands", "the entry moves to the new step's group")
end

do
    local walk, none = { 1, 2, 3 }, {}
    local gate = { kind = "reputation", met = false, need = "Honored" }
    local recs = { Rec(1, walk, none), Rec(2, walk, none, Blocked(After(1))), Rec(3, walk, none, Blocked(After(2), gate)) }
    local entries = Fold(recs)
    local e = entries[1].entry
    eq(Ids(entries), "1", "a later step with its own gate does not move the chain")
    eq(e.chain[3].ownGate, true); eq(e.chain[3].gateReason, "Requires Honored", "the reason leaves out the previous step")
    eq(e.chain[2].ownGate, nil); eq(e.ownGates, 1)
    eq(#L.Group(entries).zones, 1)
    local done = { [1] = true, [2] = true }
    recs = { Rec(3, walk, done, Blocked(gate)) }
    recs[1].reason = "Requires Honored"
    entries = Fold(recs)
    local g = L.Group(entries)
    eq(#g.later, 1, "once that step represents the chain, it is not available yet"); eq(g.later[1].entry.key, 1)
    eq(entries[1].entry.chain[3].ownGate, nil, "the representative's own gate is its row's reason")
end

do
    local none = {}
    local x = Rec(1, { 1, 2 }, none, { outside = true })
    local recs = { Rec(2, { 1, 2 }, none, Blocked(After(1))) }
    local entries, memberOf = Fold(recs, { x })
    eq(Ids(entries), "1", "an outside step can represent the chain"); eq(entries[1].outside, true)
    eq(memberOf[2], 1); eq(L.Group(entries).available, 1)
end

do
    local none = {}
    local recs = { Rec(10, { 10, 11, 13 }, none), Rec(11, { 10, 11, 13 }, none, Blocked(After(10))),
        Rec(13, { 10, 11, 13 }, none, Blocked(After(11))), Rec(12, { 10, 12 }, none, Blocked(After(10))) }
    local entries, memberOf = Fold(recs)
    eq(Ids(entries), "10", "a branch with its fork pending is one entry")
    local e = entries[1].entry
    eq(StepIds(e.chain), "10,11,13", "the longer walk is shown"); eq(StepIds(e.also), "12", "the other branch is listed after it")
    eq(e.also[1].state, "todo"); ok(e.members[12], "branch steps are members"); eq(memberOf[12], 10)
    recs = { Rec(10, { 10, 11 }, none), Rec(11, { 10, 11 }, none, Blocked(After(10))), Rec(12, { 10, 12 }, none, Blocked(After(10))) }
    e = Fold(recs)[1].entry
    eq(StepIds(e.chain), "10,11", "equal walks: the lower last id"); eq(StepIds(e.also), "12")
    local done = { [10] = true }
    recs = { Rec(11, { 10, 11 }, done), Rec(12, { 10, 12 }, done) }
    entries = Fold(recs)
    eq(Ids(entries), "11,12", "once the fork is done the branches are two entries")
    eq(#(entries[1].entry.also or {}), 0)
    local keys = {}
    for _, r in ipairs(entries) do keys[r.id] = r.entry.key; eq(r.entry.head, 10) end
    eq(keys[11], "10>11", "each branch has its own key"); eq(keys[12], "10>12")
    done = { [10] = true, [11] = true }
    recs = { Rec(13, { 10, 11, 13 }, done), Rec(12, { 10, 12 }, done) }
    keys = {}
    for _, r in ipairs(Fold(recs)) do keys[r.id] = r.entry.key end
    eq(keys[13], "10>11", "a turn-in inside a branch keeps its key"); eq(keys[12], "10>12")
    eq(Fold({ Rec(10, { 10, 11 }, none) })[1].entry.key, 10, "an unbranched chain is keyed by its head")
end

do
    local none = {}
    local recs = { Rec(20, { 20, 22 }, none), Rec(21, { 21, 22 }, none), Rec(22, { 20, 22 }, none, Blocked(After(20), After(21))) }
    local entries, memberOf = Fold(recs)
    eq(Ids(entries), "20,21", "a merge is two entries, the shared step never its own row")
    local a1, a2 = entries[1].id == 20 and entries[1] or entries[2], entries[1].id == 21 and entries[1] or entries[2]
    ok(a1.entry.members[22] and a2.entry.members[22], "the shared step is in both")
    eq(memberOf[22], 20, "it maps to the entry of its own walk")
    eq(a1.entry.sharedWith[1], 21); eq(a2.entry.sharedWith[1], 20)
    eq(a1.entry.chain[2].ownGate, true, "the other branch is the shared step's own gate"); eq(a1.entry.chain[2].gateReason, "Complete Q21")
    local both = { [20] = true, [21] = true }
    entries = Fold({ Rec(22, { 20, 22 }, both) })
    eq(Ids(entries), "22", "when both are done one entry is left")
end

do
    local none = {}
    local recs = { Rec(30, { 30, 31 }, none), Rec(31, {}, none, Blocked(After(30))) }
    eq(Ids(Fold(recs)), "30", "a step whose own walk is short is still folded into the chain it belongs to")
    recs = { Rec(60, { 60, 61, 62 }, none), Rec(61, { 61, 62 }, none) }
    local folded, members = Fold(recs)
    eq(Ids(folded), "60", "a walk inside a longer walk is part of that chain"); eq(members[61], 60)
    recs = { Rec(40, {}, none), Rec(41, {}, none, { repeatable = true }), Rec(42, {}, none, Blocked(After(9))) }
    local entries, memberOf = Fold(recs)
    eq(Ids(entries), "40,41,42", "quests without a chain pass through")
    eq(memberOf[40], 40); eq(entries[1].entry.key, entries[1].id)
    local g = L.Group(entries)
    eq(#g.repeatable, 1); eq(#g.later, 1); eq(g.available, 1)
    eq(#L.FoldChains({}, function() end), 0)
end

do
    local walk, none = { 50, 51 }, {}
    local recs = { Rec(50, walk, none, { repeatable = true }), Rec(51, walk, none, Blocked(After(50))) }
    local g = L.Group(Fold(recs))
    eq(#g.repeatable, 1, "Repeatable counts entries"); eq(#g.later, 0)
    recs = { Rec(50, walk, none, { repeatable = true }), Rec(51, walk, none) }
    g = L.Group(Fold(recs))
    eq(#g.repeatable, 1, "a repeatable head keeps the entry under Repeatable"); eq(g.repeatable[1].id, 50); eq(#g.zones, 0)
end

do
    local walk, none = { 1, 2, 3 }, {}
    local recs = { Rec(1, walk, none, { inProgress = true, canStart = false }), Rec(2, walk, none, Blocked(After(1))), Rec(3, walk, none) }
    local entries = Fold(recs)
    eq(Ids(entries), "1", "a step in the log wins over a later step that can start")
end

do
    local done = { [1] = true }
    local recs = { Rec(3, { 1, 3 }, done, { inProgress = true, canStart = false }), Rec(2, { 2, 3 }, done) }
    local entries, memberOf = Fold(recs)
    eq(Ids(entries), "2,3", "a merge whose shared step is in the log keeps the other lead-in as its own entry")
    eq(memberOf[2], 2, "no open quest is left without an entry"); eq(memberOf[3], 3)
    local byId = {}
    for _, r in ipairs(entries) do byId[r.id] = r end
    eq(StepIds(byId[2].entry.chain), "2,3"); eq(byId[2].entry.chain[1].state, "current")
    eq(StepIds(byId[3].entry.chain), "1,3")
    done = { [1] = true, [2] = true }
    entries, memberOf = Fold({ Rec(3, { 1, 3, 4 }, done), Rec(4, { 2, 3, 4 }, done, Blocked(After(3))) })
    eq(Ids(entries), "3", "a merge whose lead-ins are both done is one entry"); eq(memberOf[4], 3)
    eq(#L.Group(entries).later, 0, "the step after the merge is no row of its own")
    local lost = { Rec(4, {}, {}) }
    lost[1].chain = { { id = 5, state = "done" }, { id = 4, state = "current" } }
    entries, memberOf = L.FoldChains(lost, function() end)
    eq(Ids(entries), "4", "a quest no walk represents still gets its own entry"); eq(memberOf[4], 4)
end
