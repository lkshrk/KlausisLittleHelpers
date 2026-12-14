local Build = setfenv(assert(loadfile(".tools/tests/hub_pages_fixture.lua")), getfenv(1))()

local fx = Build({ atlases = "all", probe = false })
local env = fx.env
local UI, T = ns.UI, ns.HubToday
local page = fx.today
local tooltip = {}
local realTip = UI.ShowLinesTooltip
UI.ShowLinesTooltip = function(owner, lines) tooltip.lines = lines; return realTip(owner, lines) end

local ready = UI.Panel(page, { slot = { 0, 6, 0, 4 }, title = "Ready now", scroll = true })
local runs = {}
local lines = {
    { text = "Quest turn-ins", detail = "Q1, Q2", value = "2", icon = "hubRoute", section = "reputation",
      action = { icon = "add", verb = "Add to the route", detail = "Routes every quest ready to turn in.", run = function() runs[#runs + 1] = "add" end } },
    { text = "Rep hand-ins", value = "+350", valueColor = "green" },
}
T.FillReady(ready, lines, {})
eq(ready.count:GetText(), "2"); eq(#ready.rows, 2)
local r1 = ready.rows[1]
eq(r1:GetHeight(), 36); eq(r1.title:GetText(), "Quest turn-ins"); eq(r1.detail:GetText(), "Q1, Q2"); eq(r1.value:GetText(), "2")
eq(r1.icon.iconName or r1.icon.file, UI.Textures.Resolve("hubRoute").file or "hubRoute"); eq(#r1.tools, 1); eq(r1.tools[1], r1.actionTool)
env.Fire(r1.actionTool, "OnClick"); eq(runs[1], "add")
env.Fire(r1.actionTool, "OnEnter"); eq(tooltip.lines[1].left, "Add to the route"); ok(tooltip.lines[1].gold); ok(tooltip.lines[2].grey)
env.Fire(r1, "OnEnter"); eq(tooltip.lines[1].left, "Quest turn-ins"); ok(tooltip.lines[1].gold); eq(tooltip.lines[#tooltip.lines].left, "Click: open Reputation.")
env.Fire(r1, "OnClick", "LeftButton"); eq(ns.Hub.Current(), "reputation"); fx.Open()
local vr, vg = UI.Style.Color("green"); eq(ready.rows[2].value.textColor[1], vr); eq(ready.rows[2].value.textColor[2], vg)
T.FillReady(ready, { lines[2], lines[2] }, {}); eq(#ready.rows[1].tools, 0, "a pooled row drops its old action")
T.FillReady(ready, {})
eq(ready.count:GetText(), "0"); eq(#ready.rows, 0, "no synthetic ready rows")
local C = ns.HubContract.CountColor
eq(C("warn"), "warn"); eq(C("done"), "green"); eq(C(nil), "grey"); eq(C("nosuchcolour"), "nosuchcolour", "unknown names fall to Style.Color's white, as on the rail")
local running = UI.Panel(page, { slot = { 6, 6, 0, 2 }, title = "Running", scroll = true })
local calls = {}
local A = { text = "A", value = "00:00:05", detail = "Honored" .. UI.Style.SEP .. "1,780/h", bar = { cur = 1, max = 4, reaction = 5 }, pause = function() calls[#calls + 1] = "pA" end, stop = function() calls[#calls + 1] = "sA" end }
local B = { text = "B", paused = true, pause = function() calls[#calls + 1] = "pB" end, stop = function() calls[#calls + 1] = "sB" end }
T.FillRunning(running, { A }, {})
local row = running.rows[1]
eq(row.tools[1], row.stopTool); eq(row.tools[2], row.pauseTool); ok(row.progress:IsShown())
eq(row.stopTool.iconName, "stopSquare", "stop is the square beside pause")
eq(row.title:GetText(), "A"); eq(row.detail:GetText(), "Honored" .. UI.Style.SEP .. "1,780/h", "line 2 is the entry's detail, not text + detail"); eq(row.value:GetText(), "00:00:05")
T.FillRunning(running, { B }, {})
eq(row.progress:IsShown(), false, "a pooled row drops the old bar"); eq(row.pauseTool.iconName, "play")
env.Fire(row.stopTool, "OnClick"); eq(table.concat(calls, ","), "sB", "the stop acts on the entry drawn now")
T.FillRunning(running, { A }, {})
eq(running.count:GetText(), "1"); eq(running.rows[1].progress:IsShown(), true)
T.FillRunning(running, {}, {})
eq(#running.rows, 0); eq(running.count:GetText(), "0")

T.FillReady(ready, { { text = "Bare", section = "reputation" }, { text = "Detailed", value = "3", section = "reputation" } }, {})
env.Fire(ready.rows[1], "OnEnter")
eq(tooltip.lines[1].left, "Open Reputation"); ok(tooltip.lines[1].gold); eq(tooltip.lines[2].left, "Bare"); ok(tooltip.lines[2].grey); eq(#tooltip.lines, 2, "no detail and no value: the action shape")
env.Fire(ready.rows[2], "OnEnter"); eq(tooltip.lines[1].left, "Detailed"); eq(tooltip.lines[#tooltip.lines].left, "Click: open Reputation.")
T.FillRunning(running, { { text = "Bare run", section = "reputation" } }, {})
env.Fire(running.rows[1], "OnEnter"); eq(tooltip.lines[1].left, "Open Reputation"); eq(tooltip.lines[2].left, "Bare run")

T.FillRunning(running, { A }, {})
env.Fire(running.rows[1].stopTool, "OnEnter"); eq(tooltip.lines[1].left, "Stop")
T.FillRunning(running, { A }, {}); eq(tooltip.lines[1].left, "Stop", "the once-a-second redraw keeps a hovered tool's tooltip"); eq(env.tooltip.shown, true)
fx.Done()
