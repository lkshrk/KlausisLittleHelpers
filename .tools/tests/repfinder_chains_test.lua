addon("Features/RepFinder/Logic/Chains.lua")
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
