local timers = {}
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function Run()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
addon("Core/Questie.lua")
_G.Questie = nil
eq(ns.QuestieLoaded(), false); eq(ns.QuestieReady(), false)
_G.Questie = { started = false }
eq(ns.QuestieLoaded(), true); eq(ns.QuestieReady(), false, "loaded but not started")
local calls, shown = {}, true
ns.OnQuestieReady("a", function() calls[#calls + 1] = "a" end)
ns.OnQuestieReady("b", function() calls[#calls + 1] = "b" end, function() return shown end)
ns.OnQuestieReady("a", function() calls[#calls + 1] = "a2" end)
eq(#timers, 1, "one shared wait")
Run()
eq(#calls, 0); eq(#timers, 1, "the wait goes on while Questie starts")
shown = false
Run()
eq(#timers, 1, "a waiter that stops waiting is dropped, the others keep the wait")
_G.Questie.started = true
Run()
eq(table.concat(calls, ","), "a2", "the latest fn per key runs once Questie is ready")
eq(#timers, 0, "and the wait stops")
