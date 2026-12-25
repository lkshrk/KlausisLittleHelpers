ns.UI = {}
ns.RoutePlanner = {}
local arrow
ns.RouteState = { legs = {} }
ns.RouteWaypoints = { ArrowLeg = function() return arrow end }
addon("Features/TurnInRoute/RouteProgress.lua")
local RP, St = ns.RoutePlanner, ns.RouteState

eq(RP.Progress(), nil, "no legs, no progress")
St.legs[1] = { number = 1, done = true, stop = { name = "A" }, steps = { { kind = "flight" } }, time = 60 }
St.legs[2] = { number = 2, stop = { name = "Bo" }, steps = { { kind = "flight" }, { kind = "boat", passed = true }, { kind = "hearth" } }, time = 120 }
St.legs[3] = { number = 3, stop = { name = "C" }, steps = { { kind = "boat" } }, time = 300 }
local p = RP.Progress()
eq(p.done, 1); eq(p.total, 3); eq(p.left, 2); eq(p.seconds, 420); eq(p.flights, 1); eq(p.boats, 1); eq(p.current, St.legs[2])
eq(p.index, 2)
arrow = St.legs[3]; eq(RP.Progress().current, St.legs[3]); eq(RP.Progress().index, 3)
arrow = St.legs[1]; eq(RP.Progress().current, St.legs[2], "a done leg under the arrow is not current")
St.legs[3].time = nil; eq(RP.Progress().seconds, nil, "one unknown time leaves the total open")
for _, leg in ipairs(St.legs) do leg.done = true end
eq(RP.Progress().current, nil, "every stop done: no current leg")
for i = 1, 3 do St.legs[i] = nil end
for n = 3, 5 do St.legs[#St.legs + 1] = { number = n, stop = { name = "L" .. n }, steps = {}, time = 600 } end
arrow = nil
eq(RP.Progress().index, 3, "restored legs numbered 3 to 5 keep their numbers"); eq(RP.Progress().total, 5)
arrow = St.legs[3]; eq(RP.Progress().index, 5)
