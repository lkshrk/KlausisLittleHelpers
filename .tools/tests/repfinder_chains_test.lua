addon("Features/RepFinder/Logic/Chains.lua")
addon("Features/RepFinder/Logic/Requirements.lua")
local L = ns.RepFinderLogic
local prev = { [2] = 1, [3] = 2 }
local nxt = { [1] = 2, [2] = 3 }
local names = { [1] = "Barkskin Breakout", [2] = "Open Season", [3] = "Homecoming" }
local ctx = { prev = function(i) return prev[i] end, next = function(i) return nxt[i] end,
    name = function(i) return names[i] end, completed = function(i) return i == 1 end }
local c = L.Chain(2, ctx)
eq(#c, 3); eq(c[1].id, 1); eq(c[1].state, "done"); eq(c[2].state, "current"); eq(c[3].state, "todo"); eq(c[3].name, "Homecoming")
eq(#L.Chain(9, ctx), 0, "a single quest is no chain")
prev, nxt = { [1] = 2, [2] = 1 }, { [1] = 2, [2] = 1 }
c = L.Chain(1, ctx); eq(#c, 2, "a cycle lists each quest once")
prev, nxt, names = { [5] = 5 }, { [5] = 6 }, {}
c = L.Chain(5, ctx); eq(#c, 2); eq(c[2].name, "Quest 6", "outside quests by id when unnamed")
prev, nxt = {}, {}
for i = 1, 100 do nxt[i] = i + 1; prev[i + 1] = i end
eq(#L.Chain(50, ctx), 51, "walks at most 25 steps each way")
local done = function(i) return i == 1 end
eq(L.StepState(2, 2, done), "current", "the current step wins"); eq(L.StepState(1, 2, done), "done"); eq(L.StepState(3, 2, done), "todo")
eq(L.StepState(1, 1, done), "done", "completion takes priority over the selected step")
local source = { { id = 1, name = "A", state = "done" }, { id = 2, name = "B", state = "current" }, { id = 3, name = "C", state = "todo" } }
local moved = L.ChainAt(source, 3, done)
eq(moved[1].state, "done"); eq(moved[2].state, "todo"); eq(moved[3].state, "current", "ChainAt moves the current step")
eq(moved[2].name, "B", "and keeps the names"); eq(source[2].state, "current", "the source chain is not changed")
local reps = { [1] = 100, [2] = 150, [3] = 25 }
local lossesOf = { [3] = { { id = 92, amount = 100 } } }
prev, nxt, names = { [2] = 1, [3] = 2 }, { [1] = 2, [2] = 3 }, { [1] = "A", [2] = "B", [3] = "C" }
ctx.rep = function(i) return reps[i], lossesOf[i] end
c = L.Chain(2, ctx)
eq(c[1].rep, 100, "steps carry their rep"); eq(c[3].rep, 25); eq(c[3].losses[1].id, 92, "and their losses")
eq(L.ChainAt(c, 3, done)[3].losses[1].amount, 100, "ChainAt keeps the losses"); eq(L.ChainAt(c, 3, done)[1].rep, 100, "and the rep")
ctx.rep = nil
eq(L.Chain(2, ctx)[1].rep, nil, "without a rep lookup steps have no rep")
local mixed = {
    { id = 1, rep = 100, state = "done" }, { id = 2, rep = 150, state = "current" }, { id = 3, rep = nil, state = "todo" },
    { id = 4, rep = 0, state = "todo" }, { id = 5, rep = -50, state = "todo" },
    { id = 6, rep = 25, losses = { { id = 92, amount = 100 } }, state = "todo" },
}
local remaining, total, doneCount, count, unknown = L.ChainRep(mixed, done)
eq(remaining, 125, "remaining: not completed steps, current included, own loss subtracted, other losses ignored")
eq(total, 225, "total: every step with data"); eq(doneCount, 1); eq(count, 6); eq(unknown, 1, "a step without data counts 0 and is named")
local fromOutside = { L.ChainRep(L.ChainAt(mixed, 4, done), done) }
eq(table.concat(fromOutside, ","), "125,225,1,6,1", "an outside step's record gives the row's numbers")
local allDone = { L.ChainRep(mixed, function() return true end) }
eq(allDone[1], 0, "a finished chain has nothing left"); eq(allDone[3], 6)

local head = { id = 10, name = "Head", state = "current" }
local doneBranch = { id = 13, name = "Finished branch", state = "done" }
local first = { id = 10, canStart = true, chain = { head, { id = 11, state = "todo" }, { id = 12, state = "todo" } } }
local second = { id = 14, chain = { head, doneBranch, { id = 14, state = "todo" } } }
local records = { [10] = first, [14] = second }
local folded, memberOf = L.FoldChains({ first, second }, function(id) return records[id] end)
eq(#folded, 1); eq(memberOf[13], 10, "completed branch belongs to the active chain")
eq(#first.entry.also, 2); eq(first.entry.also[1].state, "done"); eq(first.entry.also[2].state, "todo")
