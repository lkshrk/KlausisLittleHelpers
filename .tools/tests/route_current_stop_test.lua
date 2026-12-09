local Build = setfenv(assert(loadfile(".tools/tests/route_page_fixture.lua")), getfenv(1))()

local fx = Build({ atlases = "all" })
local env, UI, Mix, RP = fx.env, ns.UI, ns.RouteMix, fx.rp
local SEP = UI.Style.SEP
local calls = fx.calls

local tip = {}
local realLines, realTip = UI.ShowLinesTooltip, UI.ShowTooltip
UI.ShowLinesTooltip = function(owner, lines) tip.lines, tip.text = lines, nil; return realLines(owner, lines) end
UI.ShowTooltip = function(owner, text) tip.lines, tip.text = nil, text; return realTip(owner, text) end
local function Hover(f) tip.lines, tip.text = nil, nil; env.Fire(f, "OnEnter") end
local function Leave(f) env.Fire(f, "OnLeave") end
local function TipTitle() return tip.lines and tip.lines[1] and tip.lines[1].left end
local function TipLine(i) return tip.lines and tip.lines[i + 1] and tip.lines[i + 1].left end

local cur = UI.Panel(fx.page, { slot = { 0, 8, 0, 4 } })
ns.RouteCurrentStop.Parts(cur)
ok(not cur.banner:IsShown() and not cur.head:IsShown() and not cur.cols:IsShown() and not cur.items:IsShown(), "Next stop parts start hidden")
local height
local function Redraw()
    local view = RP.View()
    if view.state == "active" then
        height = ns.RouteCurrentStop.Fill(cur, view, RP.Progress())
    else
        height = ns.RouteCurrentStop.FillStart(cur, view)
    end
end
local function Height() return height end
local function ToolOf(panel, key)
    for _, t in ipairs(panel.tools) do
        if t.key == key then return t end
    end
end
local function Tool(key) return ToolOf(cur, key).button end
local function ToolShown(key) local t = ToolOf(cur, key); return t ~= nil and not t.hidden end
local function Named(fs)
    for _, name in ipairs({ "grey", "white", "gold", "warn" }) do
        local r, g, b = UI.Style.Color(name)
        local c = fs.textColor
        if c and c[1] == r and c[2] == g and c[3] == b then return name end
    end
end

local function Flight(from, to, passed)
    return { kind = "flight", from = { name = from }, to = { name = to }, passed = passed }
end

local function SetStop(ids, titles, keys)
    local stop = fx.legs[3].stop
    stop.questIds, stop.quests, stop.sourceKeys, stop.levels = ids, titles, keys, {}
    for i in ipairs(ids) do stop.levels[i] = false end
end

local function Typical()
    fx.SetLegs(9)
    fx.legs[1].done, fx.legs[2].done = true, true
    fx.Arrow(3)
    local leg = fx.legs[3]
    leg.stop.name, leg.stop.zone, leg.time = "Salfa", "Timbermaw Hold", 240
    leg.steps = { Flight("Everlook", "Talonbranch Glade", true), Flight("Talonbranch Glade", "Talrendis Point") }
    SetStop({ 301, 302 }, { "Deadwood Ritual Totem", "Salt of the Earth" }, { "repitems", "quests" })
    fx.routed[301] = { items = { { itemID = 21377, need = 10 }, { itemID = 21383, need = 5 } }, faction = 576 }
    fx.items[21377] = { name = "Deadwood Headdress Feather", count = 14 }
    fx.items[21383] = { name = "Winterfall Spirit Beads", count = 3 }
end

local function SetQuests(n)
    local ids, titles, keys = {}, {}, {}
    for i = 1, n do ids[i], titles[i], keys[i] = i, "Quest " .. i, "quests" end
    SetStop(ids, titles, keys)
end
local function WritStop() SetStop({ 401 }, { "Writ" }, { "writs" }) end
local function LogTurnIn(objectives)
    SetStop({ 501 }, { "Thick Hides" }, { "quests" })
    fx.objectives[501] = objectives
end

local settings = ns.GetSettings("TurnInRoute")
settings.useHearth, settings.useTeleports = true, true

Typical(); Redraw()

eq(cur.title:GetText(), "Next stop")
eq(cur.head.name:GetText(), "Salfa")
eq(cur.head.line2:GetText(), "Timbermaw Hold" .. SEP .. "2 quests" .. SEP .. "4 min")
eq(cur.head.line3:GetText(), "2 of 9 stops done")
eq(cur.head.bar:IsShown(), true); eq(cur.head.bar.frac, 2 / 9)
eq(cur.head.icon:IsShown(), true)
eq(cur.cols.left.heading:GetText(), "Getting there")
local left = cur.cols.left.lines
eq(left[1]:GetText(), "Fly to Talonbranch Glade"); eq(left[1].iconName, "done"); eq(Named(left[1].text), "grey")
eq(left[2]:GetText(), "Fly to Talrendis Point"); eq(left[2].iconName, "flightmaster"); eq(Named(left[2].text), "white")
Hover(left[2]); eq(TipTitle(), "Fly to Talrendis Point"); eq(TipLine(1), "From Talonbranch Glade"); Leave(left[2])
eq(left[3]:GetText(), "Go to Salfa"); eq(left[3].iconName, "mapPin")
eq(cur.cols.right.heading:GetText(), "At this stop")
local right = cur.cols.right.lines
eq(right[1]:GetText(), "Deadwood Ritual Totem", "a quest line is the bare title"); eq(right[2]:GetText(), "Salt of the Earth")
Hover(right[1]); eq(TipTitle(), "Deadwood Ritual Totem"); eq(TipLine(1), "Hand in at Salfa", "the verb is in the tooltip")
ok(tip.lines[1].gold and not tip.lines[2].grey, "a data tooltip: gold title, white verb line"); Leave(right[1])
Hover(right[2]); eq(TipLine(1), "Turn in at Salfa"); Leave(right[2])
eq(right[1].iconName, "questActive"); eq(right[3]:IsShown(), false)
eq(cur.items.label:GetText(), "Items for this stop")
eq(cur.items.entries[1].label:GetText(), "Deadwood Headdress Feather"); eq(cur.items.entries[2].label:GetText(), "Winterfall Spirit Beads")
eq(cur.items.entries[1].count:GetText(), "14/10"); eq(cur.items.entries[2].count:GetText(), "3/5")
eq(cur.items.entries[3], nil)
eq(#cur.facts, 0)

eq(Height(cur), 221); ok(cur:BodyHeight() - 221 <= 80)
local L = UI.Layout
local colW = math.floor((cur:BodyWidth() - UI.Grid.GUTTER) / 2)
for _, col in ipairs({ cur.cols.left, cur.cols.right }) do
    for _, line in ipairs(col.lines) do
        if line:IsShown() then
            eq(line:GetWidth(), colW, "a line is as wide as its column on the first draw")
            eq(line.text:GetWidth(), colW - 18, "its text leaves the icon room on the first draw")
            ok(not UI.IsCut(line.text), line:GetText() .. " is whole on the first draw")
        end
    end
end
eq(cur.head.name:GetWidth() > 1, true); eq(cur.items.label:GetWidth(), cur:BodyWidth())
eq(cur.head.rule:IsShown(), true); eq(cur.head.rule.points[1][1], "BOTTOMLEFT"); eq(cur.head.rule:GetHeight(), 1)
eq(#cur.rows, 3); eq(cur.rows[1], cur.head); eq(cur.rows[2], cur.cols); eq(cur.rows[3], cur.items)
eq(cur.head:GetHeight(), 58); eq(cur.cols:GetHeight(), 96); eq(cur.items:GetHeight(), 59)
eq(-cur.cols.points[1][5], 58 + L.ROW_GAP); eq(-cur.items.points[1][5], 58 + 96 + 2 * L.ROW_GAP)
eq(cur.cols.left:GetWidth(), colW); eq(cur.cols.right.points[1][4], colW + UI.Grid.GUTTER)
eq(cur.items.entries[2].points[1][4] - cur.items.entries[1].points[1][4], cur.items.entries[1]:GetWidth() + UI.Grid.GUTTER)

eq(ToolShown("pin"), true); eq(ToolShown("skip"), true)
Hover(Tool("pin")); eq(TipTitle(), "Point the TomTom arrow here"); eq(TipLine(1), "Follow the remaining route steps to Salfa.")
eq(TipLine(2), nil, "no final coordinates or planned leg time presented as the current guidance target")
Leave(Tool("pin"))
Hover(Tool("skip")); eq(TipTitle(), "Skip this stop"); eq(TipLine(1), "Salfa"); Leave(Tool("skip"))

SetQuests(4); Redraw(); eq(cur.cols.right.lines[4]:GetText(), "Quest 4", "four quests fit")
SetQuests(5); Redraw(); eq(cur.cols.right.lines[4]:GetText(), "+2 more"); eq(Named(cur.cols.right.lines[4].text), "grey")
eq(cur.cols.right.lines[3]:GetText(), "Quest 3")
Hover(cur.cols.right.lines[4]); eq(TipTitle(), "At this stop"); eq(TipLine(1), "Turn in: Quest 4"); eq(TipLine(2), "Turn in: Quest 5"); eq(TipLine(3), nil)
ok(tip.lines[1].gold and not tip.lines[2].grey, "a data tooltip: gold subject, white lines")
Leave(cur.cols.right.lines[4])
eq(cur.head.line2:GetText(), "Timbermaw Hold" .. SEP .. "5 quests" .. SEP .. "4 min")

fx.Paused(true); Redraw(); eq(cur.banner:GetText(), "Paused until you leave the instance"); eq(Named(cur.banner.text), "warn")
eq(ToolShown("pin"), false); eq(Height(cur), 245); eq(cur.rows[1], cur.banner)
Tool("skip"):Click(); eq(calls.skip[1].number, 3); fx.Paused(false); Redraw(); Tool("pin"):Click(); eq(calls.point[1].number, 3)
eq(cur.banner:IsShown(), false, "the banner leaves with the pause"); eq(Height(cur), 221)

fx.legs[3].time = nil; Redraw(); eq(cur.head.line2:GetText(), "Timbermaw Hold" .. SEP .. "5 quests", "no minutes without a time")
fx.legs[3].time = 20; Redraw(); eq(cur.head.line2:GetText(), "Timbermaw Hold" .. SEP .. "5 quests" .. SEP .. "1 min", "at least a minute")
fx.legs[3].time = 240

WritStop(); Redraw(); eq(cur.items.label:GetText(), "No items needed at this stop."); eq(cur.items.entries[1]:IsShown(), false)
eq(cur.head.line2:GetText(), "Timbermaw Hold" .. SEP .. "1 quest" .. SEP .. "4 min")
LogTurnIn({ { text = "Thick Leather", numRequired = 8, numFulfilled = 3 } }); Redraw(); eq(cur.items.entries[1].count:GetText(), "3/8"); eq(cur.items.entries[1].iconName, "itemUnknown")
eq(cur.items.entries[1].label:GetText(), "Thick Leather"); eq(cur.items.label:GetText(), "Items for this stop")
LogTurnIn({ { text = "Thick Leather: 3/8", numRequired = 8, numFulfilled = 3 } }); Redraw()
eq(cur.items.entries[1].label:GetText(), "Thick Leather", "the objective's count is not part of the name")

local function Texts(col)
    local out = {}
    for _, line in ipairs(col.lines) do if line:IsShown() then out[#out + 1] = line:GetText() end end
    return table.concat(out, "|")
end
local function Steps(n, passed)
    local steps = {}
    for i = 1, n do steps[i] = Flight("P" .. i, "P" .. (i + 1), i <= passed) end
    fx.legs[3].steps = steps
end

Typical(); fx.legs[3].stop.hint = "Inside the tunnel."; Redraw()
eq(left[3]:GetText(), "Inside the tunnel."); eq(Named(left[3].text), "white"); eq(left[3].iconName, "info")
eq(left[4]:GetText(), "Go to Salfa", "the walk line stays after the hint"); eq(left[2]:GetText(), "Fly to Talrendis Point")
fx.legs[3].steps[3] = Flight("Talrendis Point", "Everlook"); Redraw()
eq(Texts(cur.cols.left), "Fly to Talrendis Point|+2 more|Inside the tunnel.|Go to Salfa", "the next step stays, passed and later fold")
Hover(left[2]); eq(TipTitle(), "Getting there"); eq(TipLine(1), "Fly Everlook to Talonbranch Glade"); eq(TipLine(2), "Fly Talrendis Point to Everlook"); eq(TipLine(3), nil)
Leave(left[2])
fx.legs[3].stop.hint = nil
Steps(5, 3); Redraw(); eq(Texts(cur.cols.left), "+3 more|Fly to P5|Fly to P6|Go to Salfa", "passed steps fold first")
Steps(5, 1); Redraw(); eq(Texts(cur.cols.left), "Fly to P3|Fly to P4|+3 more|Go to Salfa")
Steps(4, 2); Redraw(); eq(Texts(cur.cols.left), "+2 more|Fly to P4|Fly to P5|Go to Salfa")
Steps(5, 1); fx.legs[3].steps[2].passed = true; fx.legs[3].steps[3].passed = true; Redraw()
eq(Texts(cur.cols.left), "+3 more|Fly to P5|Fly to P6|Go to Salfa")
Steps(3, 0); Redraw(); eq(Texts(cur.cols.left), "Fly to P2|Fly to P3|Fly to P4|Go to Salfa", "three steps fit without a hint")
Steps(3, 3); fx.legs[3].stop.hint = "Inside."; Redraw(); eq(Texts(cur.cols.left), "+2 more|Fly to P4|Inside.|Go to Salfa", "the latest passed step stays")
Steps(3, 1); Redraw(); eq(Texts(cur.cols.left), "Fly to P3|+2 more|Inside.|Go to Salfa"); eq(left[1].iconName, "flightmaster")
local Fold = ns.RouteStopColumns.Fold
local function Labels(list) local out = {} for i, e in ipairs(list) do out[i] = e.text end return table.concat(out, ",") end
local E = { { text = "a" }, { text = "b" }, { text = "c" }, { text = "d" } }
eq(Labels(Fold(E, 4, 1)), "a,b,c,d"); eq(Labels(Fold(E, 3, 1)), "a,b,+2 more"); eq(Labels(Fold(E, 2, 5)), "+3 more,d")
eq(Labels(Fold(E, 3, 3)), "+2 more,c,d"); eq(Labels(Fold(E, 3, 2)), "b,c,+2 more")
Typical(); Redraw()

local function RepItems(n)
    local list = {}
    for i = 1, n do
        list[i] = { itemID = 9000 + i, need = 5 }
        fx.items[9000 + i] = { name = "Item " .. i, count = i }
    end
    fx.routed[301].items = list
end
RepItems(4); Redraw()
eq(cur.items.entries[1].label:GetText(), "Item 1"); eq(cur.items.entries[2].label:GetText(), "Item 2"); eq(cur.items.entries[3] ~= nil and cur.items.entries[3]:IsShown(), false)
local more = cur.items.more
eq(more:IsShown(), true); eq(more:GetText(), "+2 more"); eq(Named(more.text), "grey")
eq(more.points[1][4], 2 * (cur.items.entries[1]:GetWidth() + UI.Grid.GUTTER))
Hover(more); eq(TipTitle(), "Items for this stop"); eq(TipLine(1), "Item 3 3/5"); eq(TipLine(2), "Item 4 4/5")
ok(tip.lines[1].gold and not tip.lines[2].grey, "a data tooltip")
Leave(more)
fx.items[9004].uncached = true; Redraw()
Hover(more); eq(TipLine(2), "? 4/5", "a hidden item not cached yet")
fx.items[9004].uncached = nil; env.FireEvent("GET_ITEM_INFO_RECEIVED", 9004); env.RunTimers()
eq(TipLine(2), "Item 4 4/5", "a hidden item's name arrives and the hovered tooltip follows")
Leave(more)
RepItems(3); Redraw(); eq(more:IsShown(), false); eq(cur.items.entries[3]:IsShown(), true, "three items fit")
Typical(); fx.items[21383] = { name = "Winterfall Spirit Beads", count = 3, uncached = true }; Redraw()
eq(cur.items.entries[2].label:GetText(), "?")
fx.items[21383].uncached = nil; env.FireEvent("GET_ITEM_INFO_RECEIVED", 99999); env.RunTimers()
eq(cur.items.entries[2].label:GetText(), "?", "another item does not redraw")
env.FireEvent("GET_ITEM_INFO_RECEIVED", 21383); env.FireEvent("GET_ITEM_INFO_RECEIVED", 21383); env.RunTimers()
eq(cur.items.entries[2].label:GetText(), "Winterfall Spirit Beads", "a received item redraws")
fx.items[21383].nameOnly = true; Redraw(); eq(cur.items.entries[2].label:GetText(), "Winterfall Spirit Beads", "the name by id stands in")
Typical(); Redraw()

eq(ns.RouteCurrentStop.Fill(cur, { blocks = {}, state = "empty", message = { text = "Nothing to turn in." } }, nil), 58)
eq(cur.title:GetText(), "Start", "no open stop falls back to Start")
Redraw()

Hover(Tool("pin")); fx.legs[3].stop.name = "Grazle"; Redraw(); eq(TipLine(1), "Follow the remaining route steps to Grazle.", "a redraw re-tips the hovered pin")
fx.Paused(true); Redraw(); eq(Tool("pin").klhHover, false, "a pin hidden under the mouse drops its tooltip"); fx.Paused(false)
fx.legs[3].stop.name = "Salfa"; Redraw()
Hover(Tool("skip")); fx.legs[3].stop.name = "Grazle"; Redraw(); eq(TipLine(1), "Grazle"); Leave(Tool("skip"))
fx.legs[3].stop.name = "Salfa"; Redraw()

local entry = ns.RepFinder.UI.ItemEntry
ns.RepFinder.UI.ItemEntry = nil; Redraw()
eq(cur.items.label:GetText(), "Items for this stop", "without the item entry only the label shows")
eq(cur.items.entries[1]:IsShown(), false)
ns.RepFinder.UI.ItemEntry = entry
Typical(); Redraw()

cur:Hide(); eq(cur.items.events.GET_ITEM_INFO_RECEIVED, nil, "no item listener while hidden"); cur:Show()
eq(cur.items.events.GET_ITEM_INFO_RECEIVED, true)

env.realWidths = true
local fresh = UI.Panel(fx.page, { slot = { 0, 8, 0, 4 } })
ns.RouteCurrentStop.Fill(fresh, RP.View(), RP.Progress())
local freshCut = {}
for _, col in ipairs({ fresh.cols.left, fresh.cols.right }) do
    for _, line in ipairs(col.lines) do
        if line:IsShown() then
            eq(line:GetWidth(), colW, "real widths, first draw: the line is as wide as its column")
            if UI.IsCut(line.text) then freshCut[#freshCut + 1] = line:GetText() end
        end
    end
end
eq(table.concat(freshCut, "|"), "", "real widths, first draw: neither column is cut")
for _, fs in ipairs({ fresh.head.name, fresh.head.line2, fresh.head.line3, fresh.items.label }) do ok(not UI.IsCut(fs), fs:GetText() .. " is whole on the first draw") end
fresh:Hide()

Typical(); Steps(5, 2); fx.legs[3].stop.hint = "Through the hold tunnel."; SetQuests(6); fx.Paused(true)
SetStop({ 301, 1, 2, 3, 4, 5 }, { "Deadwood Ritual Totem", "Quest 1", "Quest 2", "Quest 3", "Quest 4", "Quest 5" }, { "repitems", "quests", "quests", "quests", "quests", "quests" })
RepItems(5)
fx.legs[3].stop.name = "Arathandris Silversky of the Emerald Sanctum"
eq(#fx.legs[3].stop.name, 44)
Redraw()
eq(Height(cur), 245, "the worst case"); ok(Height(cur) <= cur:BodyHeight(), "the worst case fits the body")
local y = 0
for i, f in ipairs(cur.rows) do
    local top = -f.points[1][5]
    ok(top >= y, "row " .. i .. " does not overlap the row above")
    y = top + f:GetHeight()
    ok(y <= cur:BodyHeight(), "row " .. i .. " ends inside the body")
end
for _, col in ipairs({ cur.cols.left, cur.cols.right }) do
    for _, line in ipairs(col.lines) do
        ok(-line.points[1][5] + line:GetHeight() <= cur.cols:GetHeight(), "a line ends inside the columns")
    end
end
ok(-more.points[1][5] + more:GetHeight() <= cur.items:GetHeight(), "the item fold ends inside the strip")
eq(Texts(cur.cols.left), "Fly to P4|+4 more|Through the hold tunnel.|Go to Arathandris Silversky of the Emerald Sanctum")
eq(Texts(cur.cols.right), "Deadwood Ritual Totem|Quest 1|Quest 2|+3 more")
eq(more:GetText(), "+3 more"); ok(not UI.IsCut(cur.head.name), "a 44-character NPC name fits")
fx.Paused(false); fx.legs[3].stop.hint = nil
env.realWidths = false

env.realWidths = true; Typical(); Redraw()
local cut = {}
for _, fs in ipairs({ cur.head.name, cur.head.line2, cur.head.line3, cur.items.label }) do
    if UI.IsCut(fs) then cut[#cut + 1] = fs:GetText() end
end
for _, col in ipairs({ cur.cols.left, cur.cols.right }) do
    for _, line in ipairs(col.lines) do
        if line:IsShown() and UI.IsCut(line.text) then cut[#cut + 1] = line:GetText() end
    end
end
eq(table.concat(cut, "|"), "", "neither column is cut at real widths")
Hover(left[2]); eq(TipTitle(), "Fly to Talrendis Point"); eq(TipLine(1), "From Talonbranch Glade"); Leave(left[2])
Hover(left[1]); eq(TipTitle(), "Fly to Talonbranch Glade"); eq(TipLine(1), "From Everlook"); Leave(left[1])
Hover(cur.head); eq(tip.text, nil, "a whole head has no tooltip"); Leave(cur.head)
fx.legs[3].stop.name = "Arathandris Silversky the Very Long Named Keeper of Groves"; Redraw()
Hover(cur.head); eq(tip.text, "Arathandris Silversky the Very Long Named Keeper of Groves", "a cut NPC name shows in full"); Leave(cur.head)
fx.legs[3].stop.name = "Salfa"
fx.SetLegs(0); Redraw()
for i, f in ipairs(cur.facts) do ok(not UI.IsCut(f.label) and not UI.IsCut(f.value), "fact " .. i .. " is whole at real widths") end
for _, fs in ipairs({ cur.head.name, cur.head.note, cur.head.line2, cur.head.line3 }) do ok(not UI.IsCut(fs), fs:GetText() .. " is whole at real widths") end
env.realWidths = false

fx.SetLegs(0); Redraw()
eq(cur.title:GetText(), "Start"); eq(#cur.facts, 0)
eq(cur.head.name:GetText(), "Everlook"); eq(cur.head.note:GetText(), "you are here"); eq(cur.head.note:IsShown(), true)
eq(cur.head.line2:GetText(), "Winterspring" .. SEP .. "Kalimdor")
eq(cur.head.line3:GetText(), "Plan route orders these stops from where you stand."); eq(cur.head.bar:IsShown(), false)
eq(ToolShown("pin"), false); eq(ToolShown("skip"), false)
eq(cur.cols:IsShown(), false); eq(cur.items:IsShown(), false)
Mix.SetMessage("Nothing new to add to the route."); Redraw()
eq(cur.head.line3:GetText(), "Nothing new to add to the route.")
Mix.SetMessage(nil)
fx.Finished(true); Redraw(); eq(cur.head.line3:GetText(), "Refresh routes your next turn-ins."); fx.Finished(false)
fx.place.subzone, fx.place.continent = "", nil; Redraw()
eq(cur.head.name:GetText(), "Winterspring"); eq(cur.head.line2:GetText(), "", "no zone twice and no continent inside an instance")

Typical(); fx.place.provider = nil; Redraw()
eq(cur.title:GetText(), "Next stop"); eq(ToolShown("pin"), false, "no pin without guidance"); eq(#cur.facts, 0)
eq(cur.head.note:IsShown(), false)

fx.Done()
