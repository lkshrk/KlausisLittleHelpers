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
ok(not cur.banner:IsShown() and not cur.head:IsShown() and not cur.cols:IsShown(), "Next stop parts start hidden")
local height
local function Redraw()
    local view = RP.View()
    if view.state == "active" then
        height = ns.RouteCurrentStop.Fill(cur, view)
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
    for _, name in ipairs({ "grey", "white", "gold", "warn", "green" }) do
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
settings.useHearth, settings.useTeleports, settings.autoFly = true, true, true

Typical(); Redraw()


local L = UI.Layout
local Cols = ns.RouteStopColumns
local colW = math.floor((cur:BodyWidth() - UI.Grid.GUTTER) / 2)
local left, right = cur.cols.left.lines, cur.cols.right.lines
local function Texts(col)
    local out = {}
    for _, line in ipairs(col.lines) do if line:IsShown() then out[#out + 1] = line:GetText() end end
    return table.concat(out, "|")
end
local function Labels(col)
    local out = {}
    for _, fs in ipairs(col.labels) do if fs:IsShown() then out[#out + 1] = fs:GetText() end end
    return table.concat(out, "|")
end

eq(cur.title:GetText(), "Next stop")
eq(cur.head, cur.cols.left.head); eq(cur.head.name:GetText(), "Salfa"); eq(Named(cur.head.name), "white")
eq(cur.head.plain, "Timbermaw Hold" .. SEP .. "2 quests" .. SEP .. "4 min")
ok(cur.head.line2:GetText():find("^Timbermaw Hold|cff"), "the zone is white, the rest grey")
eq(cur.head.icon, nil); eq(cur.head.line3, nil); eq(cur.head.bar, nil); eq(cur.head.rule, nil)
eq(cur.head.note:IsShown(), false); eq(cur.head:GetHeight(), Cols.HEAD_H)
eq(Labels(cur.cols.left), "Getting there"); eq(Named(cur.cols.left.labels[1]), "grey")
eq(left[1]:GetText(), "Fly to Talonbranch Glade"); eq(left[1].iconName, "done"); eq(Named(left[1].text), "grey"); eq(left[1].icon:GetAlpha(), UI.IDLE_ALPHA)
eq(left[2]:GetText(), "Fly to Talrendis Point"); eq(left[2].iconName, "flightmaster"); eq(Named(left[2].text), "white"); eq(left[2].icon:GetAlpha(), 1)
Hover(left[2]); eq(TipTitle(), "Fly to Talrendis Point"); eq(TipLine(1), "From Talonbranch Glade"); Leave(left[2])
eq(left[3]:GetText(), "Go to Salfa"); eq(left[3].iconName, "mapPin")
eq(Labels(cur.cols.right), "At this stop|Items")
eq(right[1]:GetText(), "Hand in: Deadwood Ritual Totem"); eq(right[2]:GetText(), "Turn in: Salt of the Earth")
eq(right[1].iconName, "questActive"); eq(right[1].icon:GetWidth() <= 14, true)
Hover(right[1]); eq(TipTitle(), "Hand in: Deadwood Ritual Totem"); eq(TipLine(1), "Hand in at Salfa")
ok(tip.lines[1].gold and not tip.lines[2].grey, "a data tooltip: gold title, white line"); Leave(right[1])
eq(right[3]:GetText(), "Deadwood Headdress Feather"); eq(right[3].value:GetText(), "14/10"); eq(Named(right[3].value), "green")
eq(right[4]:GetText(), "Winterfall Spirit Beads"); eq(right[4].value:GetText(), "3/5"); eq(Named(right[4].value), "white")
eq(right[3].iconName, "file", "the item's own icon"); eq(right[3].icon:GetWidth(), 14)
eq(right[3].value.points[1][1], "RIGHT"); eq(right[1].value:IsShown(), false)
eq(right[5] == nil or not right[5]:IsShown(), true)
eq(cur.items, nil, "no item tiles"); eq(#cur.facts, 0)

local itemTips = {}
local realItem = UI.ShowItemTooltip
UI.ShowItemTooltip = function(owner, item, extra) itemTips[#itemTips + 1] = { owner = owner, item = item, extra = extra } end
Hover(right[3]); eq(itemTips[1].item, 21377, "an item line shows the game's item tooltip"); eq(itemTips[1].extra, nil); eq(tip.lines, nil); Leave(right[3])

eq(Height(), cur:BodyHeight(), "the columns fill the body")
eq(#cur.rows, 1); eq(cur.rows[1], cur.cols); eq(cur.cols:GetHeight(), cur:BodyHeight())
eq(cur.cols.left:GetWidth(), colW); eq(cur.cols.right:GetWidth(), colW); eq(cur.cols.right.points[1][4], colW + UI.Grid.GUTTER)
eq(cur.cols.left.points[1][5], 0); eq(cur.cols.right.points[1][5], 0, "both columns start at the body top")
local inset = L.LABEL_X - UI.Grid.INSET
eq(cur.head.points[1][4], inset); eq(cur.head.points[1][5], 0)
eq(-cur.cols.left.labels[1].points[1][5], Cols.HEAD_H + L.GROUP_GAP)
eq(-left[1].points[1][5], Cols.HEAD_H + L.GROUP_GAP + Cols.LABEL_H + L.ROW_GAP)
eq(left[2].points[1][5] - left[1].points[1][5], -(16 + L.ROW_GAP)); eq(left[1]:GetHeight(), 16)
eq(-cur.cols.right.labels[1].points[1][5], 0); eq(-right[1].points[1][5], Cols.LABEL_H + L.ROW_GAP)
eq(-cur.cols.right.labels[2].points[1][5], Cols.LABEL_H + L.ROW_GAP + 2 * 16 + L.ROW_GAP + L.GROUP_GAP)
for _, line in ipairs(left) do if line:IsShown() then eq(line:GetWidth(), colW - inset, "a left line fills its column on the first draw") end end
for _, line in ipairs(right) do
    if line:IsShown() then
        eq(line:GetWidth(), colW, "a right line fills its column on the first draw")
        ok(not UI.IsCut(line.text), line:GetText() .. " is whole on the first draw")
    end
end

eq(ToolShown("pin"), true); eq(ToolShown("skip"), true)
Hover(Tool("pin")); eq(TipTitle(), "Point the TomTom arrow here"); eq(TipLine(1), "Follow the remaining route steps to Salfa."); eq(TipLine(2), nil)
Leave(Tool("pin"))
Hover(Tool("skip")); eq(TipTitle(), "Skip this stop"); eq(TipLine(1), "Salfa"); Leave(Tool("skip"))

WritStop(); Redraw()
eq(Labels(cur.cols.right), "At this stop", "no Items label and no line without items"); eq(Texts(cur.cols.right), "Turn in: Writ")
eq(cur.head.plain, "Timbermaw Hold" .. SEP .. "1 quest" .. SEP .. "4 min")
SetQuests(11); Redraw(); eq(right[11]:GetText(), "Turn in: Quest 11", "eleven quests fit without items")
SetQuests(12); Redraw(); eq(right[11]:GetText(), "+2 more"); eq(Named(right[11].text), "grey")
eq(right[10]:GetText(), "Turn in: Quest 10")
Hover(right[11]); eq(TipTitle(), "At this stop"); eq(TipLine(1), "Turn in: Quest 11"); eq(TipLine(2), "Turn in: Quest 12"); eq(TipLine(3), nil)
ok(tip.lines[1].gold and not tip.lines[2].grey, "a data tooltip: gold subject, white lines"); Leave(right[11])

fx.Paused(true); Redraw(); eq(cur.banner:GetText(), "Paused until you leave the instance"); eq(Named(cur.banner.text), "warn")
eq(cur.rows[1], cur.banner); eq(cur.rows[2], cur.cols); eq(cur.banner:GetHeight(), 20); eq(cur.banner:GetWidth(), cur:BodyWidth())
eq(cur.cols:GetHeight(), cur:BodyHeight() - 20 - L.ROW_GAP); eq(Height(), cur:BodyHeight())
eq(right[10]:GetText(), "+3 more", "a paused column loses a slot"); eq(right[11]:IsShown(), false)
eq(ToolShown("pin"), false)
Tool("skip"):Click(); eq(calls.skip[1].number, 3); fx.Paused(false); Redraw(); Tool("pin"):Click(); eq(calls.point[1].number, 3)
eq(cur.banner:IsShown(), false, "the banner leaves with the pause"); eq(cur.cols:GetHeight(), cur:BodyHeight())

fx.legs[3].time = nil; Redraw(); eq(cur.head.plain, "Timbermaw Hold" .. SEP .. "12 quests", "no minutes without a time")
fx.legs[3].time = 20; Redraw(); eq(cur.head.plain, "Timbermaw Hold" .. SEP .. "12 quests" .. SEP .. "1 min", "at least a minute")
fx.legs[3].time = 240
fx.legs[3].stop.zone = nil; Redraw(); eq(cur.head.plain, "12 quests" .. SEP .. "4 min", "no zone")
fx.legs[3].stop.zone = "Timbermaw Hold"

LogTurnIn({ { text = "Thick Leather", numRequired = 8, numFulfilled = 3 } }); Redraw()
eq(Labels(cur.cols.right), "At this stop|Items"); eq(right[2]:GetText(), "Thick Leather"); eq(right[2].value:GetText(), "3/8")
eq(right[2].iconName, "questItem", "an unknown item never shows the question mark tile")
itemTips = {}; Hover(right[2]); eq(#itemTips, 0, "no item id, no item tooltip"); eq(tip.text, nil); Leave(right[2])
LogTurnIn({ { text = "Thick Leather: 3/8", numRequired = 8, numFulfilled = 3 } }); Redraw()
eq(right[2]:GetText(), "Thick Leather", "the objective's count is not part of the name")
LogTurnIn({ { text = "Thick Leather", numRequired = 8, numFulfilled = 8 } }); Redraw(); eq(Named(right[2].value), "green")

local function Steps(n, passed)
    local steps = {}
    for i = 1, n do steps[i] = Flight("P" .. i, "P" .. (i + 1), i <= passed) end
    fx.legs[3].steps = steps
end
Typical(); fx.legs[3].stop.hint = "Inside the tunnel."; Redraw()
eq(left[3]:GetText(), "Inside the tunnel."); eq(Named(left[3].text), "white"); eq(left[3].iconName, "info")
eq(left[4]:GetText(), "Go to Salfa", "the walk line stays after the hint")
Steps(7, 3); Redraw(); eq(Texts(cur.cols.left), "Fly to P2|Fly to P3|Fly to P4|Fly to P5|Fly to P6|Fly to P7|Fly to P8|Inside the tunnel.|Go to Salfa", "nine slots")
Steps(8, 3); Redraw(); eq(Texts(cur.cols.left), "+2 more|Fly to P4|Fly to P5|Fly to P6|Fly to P7|Fly to P8|Fly to P9|Inside the tunnel.|Go to Salfa", "passed steps fold first")
eq(Named(left[1].text), "grey"); eq(left[1].iconName, nil)
Hover(left[1]); eq(TipTitle(), "Getting there"); eq(TipLine(1), "Fly P1 to P2"); eq(TipLine(2), "Fly P2 to P3"); eq(TipLine(3), nil); Leave(left[1])
fx.legs[3].stop.hint = nil
Steps(10, 0); Redraw(); eq(Texts(cur.cols.left), "Fly to P2|Fly to P3|Fly to P4|Fly to P5|Fly to P6|Fly to P7|Fly to P8|+3 more|Go to Salfa", "later steps fold last")
Steps(9, 9); Redraw(); eq(left[1]:GetText(), "+2 more"); eq(left[8]:GetText(), "Fly to P10", "the latest passed steps stay"); eq(left[9]:GetText(), "Go to Salfa")
fx.Paused(true); Redraw(); eq(left[1]:GetText(), "+3 more", "paused: one slot less"); eq(left[8]:GetText(), "Go to Salfa"); eq(left[9]:IsShown(), false); fx.Paused(false)
local Fold = Cols.Fold
local function Names(list) local out = {} for i, e in ipairs(list) do out[i] = e.text end return table.concat(out, ",") end
local E = { { text = "a" }, { text = "b" }, { text = "c" }, { text = "d" } }
eq(Names(Fold(E, 4, 1)), "a,b,c,d"); eq(Names(Fold(E, 3, 1)), "a,b,+2 more"); eq(Names(Fold(E, 2, 5)), "+3 more,d")
eq(Names(Fold(E, 3, 3)), "+2 more,c,d"); eq(Names(Fold(E, 3, 2)), "b,c,+2 more")
eq(Cols.Room(246, 64), 9); eq(Cols.Room(246, 18), 11); eq(Cols.Room(10, 64), 1)
Typical(); Redraw()

local function RepItems(n)
    local list = {}
    for i = 1, n do
        list[i] = { itemID = 9000 + i, need = 5 }
        fx.items[9000 + i] = { name = "Item " .. i, count = i }
    end
    fx.routed[301].items = list
end
RepItems(8); Redraw()
eq(Texts(cur.cols.right), "Hand in: Deadwood Ritual Totem|Turn in: Salt of the Earth|Item 1|Item 2|Item 3|Item 4|Item 5|Item 6|Item 7|Item 8", "quests and items share ten slots")
RepItems(9); Redraw()
eq(right[10]:GetText(), "+2 more"); eq(right[9]:GetText(), "Item 7")
Hover(right[10]); eq(TipTitle(), "Items"); eq(TipLine(1), "Item 8 8/5"); eq(TipLine(2), "Item 9 9/5"); ok(tip.lines[1].gold and not tip.lines[2].grey, "a data tooltip")
fx.items[9009].uncached = true; Redraw(); eq(TipLine(2), "Item 9009 9/5", "a hidden item not cached yet")
fx.items[9009].uncached = nil; env.FireEvent("GET_ITEM_INFO_RECEIVED", 9009); env.RunTimers()
eq(TipLine(2), "Item 9 9/5", "a hidden item's name arrives and the hovered tooltip follows")
Leave(right[10])
SetStop({ 301, 1, 2, 3, 4, 5, 6, 7, 8, 9 }, { "Totem", "Q1", "Q2", "Q3", "Q4", "Q5", "Q6", "Q7", "Q8", "Q9" }, { "repitems", "quests", "quests", "quests", "quests", "quests", "quests", "quests", "quests", "quests" })
RepItems(5); Redraw()
eq(Texts(cur.cols.right), "Hand in: Totem|Turn in: Q1|Turn in: Q2|Turn in: Q3|Turn in: Q4|Turn in: Q5|+4 more|Item 1|Item 2|+3 more", "quests first, items keep three slots")
for _, col in ipairs({ cur.cols.left, cur.cols.right }) do
    ok(col.used <= cur.cols:GetHeight(), "a full column ends inside the body")
end

Typical(); fx.items[21383] = { name = "Winterfall Spirit Beads", count = 3, uncached = true }; Redraw()
eq(right[4]:GetText(), "Item 21383")
fx.items[21383].uncached = nil; env.FireEvent("GET_ITEM_INFO_RECEIVED", 99999); env.RunTimers()
eq(right[4]:GetText(), "Item 21383", "another item does not redraw")
env.FireEvent("GET_ITEM_INFO_RECEIVED", 21383); env.FireEvent("GET_ITEM_INFO_RECEIVED", 21383); env.RunTimers()
eq(right[4]:GetText(), "Winterfall Spirit Beads", "a received item redraws")
fx.items[21383].nameOnly = true; Redraw(); eq(right[4]:GetText(), "Winterfall Spirit Beads", "the name by id stands in")
Typical(); Redraw()
cur:Hide(); eq(cur.cols.events.GET_ITEM_INFO_RECEIVED, nil, "no item listener while hidden"); cur:Show()
eq(cur.cols.events.GET_ITEM_INFO_RECEIVED, true)

Hover(Tool("pin")); fx.legs[3].stop.name = "Grazle"; Redraw(); eq(TipLine(1), "Follow the remaining route steps to Grazle.", "a redraw re-tips the hovered pin")
fx.Paused(true); Redraw(); eq(Tool("pin").klhHover, false, "a pin hidden under the mouse drops its tooltip"); fx.Paused(false)
fx.legs[3].stop.name = "Salfa"; Redraw()
Hover(Tool("skip")); fx.legs[3].stop.name = "Grazle"; Redraw(); eq(TipLine(1), "Grazle"); Leave(Tool("skip"))
fx.legs[3].stop.name = "Salfa"; Redraw()

env.realWidths = true
local fresh = UI.Panel(fx.page, { slot = { 0, 8, 0, 4 } })
ns.RouteCurrentStop.Fill(fresh, RP.View())
local freshCut = {}
for _, col in ipairs({ fresh.cols.left, fresh.cols.right }) do
    for _, line in ipairs(col.lines) do
        if line:IsShown() and UI.IsCut(line.text) then freshCut[#freshCut + 1] = line:GetText() end
    end
end
eq(table.concat(freshCut, "|"), "", "real widths, first draw: neither column is cut")
ok(not UI.IsCut(fresh.head.name) and not UI.IsCut(fresh.head.line2), "the head is whole on the first draw")
fresh:Hide()

Redraw()
Hover(cur.head); eq(tip.text, nil, "a whole head has no tooltip"); Leave(cur.head)
fx.legs[3].stop.name = "Arathandris Silversky the Very Long Named Keeper of Groves"; Redraw()
Hover(cur.head); eq(tip.text, "Arathandris Silversky the Very Long Named Keeper of Groves", "a cut NPC name shows in full"); Leave(cur.head)
fx.legs[3].stop.name = "Salfa"
SetStop({ 601 }, { "A Very Long Quest Title That Cannot Fit In Half A Panel" }, { "quests" }); Redraw()
ok(UI.IsCut(right[1].text), "a long quest line is cut")
Hover(right[1]); eq(TipTitle(), "Turn in: A Very Long Quest Title That Cannot Fit In Half A Panel", "its tooltip leads with the full line"); Leave(right[1])
Typical(); fx.items[21377].name = "Deadwood Headdress Feather of the Very Long Winded Kind"; Redraw()
itemTips = {}; Hover(right[3]); eq(itemTips[1].extra, "Deadwood Headdress Feather of the Very Long Winded Kind", "a cut item name rides on the item tooltip"); Leave(right[3])
fx.SetLegs(0); Redraw()
for i, f in ipairs(cur.facts) do ok(not UI.IsCut(f.label) and not UI.IsCut(f.value), "fact " .. i .. " is whole at real widths") end
ok(not UI.IsCut(cur.head.name) and not UI.IsCut(cur.head.line2), "the Start head is whole at real widths")
env.realWidths = false
UI.ShowItemTooltip = realItem

local function Facts()
    local out = {}
    for i, f in ipairs(cur.facts) do out[i] = f.label:GetText() .. "=" .. f.value:GetText() end
    return table.concat(out, "|")
end
fx.SetLegs(0); Redraw()
eq(cur.title:GetText(), "Start"); eq(Height(), cur:BodyHeight())
eq(cur.head.name:GetText(), "Everlook"); eq(Named(cur.head.name), "white"); eq(cur.head.plain, "Winterspring" .. SEP .. "Kalimdor")
eq(cur.head.note:IsShown(), true); eq(cur.head.note:GetText(), "Plan route orders these stops from where you stand."); eq(Named(cur.head.note), "grey")
eq(cur.head.note:GetWidth(), colW - inset, "the note wraps within the left column")
eq(Texts(cur.cols.left), ""); eq(Labels(cur.cols.left), ""); eq(Labels(cur.cols.right), "")
eq(Facts(), "Guidance=TomTom arrow and marks|Waypoints=Add to KLH's|Fly to next stop=On|Hearthstone=On|Mage teleports=On", "no Stop cap fact")
for i, f in ipairs(cur.facts) do
    eq(f:GetParent(), cur.cols.right, "facts sit in the right column"); eq(f:GetWidth(), colW)
    eq(-f.points[1][5], (i - 1) * (f:GetHeight() + L.ROW_GAP))
end
eq(ToolShown("pin"), false); eq(ToolShown("skip"), false); eq(cur.cols:IsShown(), true)
settings.useHearth, settings.waypoints = false, "replace"; Redraw()
eq(Facts(), "Guidance=TomTom arrow and marks|Waypoints=Replace KLH's|Fly to next stop=On|Hearthstone=Off|Mage teleports=On")
settings.useHearth, settings.waypoints = true, nil
Mix.SetMessage("Nothing new to add to the route."); Redraw()
eq(cur.head.note:GetText(), "Nothing new to add to the route.", "the last plan result")
Mix.SetMessage(nil)
fx.Finished(true); Redraw(); eq(cur.head.note:GetText(), "Refresh routes your next turn-ins."); fx.Finished(false)
fx.place.notReady = true; Redraw(); eq(cur.head.note:GetText(), "Planning a route needs Questie."); fx.place.notReady = nil
fx.place.subzone, fx.place.continent = "", nil; Redraw()
eq(cur.head.name:GetText(), "Winterspring"); eq(cur.head.plain, "", "no zone twice and no continent inside an instance")
local provider = fx.place.provider
fx.place.provider = { key = "game", label = "Game waypoint", caps = { arrival = true } }; Redraw()
eq(Facts(), "Guidance=Game waypoint|Fly to next stop=On|Hearthstone=On|Mage teleports=On", "no Waypoints fact without marks")
fx.place.provider = nil; Redraw(); eq(cur.facts[1].value:GetText(), "Map only")

eq(ns.RouteCurrentStop.Fill(cur, { blocks = {}, state = "empty", message = { text = "Nothing to turn in." } }), cur:BodyHeight())
eq(cur.title:GetText(), "Start", "no open stop falls back to Start")

Typical(); Redraw()
eq(cur.title:GetText(), "Next stop"); eq(ToolShown("pin"), false, "no pin without guidance"); eq(#cur.facts, 0)
for _, f in ipairs(cur.factPool) do eq(f:IsShown(), false, "the Start facts leave with the route") end
eq(cur.head.note:IsShown(), false)
fx.place.provider = provider

fx.Done()
