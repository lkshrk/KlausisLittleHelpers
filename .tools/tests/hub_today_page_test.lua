local Build = setfenv(assert(loadfile(".tools/tests/today_page_fixture.lua")), getfenv(1))()

local fx = Build({ state = "typical" })
local page = fx.page
local running, ready = page.panels[1], page.panels[2]
eq(page.band.title:GetText(), "Dashboard")
eq(#page.panels, 2)
eq(running.title:GetText(), "Active")
eq(ready.title:GetText(), "Ready now")
eq(#running.rows, 2)
eq(#ready.rows, 5)
eq(ready.rows[2].title:GetText(), "Quest turn-ins")
eq(ready.rows[2].tools[1], ready.rows[2].actionTool)
ok(running.rows[1].progress:IsShown())
fx.SetState("sparse")
eq(#page.byName.running.rows, 0)
ok(page.byName.running.empty:IsShown())
eq(#page.byName.ready.rows, 0)
ok(page.byName.ready.empty:IsShown())
eq(page.byName.ready.empty.heading:GetText(), "Nothing ready.")
eq(page.gridTracks, 2, "empty groups use only two tracks")
fx.SetState("full")
running, ready = page.byName.running, page.byName.ready
eq(#ready.rows, 9); eq(#running.rows, 4)
fx.ResetCalls()
fx.data.full.entries[1].value = "00:00:02"
fx.env.Fire(page, "OnUpdate", 0.5); eq(fx.calls.running, 0)
fx.env.Fire(page, "OnUpdate", 0.5); eq(running.rows[1].value:GetText(), "00:00:02")
eq(fx.calls.running, 1); eq(fx.calls.today, 0); eq(fx.calls.progress, 0)
fx.env.RunTimers(); eq(fx.calls.today, 0)
fx.data.full.running.Shelf = nil
fx.env.Fire(page, "OnUpdate", 1); fx.env.RunTimers()
eq(#page.byName.running.rows, 3); eq(fx.calls.today, 1)
fx.Done()

do
    local f = Build({ state = "typical" })
    local pause = f.page.byName.running.rows[1].pauseTool
    f.env.Fire(pause, "OnEnter")
    eq(f.env.tooltip.lines[1].left, "Pause")
    f.data.typical.running.Tracker.paused = true
    f.env.Fire(pause, "OnClick"); f.env.RunTimers()
    eq(pause.iconName, "play")
    eq(f.env.tooltip.lines[1].left, "Resume")
    f.env.Fire(pause, "OnLeave")
    f.Done()
end

do
    local secs = 14 * 3600 + 1200
    local secret = {}
    local calls = 0
    _G.C_DateAndTime = { GetSecondsUntilDailyReset = function() calls = calls + 1; return secs end }
    local f = Build({ state = "typical" })
    local reset, band, UI = f.page.reset, f.page.band, f.ns.UI
    ok(reset:IsShown(), "the reset time shows in the band"); eq(reset.text:GetText(), "Daily reset in 14h 20m", "hours and minutes, as UI.Minutes writes them")
    eq(reset.text:GetFont() and select(2, reset.text:GetFont()), 10, "small")
    local tc = reset.text.textColor; local gr, gg, gb = UI.Style.Color("grey")
    ok(tc[1] == gr and tc[2] == gg and tc[3] == gb, "grey")
    local p = reset.points[1]
    eq(p[1], "RIGHT"); eq(p[2], band); eq(p[3], "RIGHT"); eq(p[4], 0, "the reset text sits at the band's right edge")
    eq(reset:GetWidth(), (reset.icon:IsShown() and reset.icon:GetWidth() + UI.Layout.ROW_GAP or 0) + UI.TextWidth(reset.text), "as wide as its clock and text")
    ok(band.summary:GetWidth() < 772 - UI.TextWidth(band.title), "the summary leaves room for it")
    secs = 25 * 60 + 10
    f.ns.Hub.Refresh(); f.env.RunTimers()
    eq(reset.text:GetText(), "Daily reset in 26 min", "under an hour: minutes, rounded up")
    secs = 3600; f.ns.Hub.Refresh(); f.env.RunTimers(); eq(reset.text:GetText(), "Daily reset in 1h 00m")
    secs = 20; f.ns.Hub.Refresh(); f.env.RunTimers(); eq(reset.text:GetText(), "Daily reset in 1 min")
    for _, case in ipairs({ { 3541, "1h 00m" }, { 3599, "1h 00m" }, { 3600, "1h 00m" }, { 3540, "59 min" }, { 0, "1 min" }, { 7140, "1h 59m" }, { 7199, "2h 00m" } }) do
        secs = case[1]; eq(f.ns.HubToday.ResetText(), "Daily reset in " .. case[2], case[1] .. " s")
    end
    secs = 7200
    local before = calls
    f.env.Fire(f.page, "OnUpdate", 1)
    eq(calls, before, "the one-second tick does not read the reset time")
    f.env.Fire(f.page, "OnUpdate", 59)
    eq(reset.text:GetText(), "Daily reset in 2h 00m", "a minute later the band follows")
    local wasSecret = _G.issecretvalue
    _G.issecretvalue = function(v) return v == secret end
    secs = secret; f.ns.Hub.Refresh(); f.env.RunTimers()
    eq(reset:IsShown(), false, "a secret value hides it")
    _G.issecretvalue = wasSecret
    secs = nil; f.ns.Hub.Refresh(); f.env.RunTimers(); eq(reset:IsShown(), false, "no value hides it")
    _G.C_DateAndTime = nil; f.ns.Hub.Refresh(); f.env.RunTimers()
    eq(reset:IsShown(), false, "without the API it hides"); eq(#f.errors, 0)
    secs = 3 * 3600; _G.C_DateAndTime = { GetSecondsUntilDailyReset = function() return secs end }
    f.ns.Hub.Refresh(); f.env.RunTimers(); ok(reset:IsShown(), "and comes back with it")
    local throws = 0
    _G.C_DateAndTime = { GetSecondsUntilDailyReset = function() throws = throws + 1; error("reset failed") end }
    local errs = #f.errors
    local good = pcall(f.env.Fire, f.page, "OnUpdate", 60)
    ok(good, "a failing reset read does not escape OnUpdate")
    eq(#f.errors - errs, 1, "the error handler gets it once")
    pcall(f.env.Fire, f.page, "OnUpdate", 1)
    eq(throws, 1, "and the next frame does not retry it before a minute")
    for i = #f.errors, errs + 1, -1 do f.errors[i] = nil end
    _G.C_DateAndTime = { GetSecondsUntilDailyReset = function() return secs end }
    f.env.Fire(f.page, "OnUpdate", 59)
    eq(reset.text:GetText(), "Daily reset in 3h 00m", "the page keeps ticking")
    f.Done()
end

do
    local f = Build({ state = "typical" })
    local T = f.ns.HubToday
    local fill = T.FillRunning
    local throws = 0
    T.FillRunning = function() throws = throws + 1; error("filler failed") end
    local errs = #f.errors
    ok(pcall(f.env.Fire, f.page, "OnUpdate", 1), "a filler error does not escape OnUpdate")
    eq(#f.errors - errs, 1, "the error handler gets it once")
    for _ = 1, 3 do pcall(f.env.Fire, f.page, "OnUpdate", 1) end
    eq(throws, 1, "and the tick does not repeat it every second")
    for i = #f.errors, errs + 1, -1 do f.errors[i] = nil end
    T.FillRunning = fill
    f.ns.Hub.Refresh(); f.env.RunTimers()
    local calls = 0
    T.FillRunning = function(...) calls = calls + 1; return fill(...) end
    f.env.Fire(f.page, "OnUpdate", 1)
    eq(calls, 1, "the next draw starts the tick again")
    T.FillRunning = fill
    f.Done()
end
