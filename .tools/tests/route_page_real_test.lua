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
local add, list = page.byName.add, page.byName.stops
local function Line(key)
    for _, row in ipairs(add.rows) do if row:IsShown() and row.src.key == key then return row end end
end
local function Said() return fx.hubFx.calls.printed[#fx.hubFx.calls.printed] end
local function Summary() return (page.band.summary:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

stops.quests = { Stop(1), Stop(2), Stop(3) }
ns.RoutePage.Update()
eq(Line("quests").value:GetText(), "+3", "the count is what an add would plan now")
eq(Line("quests").addTool:IsEnabled(), true)
eq(Summary(), "No route yet" .. ns.UI.Style.SEP .. "3 stops ready from 1 source", "the band names the ready stops")
fx.env.Fire(Line("quests").addTool, "OnClick"); fx.env.RunTimers()
eq(RP.LegCount(), 3, "Add plans the source into a real route"); eq(#page.stopRows, 3, "and the page draws its stops")
ok(Said():find("^Route to 3 turn%-ins"), "the plan message is printed: " .. tostring(Said()))
eq(Line("quests").value:GetText(), "", "routed stops no longer count: the row says they are held")
eq(Line("quests").addTool:IsShown(), false, "so Add is hidden"); eq(Line("quests").note:GetText(), "3 in route")
eq(list.count:GetText(), "3", "the Stops panel counts the route")
ok(Summary():find("^Stop 1 of 3"), "the band names the stop: " .. Summary())
eq(list.footerText:GetText(), "Right-click a stop to skip it.", "the footer leaves the time to the band")

do
    local count, tally = Mix.Count, {}
    Mix.Count = function(key) tally[key] = (tally[key] or 0) + 1; return count(key) end
    RP.PointAt(fx.legs[2]); fx.env.RunTimers()
    Mix.Count = count
    local n = 0
    for key, c in pairs(tally) do n = n + 1; eq(c, 1, key .. ": one count per route event") end
    ok(n >= 2, "every source counted: " .. n)
end

stops.writs = { Stop(10) }
ns.RoutePage.Update()
fx.env.Fire(Line("writs").addTool, "OnClick"); fx.env.RunTimers()
eq(RP.LegCount(), 4, "a second source adds to the route"); ok(Said():find("^Route to 4 stops"), "a mixed route counts stops: " .. tostring(Said()))
eq(list.refreshTip, "Route your stops again.", "and Refresh names stops")

stops.quests = { Stop(1), Stop(3), Stop(4) }
fx.env.Fire(list.refreshTool, "OnClick"); fx.env.RunTimers()
local ids = {}
for _, leg in ipairs(ns.RouteState.legs) do for _, id in ipairs(leg.stop.questIds) do ids[#ids + 1] = id end end
table.sort(ids)
eq(table.concat(ids, ","), "1,3,4,10", "Refresh replans every source from scratch"); eq(#page.stopRows, 4)

fx.env.Fire(page.stopRows[1], "OnClick", "RightButton")
eq(RP.LegCount(), 3, "a right-click skips a stop through the real planner")

for _ = 1, 3 do
    local open
    for _, row in ipairs(page.stopRows) do if not row.done then open = open or row end end
    fx.env.Fire(open, "OnClick", "RightButton")
end
eq(RP.LegCount(), 0, "skipping every stop ends the route")
ok(Summary():find("Route complete", 1, true) == 1, "the band says the route is complete")
eq(page.byName.current.title:GetText(), "Start", "the card turns into the Start card after finishing")
ok(Summary():find("Refresh routes", 1, true), "the band keeps the finished text")

stops.quests = {}
for i = 1, 27 do stops.quests[i] = Stop(100 + i) end
stops.writs = {}
ns.RoutePage.Update()
fx.env.Fire(Line("quests").addTool, "OnClick"); fx.env.RunTimers()
eq(RP.LegCount(), 25, "a long source is capped at 25 stops"); eq(Mix.LeftOut(), 2)
eq(list.footerText:GetText(), "25-stop limit" .. ns.UI.Style.SEP .. "2 stops left out", "the footer says how many the cap left out")
eq(add.count:GetText(), "full", "and the Add panel is full")
fx.Done()
