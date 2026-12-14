local Build = setfenv(assert(loadfile(".tools/tests/route_page_fixture.lua")), getfenv(1))()

local fx = Build({ atlases = "all" })
local env, UI, Mix, RP = fx.env, ns.UI, ns.RouteMix, fx.rp
local floor = math.floor
local combat = false
_G.InCombatLockdown = function() return combat end

local tip = {}
local realTip = UI.ShowLinesTooltip
UI.ShowLinesTooltip = function(owner, lines) tip.lines = lines; return realTip(owner, lines) end

local calls = { add = {} }
RP.AddSources = function(keys, done) calls.add[#calls.add + 1] = keys; calls.done = done end
ns.RouteState = { legs = fx.legs }

local add = UI.Panel(fx.page, { slot = { 0, 8, 4, 2 }, title = "Add to route" })
local height
local Redraw
function Redraw()
    local lines, counts = ns.RoutePage.Lines(), {}
    for _, l in ipairs(lines) do counts[l.key] = Mix.Count(l.key) end
    local n = RP.LegCount()
    height = ns.RouteSourcesPanel.Fill(add, { lines = lines, counts = counts, active = n > 0, legs = n, message = function() end, redraw = Redraw })
end
local function Height() return height end

local function Named(fs)
    for _, name in ipairs({ "green", "grey", "white", "warn" }) do
        local r, g, b = UI.Style.Color(name)
        local c = fs.textColor
        if c and c[1] == r and c[2] == g and c[3] == b then return name end
    end
end

local function IconName(row, spec)
    local icon = row.icon
    if not icon:IsShown() then return nil end
    for _, name in ipairs({ "stepCheck", "stepDone", "met" }) do
        local r = UI.Textures.Resolve(name)
        if r and ((r.atlas and icon.atlas == r.atlas) or (r.file and icon.file == r.file)) then return "done" end
    end
    if spec then
        local r = UI.Textures.Resolve(spec)
        if r and ((r.atlas and icon.atlas == r.atlas) or (r.file and icon.file == r.file)) then return spec end
    end
    return "other"
end

local STOP_ICONS = { quests = "questActive", writs = "hubWrits", repgivers = "questAvailable", repitems = "hubReputation", ["books-here"] = "loreBook", ["books-all"] = "loreBook" }
local function Slot(tool) return -tool.points[1][4] end
local function Face(tool, name)
    local r = UI.Textures.Resolve(name)
    return tool.icon.file == r.file
end
local function Rows(p)
    local out = {}
    for i, row in ipairs(p.rows) do
        local key = row.src.key
        out[i] = {
            frame = row, key = key, title = row.title, content = row.content, icon = row.icon,
            value = { GetText = function() local t = row.value:GetText(); if t ~= "" then return t end end },
            valueColor = Named(row.value), iconName = IconName(row, STOP_ICONS[key]),
            tools = { add = row.addTool, switch = row.switchTool },
        }
    end
    return out
end

local function Hover(f) env.Fire(f, "OnEnter") end
local function TipTitle() return tip.lines[1] and tip.lines[1].left end
local function TipLine(i) return tip.lines[i + 1] and tip.lines[i + 1].left end
local function TipHas(text)
    for _, l in ipairs(tip.lines) do
        if l.left == text then return true end
    end
    return false
end

fx.SetLegs(9)
fx.legs[9].stop.sourceKeys = { "books-all", "books-all" }
Mix.SetEnabled("writs", false)
fx.counts.quests, fx.counts.repgivers, fx.counts.repitems = 5, 4, 2
fx.counts["books-here"], fx.counts["books-all"] = 3, 0
Redraw()

eq(add.title:GetText(), "Add to route"); eq(add.count:GetText(), "+14 new")
local r = Rows(add)
eq(#r, 6); eq(r[1].title:GetText(), "Quests"); eq(r[1].value:GetText(), "+5"); eq(r[1].valueColor, "green")
eq(r[2].value:GetText(), nil, "an off source has no value"); eq(r[2].frame.note:GetText(), "off"); eq(r[2].content:GetAlpha(), UI.IDLE_ALPHA); eq(r[1].content:GetAlpha(), 1)
eq(r[6].value:GetText(), nil); eq(r[6].iconName, "loreBook", "a held source keeps its own icon, never the done check")
eq(r[6].content:GetAlpha(), UI.IDLE_ALPHA, "a row with nothing to add is dimmed")
for i, row in ipairs(r) do eq(row.iconName, STOP_ICONS[row.key], "row " .. i .. " shows its source's own icon") end
for i, row in ipairs(r) do
    eq(row.tools.switch:IsShown(), true, "row " .. i .. ": the switch always shows"); eq(Slot(row.tools.switch), 6, "rightmost")
    eq(Slot(row.tools.add), 6 + 16 + 4, "the add tool keeps the second slot")
    eq(-row.frame.value.points[1][4], 6 + 2 * (16 + 4), "the value column sits left of both slots")
end
ok(Face(r[1].tools.switch, "toggleOn") and Face(r[2].tools.switch, "toggleOff"), "the switch is a pill, on or off")
eq(r[1].tools.switch.idleAlpha, 1); eq(r[2].tools.switch.idleAlpha, UI.IDLE_ALPHA, "off idles dim")
eq(r[1].tools.switch.color[1], 1, "never accent-tinted")
eq(r[1].tools.add:IsShown(), true); eq(r[2].tools.add:IsShown(), false, "the add tool hides when there is nothing to add"); eq(r[6].tools.add:IsShown(), false)
eq(r[5].title:GetText(), "Books here"); eq(r[6].title:GetText(), "All books")
eq(r[1].frame.note:GetText(), "8 in route", "stops in the route, not quests"); eq(r[6].frame.note:GetText(), "1 in route", "the all-added row keeps its note")
eq(r[5].frame.note:GetText(), "1 in route", "one dedup group")
local colW, inset = floor((add:BodyWidth() - 8) / 2), UI.Grid.INSET
eq(r[1].frame.points[1][4], inset); eq(r[4].frame.points[1][4], inset + colW + 8, "two columns")
eq(r[1].frame:GetWidth(), colW); eq(r[4].frame:GetWidth(), colW)
eq(r[1].frame:GetHeight(), 26)

Hover(r[5].tools.add); eq(TipTitle(), "Add Books here"); eq(TipLine(1), "3 new stops"); eq(TipLine(2), "On this continent.")
env.Fire(r[5].tools.add, "OnLeave")
Hover(r[5].frame); eq(TipTitle(), "Books here"); eq(TipLine(2), "On this continent."); env.Fire(r[5].frame, "OnLeave")
Hover(r[1].tools.add); eq(TipTitle(), "Add Quests"); eq(TipLine(1), "5 new stops"); eq(TipLine(2), "16 of 25 stop slots free")
ok(tip.lines[1].gold and tip.lines[2].grey and tip.lines[3].grey, "an action tooltip: gold verb, grey lines")
ok(not TipHas("Runs after combat."))
env.Fire(r[1].tools.add, "OnLeave")
r[1].tools.add:Click(); eq(calls.add[1][1], "quests"); eq(#calls.add[1], 1)
r[1].tools.switch:Click(); eq(Mix.Enabled("quests"), false); Redraw()
r = Rows(add); r[1].tools.add:Click(); eq(#calls.add, 1, "an off source cannot be added")
eq(r[1].value:GetText(), nil); eq(r[1].frame.note:GetText(), "off", "off wins over the stops it holds"); eq(r[1].tools.add:IsShown(), false)
r[3].tools.add:Click(); eq(calls.add[2][1], "repgivers", "a redraw keeps each tool on its own row")
Hover(r[1].tools.switch); eq(TipTitle(), "Switch on Quests"); eq(TipLine(1), "Switched off.")
ok(TipHas("Its stops stay until you refresh."), "the route holds its stops")
env.Fire(r[1].tools.switch, "OnLeave")
r[1].tools.switch:Click(); eq(Mix.Enabled("quests"), true)

fx.counts.quests = nil; Redraw()
r = Rows(add); eq(r[1].value:GetText(), nil); eq(r[1].frame.note:GetText(), "8 in route"); eq(r[1].content:GetAlpha(), UI.IDLE_ALPHA)
Hover(r[1].frame); eq(TipTitle(), "Quests"); eq(TipLine(1), "Not loaded yet.")
ok(tip.lines[1].gold and not tip.lines[2].grey, "a data tooltip: a white line under the gold subject")
eq(r[1].tools.add:IsShown(), false)
env.Fire(r[1].frame, "OnLeave")
fx.counts.quests = 5

Hover(r[6].frame); eq(TipTitle(), "All books"); eq(TipLine(1), "Every stop is already in the route.")
eq(r[6].tools.add:IsShown(), false, "nothing new to add")
env.Fire(r[6].frame, "OnLeave")
Hover(r[2].frame); eq(TipLine(1), "Switched off.")
env.Fire(r[2].frame, "OnLeave")

fx.counts.repitems = 0; Redraw(); r = Rows(add)
eq(r[4].value:GetText(), nil, "nothing new, nothing routed"); eq(r[4].content:GetAlpha(), UI.IDLE_ALPHA); Hover(r[4].frame); eq(TipLine(1), "Nothing new to add.")
ok(tip.lines[1].gold and not tip.lines[2].grey, "the white reason leads")
env.Fire(r[4].frame, "OnLeave")
fx.counts.repitems = 2

Hover(r[3].tools.add)
fx.counts.repgivers = 7; Redraw()
eq(TipLine(1), "7 new stops", "a redraw keeps a hovered tool's tooltip current")
env.Fire(r[3].tools.add, "OnLeave")
fx.counts.repgivers = 4

fx.SetLegs(9); Redraw()
combat = true
Hover(Rows(add)[3].tools.add); ok(TipHas("Runs after combat."), "an active add in combat")
env.Fire(Rows(add)[3].tools.add, "OnLeave")
fx.counts.repgivers = 15; Redraw()
Hover(Rows(add)[3].tools.add); eq(TipLine(2), "16 of 25 stop slots free"); eq(TipLine(3), "Runs after combat.", "15 fit in 16 slots: no left-out line")
env.Fire(Rows(add)[3].tools.add, "OnLeave")
fx.SetLegs(22); Redraw()
Hover(Rows(add)[3].tools.add); eq(TipLine(2), "3 of 25 stop slots free"); eq(TipLine(3), "12 will be left out.")
env.Fire(Rows(add)[3].tools.add, "OnLeave")
combat = false
fx.counts.repgivers = 4

fx.SetLegs(25); Redraw()
eq(add.count:GetText(), "full"); eq(Rows(add)[3].tools.add:IsShown(), false, "no free slot hides the add tool")
local gr = UI.Style.Color("grey"); eq(add.count.textColor[1], gr, "full is grey")
eq(Rows(add)[3].value:GetText(), "+4"); eq(Rows(add)[3].valueColor, "grey", "a full route greys the counts")
Rows(add)[3].tools.add:Click(); eq(#calls.add, 2, "a full route adds nothing")

fx.SetLegs(0); Redraw()
eq(add.count:GetText(), "5 of 6 on", "without a route"); r = Rows(add)
eq(r[1].frame.note:GetText(), "", "no route, no note"); eq(add.title:GetText(), "Add to route", "the same title without a route")
eq(r[1].tools.add:IsEnabled(), true, "without a route the same rows plan one source")
Hover(r[1].tools.add); eq(TipLine(1), "5 new stops"); eq(TipLine(2), nil)
env.Fire(r[1].tools.add, "OnLeave")
eq(r[6].value:GetText(), nil, "zero has no value"); eq(r[6].iconName, "loreBook")
fx.counts.quests = nil; Redraw()
eq(Rows(add)[1].frame.note:GetText(), "not loaded", "an unloaded source says so in its note"); eq(Rows(add)[1].value:GetText(), nil)
fx.counts.quests = 5; Redraw()

fx.SetLegs(9); fx.legs[9].stop.sourceKeys = { "books-all", "books-all" }
Mix.SetEnabled("writs", true); fx.counts.writs = 0; Redraw()
eq(add.count:GetText(), "+14 new", "a loaded zero adds nothing")
fx.counts["books-all"] = 7; Redraw()
eq(add.count:GetText(), "+18 new", "one dedup group counts its largest line")
fx.counts["books-all"] = 0
Hover(Rows(add)[1].frame)
fx.counts.quests = nil; Redraw()
eq(add.count:GetText(), "+9 new"); eq(TipLine(1), "Not loaded yet.", "a hovered row's tooltip follows the redraw")
env.Fire(Rows(add)[1].frame, "OnLeave"); fx.counts.quests = 5
local keepCounts = { fx.counts.writs, fx.counts.repgivers, fx.counts.repitems, fx.counts["books-here"] }
fx.counts.writs, fx.counts.repgivers, fx.counts.repitems, fx.counts["books-here"], fx.counts["books-all"] = nil, nil, nil, nil, nil
fx.counts.quests = nil; Redraw(); eq(add.count:GetText(), "", "nothing known")
fx.counts.quests = 5; fx.counts.writs, fx.counts.repgivers, fx.counts.repitems, fx.counts["books-here"] = keepCounts[1], keepCounts[2], keepCounts[3], keepCounts[4]
fx.counts.repgivers = 4; fx.counts.repitems = 2; fx.counts["books-here"] = 3; fx.counts["books-all"] = 0
fx.counts.quests, fx.counts.writs, fx.counts.repgivers, fx.counts.repitems, fx.counts["books-here"] = 0, 0, 0, 0, 0; Redraw()
eq(add.count:GetText(), "nothing new")
fx.counts.quests, fx.counts.repgivers, fx.counts.repitems, fx.counts["books-here"] = 5, 4, 2, 3
Mix.SetEnabled("writs", false); Redraw()

eq(Height(), 86); ok(add:BodyHeight() - 86 <= 80)
eq(#add.sourceRows, 6)

env.realWidths = true
fx.counts.quests, fx.counts["books-all"], fx.counts.repgivers, fx.counts.repitems = 12, 12, 12, 12
for i = 1, 3 do fx.legs[i].stop.sourceKeys = { "repgivers", "repgivers" } end
for i = 4, 6 do fx.legs[i].stop.sourceKeys = { "repitems", "repitems" } end
Redraw()
local cut, notes = {}, 0
for _, row in ipairs(add.rows) do
    if UI.IsCut(row.title) then cut[#cut + 1] = row.title:GetText() end
end
eq(#cut, 0, "every title fits beside its note and value at real widths: " .. table.concat(cut, "|"))
for _, row in ipairs(add.rows) do
    ok(not UI.IsCut(row.value), "the value " .. tostring(row.value:GetText()) .. " is whole")
    if row.note:GetText() ~= "" then
        notes = notes + 1
        ok(not UI.IsCut(row.note), "the note of " .. row.title:GetText() .. " is whole")
    end
end
eq(notes, 6, "every row has a note")
eq(add.rows[3].note:GetText(), "3 in route"); eq(add.rows[4].note:GetText(), "3 in route")
ok(pcall(Redraw))
ok(not pcall(ns.RouteSourcesPanel.Fill, add, { lines = {}, counts = {}, active = false, legs = 0, message = function() end }), "a missing redraw asserts")
env.realWidths = false

local selected, menu = {}, nil
local oldR = ns.RepFinder
ns.RepFinder = {
    RouteFactions = function() return selected end,
    CurrentModel = function() return { factions = { { faction = { id = 1, name = "Faction A" }, available = 2 } } } end,
    RealModel = function(model) return model end,
    AddFactionToRoute = function(id) selected = { id } end,
    RemoveFactionFromRoute = function(id) eq(id, 1); selected = {} end,
}
local oldMenu = UI.DropdownMenu
UI.DropdownMenu = function(_, items) menu = items end
fx.SetLegs(0); fx.counts.repgivers = 0; Redraw()
local pick = Rows(add)[3].tools.add
ok(pick:IsShown() and pick:IsEnabled(), "faction selection works even with zero chosen givers")
pick:Click(); eq(menu[1].text, "Add Faction A"); menu[1].onClick(); eq(selected[1], 1)
pick:Click(); eq(menu[1].text, "Remove Faction A"); menu[1].onClick(); eq(#selected, 0)
ns.RepFinder, UI.DropdownMenu = oldR, oldMenu

fx.Done()
