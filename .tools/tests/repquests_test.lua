local fx = assert(loadfile(".tools/tests/fixtures/repfinder_questie.lua"))()
local db = {
    [201] = { name = "Daily Pouches", reputationReward = { { 576, 50 } }, specialFlags = 1, objectives = { nil, nil, { { 21377 }, { 21377 }, { 21378 } } } },
    [202] = { name = "Once", reputationReward = { { 576, 50 } }, specialFlags = 0 },
    [203] = { name = "No rep", reputationReward = { { 576, 0 } }, specialFlags = 1 },
    [204] = { name = "Wrong race", reputationReward = { { 576, 50 } }, specialFlags = 1 },
    [205] = { name = "Capped", reputationReward = { { 909, 25 } }, specialFlags = 1, requiredMaxRep = { 909, 500 } },
    [206] = { name = "Gated", reputationReward = { { 609, 25 } }, specialFlags = 1, requiredMinRep = { 609, 21000 } },
    [207] = { name = "Other faction cap", reputationReward = { { 909, 25 } }, specialFlags = 1, requiredMaxRep = { 576, 9 } },
    [208] = { name = "Writ", reputationReward = { { 2586, 25 } }, specialFlags = 1 },
    [209] = { name = "Not live", reputationReward = { { 529, 25 } }, specialFlags = 1 },
    [9100] = { name = "Not live", reputationReward = { { 529, 25 } }, specialFlags = 1 },
    [211] = { name = "Both caps", reputationReward = { { 909, 25 } }, specialFlags = 1, requiredMaxRep = { 909, 700 } },
    [212] = { name = "Min fix", reputationReward = { { 609, 25 } }, specialFlags = 1 },
    [210] = { name = "Fix capped", reputationReward = { { 609, 25 } }, specialFlags = 1 },
}
local h = fx.Install(db, { [204] = 6 })
addon("Core/Reputation.lua"); addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Features/RepFinder/Data/Factions.lua"); addon("Features/RepFinder/Data/QuestFixes.lua")
for _, f in ipairs({ "Standing", "Requirements", "Chains", "Grouping", "PostRace" }) do addon("Features/RepFinder/Logic/" .. f .. ".lua") end
addon("Features/RepFinder/Givers.lua"); addon("Features/RepFinder/IndexCache.lua"); addon("Features/RepFinder/Questie.lua"); addon("Features/RepFinder/Professions.lua"); addon("Features/RepFinder/RepQuests.lua")
local R = ns.RepFinder
R.Connect(_G.QuestieLoader)
ns.Data.RepQuestFixes = { [210] = { maxRep = { 609, 3000 } }, [211] = { maxRep = { 576, 1 } }, [212] = { minRep = { 609, 9000 } } }

eq(#ns.RepQuests.Repeatables(576), 0, "no index yet")
eq(ns.RepQuests.HandIn(201), nil, "no hand-in lookup without an index")
local ready = 0
R.index = nil
eq(ns.RepQuests.HasIndex(), false, "no index before the build")
ns.RepQuests.Ensure(function() ready = ready + 1 end)
h.Flush()
eq(ready, 1, "Ensure calls back once the index is built")
eq(ns.RepQuests.HasIndex(), true, "an index after it")
ns.RepQuests.Ensure(function() ready = ready + 1 end)
eq(ready, 2, "Ensure calls back at once with an index")

local caught = {}
local realHandler = _G.geterrorhandler
_G.geterrorhandler = function() return function(err) caught[#caught + 1] = err end end
R.index = nil
ns.RepQuests.Ensure(function() error("first waiter fails") end)
ns.RepQuests.Ensure(function() ready = ready + 1 end)
h.Flush()
eq(ready, 3, "an erroring waiter does not stop the next one")
eq(#caught, 1); ok(tostring(caught[1]):find("first waiter fails", 1, true), "the error reaches the error handler")
_G.geterrorhandler = realHandler

local list = ns.RepQuests.Repeatables(576)
eq(#list, 1, "quest 204 is not listed: the player's race cannot take it"); eq(list[1].id, 201); eq(list[1].rep, 50); eq(list[1].items[1], 21377); eq(#list[1].items, 2, "duplicate items collapse"); eq(list[1].items[2], 21378); eq(list[1].maxRep, nil); eq(list[1].minRep, nil)
eq(ns.RepQuests.Repeatables(909)[1].maxRep, 500)
eq(#ns.RepQuests.Repeatables(909), 3); eq(ns.RepQuests.Repeatables(909)[2].maxRep, nil, "a cap on another faction is ignored")
eq(ns.RepQuests.Repeatables(909)[3].maxRep, 700, "a fix for another faction falls back to Questie")
local gated = ns.RepQuests.Repeatables(609)
eq(gated[1].id, 206); eq(gated[1].minRep, 21000); eq(gated[2].id, 210); eq(gated[2].maxRep, 3000, "a maxRep fix applies")
eq(gated[3].id, 212); eq(gated[3].minRep, 9000, "a minRep fix reaches Repeatables")
eq(#ns.RepQuests.Repeatables(2586), 0, "noQuests faction")
eq(#ns.RepQuests.Repeatables(529), 1, "a notLive id is dropped"); eq(ns.RepQuests.Repeatables(529)[1].id, 209)

local printed = {}
local realPrint = _G.print
_G.print = function(msg) printed[#printed + 1] = msg end
local pointers = h.modules.QuestieDB.QuestPointers
h.modules.QuestieDB.QuestPointers = nil
R.index, R.notice = nil, nil
local quiet = 0
eq(ns.RepQuests.Ensure(function() quiet = quiet + 1 end, true), false, "a quiet Ensure reports that Questie is still loading")
eq(#printed, 0, "without printing the Rep Finder's notice"); eq(R.notice, nil, "or setting it")
eq(ns.RepQuests.Ensure(function() quiet = quiet + 1 end), false)
eq(#printed, 1, "a plain Ensure still prints it"); ok(R.notice ~= nil)
h.modules.QuestieDB.QuestPointers = pointers
_G.Questie = { started = false }
eq(ns.RepQuests.Ensure(function() quiet = quiet + 1 end, true), false, "pointers alone are not enough while Questie is still starting")
ok(not R.building, "no build from a half-loaded database")
_G.Questie.started = true
eq(ns.RepQuests.Ensure(function() quiet = quiet + 1 end, true), true, "a quiet Ensure starts the build once Questie is ready")
_G.Questie = nil
h.Flush()
eq(quiet, 1, "and calls back"); ok(R.index ~= nil); eq(#printed, 1, "printing nothing")
eq(ns.RepQuests.Ensure(function() quiet = quiet + 1 end, true), true); eq(quiet, 2)
_G.print = realPrint

R.index = nil
local noQuestie = 0
R.Connect({ ImportModule = function() end })
ns.RepQuests.Ensure(function() noQuestie = noQuestie + 1 end)
eq(noQuestie, 0, "Ensure without Questie does not call back")
