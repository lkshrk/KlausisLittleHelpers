local Build = setfenv(assert(loadfile(".tools/tests/route_page_fixture.lua")), getfenv(1))()

local fx = Build({ real = true })
local page, RP, Mix = fx.page, ns.RoutePlanner, ns.RouteMix
local function Stop(id, x) return { name = "S" .. id, mapID = 1, x = x or id / 1000, y = 0.2, quests = { "Q" .. id }, questIds = { id } } end
local stops, done = {}, {}
local function Source(key, title, order)
    RP.RegisterSource(key, { title = title, order = order, refresh = true, collect = function() return stops[key] or {} end,
        done = function(id) return done[id] == true end,
        count = function() return Mix.NewStops(key, stops[key] or {}) end })
end
Source("quests", "Quests", 1); Source("writs", "Writs", 2)
local function Line(key)
    for _, line in ipairs(page.lines) do if line:IsShown() and line.key == key then return line end end
end
local function Said() return fx.hubFx.calls.printed[#fx.hubFx.calls.printed] end

stops.quests = { Stop(1), Stop(2), Stop(3) }
ns.RoutePage.Update()
eq(Line("quests").countText:GetText(), "3", "the count is what an add would plan now")
eq(Line("quests").add:IsEnabled(), true)
fx.env.Fire(Line("quests").add, "OnClick"); fx.env.RunTimers()
eq(RP.LegCount(), 3, "Add plans the source into a real route"); eq(#page.view.rows, 3, "and the page draws its stops")
ok(Said():find("^Route to 3 turn%-ins"), "the plan message is printed: " .. tostring(Said()))
eq(Line("quests").countText:GetText(), "0", "routed stops no longer count")
eq(Line("quests").add:IsEnabled(), false, "so Add is inactive")
ok(page.summary:GetText():find("3 stops left", 1, true), page.summary:GetText())

stops.writs = { Stop(10) }
ns.RoutePage.Update()
fx.env.Fire(Line("writs").add, "OnClick"); fx.env.RunTimers()
eq(RP.LegCount(), 4, "a second source adds to the route"); ok(Said():find("^Route to 4 stops"), "a mixed route counts stops: " .. tostring(Said()))
eq(page.refreshTip, "Route your stops again.", "and Refresh names stops")

stops.quests = { Stop(1), Stop(3), Stop(4) }
fx.env.Fire(page.refresh, "OnClick"); fx.env.RunTimers()
local ids = {}
for _, leg in ipairs(ns.RouteState.legs) do for _, id in ipairs(leg.stop.questIds) do ids[#ids + 1] = id end end
table.sort(ids)
eq(table.concat(ids, ","), "1,3,4,10", "Refresh replans every source from scratch"); eq(#page.view.rows, 4)

fx.Ctrl(true)
fx.env.Fire(page.view.rows[1], "OnClick")
fx.Ctrl(false)
eq(RP.LegCount(), 3, "Ctrl+click skips a stop through the real planner"); eq(#page.view.rows, 3)

for _ = 1, 3 do fx.Ctrl(true); fx.env.Fire(page.view.rows[1], "OnClick"); fx.Ctrl(false) end
eq(RP.LegCount(), 0, "skipping every stop ends the route")
ok(page.empty:IsShown(), "the empty state shows"); eq(page.empty.heading:GetText(), "Route complete.", "the finished heading")
ok(page.note:GetText():find("Refresh routes", 1, true), "with the finished text: " .. tostring(page.note:GetText()))

stops.quests = {}
for i = 1, 27 do stops.quests[i] = Stop(100 + i) end
stops.writs = {}
ns.RoutePage.Update()
fx.env.Fire(Line("quests").add, "OnClick"); fx.env.RunTimers()
eq(RP.LegCount(), 25, "a long source is capped at 25 stops"); eq(Mix.LeftOut(), 2)
eq(page.leftOut:GetText(), " - 2 left out", "the page says how many the cap left out")
fx.Done()
