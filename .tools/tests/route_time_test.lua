assert(setfenv(assert(loadfile(".tools/tests/routewiring_fixture.lua")), getfenv(1)))()
local RP, St = ns.RoutePlanner, ns.RouteState
ns.UI.Minutes = function(m) return m < 60 and m .. " min" or ("%dh %02dm"):format(math.floor(m / 60), m % 60) end
ns.UI.FormatNumber = function(n) return tostring(n) end
ns.UI.Plural = function(n, one, many) return n == 1 and one or many end
local function CharData() return charStore.turnInRoute end
local function Flush() while #timers > 0 do table.remove(timers, 1)() end end
local function ClearLegs() for i = #St.legs, 1, -1 do St.legs[i] = nil end end
local function Start() return Point("start", "Start", 0.1, 0.1) end
local nextQuest = 0
local function Leg(name, seconds)
    nextQuest = nextQuest + 1
    local stop = Point("stop", name, 0.2 + nextQuest / 100, 0.5)
    stop.quests, stop.questIds = { "Q" .. nextQuest }, { 100 + nextQuest }
    return { stop = stop, steps = {}, time = seconds }
end
local function HubRunning() return ns.features.TurnInRoute.hub.running() end

local plan = { start = Start(), route = { Leg("Salfa", 240), Leg("Grazle", 360), Leg("Ogtinc", 180) } }
RP.Start(plan)
eq(St.legs[1].time, 240, "Start keeps the planned time"); eq(St.legs[3].time, 180)
St.Save()
local saved = CharData().route
eq(saved.legs[2].time, 360, "Save writes it")
ClearLegs(); RP.Restore(); Flush()
eq(St.legs[2].time, 360, "Restore reads it back")
local p = RP.Progress()
eq(p.seconds, 780); eq(p.allSeconds, 780); eq(p.total, 3); eq(p.index, 1)
RP.SkipLeg(St.legs[1])
p = RP.Progress(); eq(p.done, 1); eq(p.index, 2); eq(p.seconds, 540); eq(p.allSeconds, 780)
St.Save(); ClearLegs(); RP.Restore(); Flush()
p = RP.Progress(); eq(p.total, 3, "after a reload the total still counts the done stop"); eq(p.done, 1); eq(p.index, 2)
saved = CharData().route; for _, leg in ipairs(saved.legs) do leg.time = nil end
ClearLegs(); RP.Restore(); Flush()
eq(RP.Progress().seconds, nil, "a legacy route has no minutes"); eq(RP.Progress().allSeconds, nil)
eq(RP.HubCell().detail, "2 stops left", "the Today cell falls back to stops")
saved.legs[1].time = "x"; ClearLegs(); RP.Restore(); Flush(); eq(St.legs[1].time, nil, "a non-number time is dropped")
plan.route[1].time = 1 / 0; RP.Start(plan); eq(St.legs[1].time, nil, "an infinite time is dropped")
RP.Start({ start = Start(), route = { Leg("Salfa", 240), Leg("Grazle", 1440) } })
eq(RP.HubCell().detail, "28 min left", "the Today Route cell lights up")
eq(HubRunning().value, "28 min", "and the Route running entry")
RP.Start({ start = Start(), route = { Leg("Salfa", 1e308), Leg("Grazle", 1e308) } })
eq(St.legs[1].time, nil, "a huge time is dropped on Start")
eq(RP.Progress().seconds, nil)
St.Save(); saved = CharData().route; saved.legs[1].time = 1e308; saved.legs[2].time = 1e308
ClearLegs(); RP.Restore(); Flush()
eq(St.legs[1].time, nil, "a huge time is dropped on Restore")
ok(pcall(RP.HubCell, RP), "the cell survives it")
RP.Start({ start = Start(), route = { Leg("Salfa", 0), Leg("Grazle", 0) } })
eq(RP.Progress().seconds, 0); eq(RP.HubCell().detail, "1 min left", "zero seconds read as a minute")
eq(HubRunning().value, "1 min")
ClearLegs(); St.legs[1] = { number = 1, stop = { name = "A" }, steps = {} }; St.legs[2] = { number = 1, stop = { name = "B" }, steps = {} }
St.legs[3] = { number = 1, stop = { name = "C" }, steps = {} }
p = RP.Progress(); eq(p.total, 3, "duplicate numbers never make done negative"); eq(p.done, 0)
Cleanup()
