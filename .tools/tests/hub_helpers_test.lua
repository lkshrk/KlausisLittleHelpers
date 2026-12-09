local Build = setfenv(assert(loadfile(".tools/tests/hub_pages_fixture.lua")), getfenv(1))()
for _, look in ipairs({ {}, { atlases = "all" }, { skinned = true } }) do
    look.empty, look.probe = true, false
    local fx = Build(look)
    local active, toggles = false, 0
    ns.Hub.AddFeature({ key = "FarmTracker", title = "Farm Tracker", hub = { helper = {
        running = function() return active end, toggle = function() active = not active; toggles = toggles + 1 end,
    }, running = function() if active then return { text = "Farming", detail = "3 items", value = "00:00:05" } end end } })
    ns.Hub.AddFeature({ key = "RepTracker", title = "Rep Tracker", hub = { helper = {
        running = function() return false end, toggle = function() end,
    } } })
    ns.Hub.AddFeature({ key = "Utility", title = "Utility", launcher = { text = "Run", onClick = function() end } })
    fx.OpenHelpers()
    local page = fx.helpers
    eq(page.title:GetText(), "Tracking")
    eq(#page.view.rows, 2, "only tracker sessions are listed")
    local a, b = page.view.rows[1], page.view.rows[2]
    eq(a:GetWidth(), b:GetWidth(), "equal tiles")
    eq(a.points[1][5], b.points[1][5], "tiles share a row")
    ok(b.points[1][4] >= a:GetWidth(), "tiles do not overlap")
    eq(a.startButton:GetText(), "Start")
    fx.env.Fire(a.startButton, "OnClick")
    fx.env.RunTimers()
    eq(toggles, 1)
    eq(page.view.rows[1].startButton:GetText(), "Stop")
    ok(page.view.rows[1].desc:GetText():find("3 items", 1, true), "session detail is shown")
    ok(not page.view.rows[1].desc:GetText():find("00:00:05", 1, true), "tracking does not show a stale session clock")
    fx.hubFx.SetFailed("FarmTracker", true)
    ns.Hub.Refresh(); fx.env.RunTimers()
    eq(page.view.rows[1].state:GetText(), "Unavailable")
    ok(not page.view.rows[1].startButton:IsShown())
    fx.Done()
end
local fx = Build({ empty = true, probe = false })
fx.OpenHelpers()
ok(fx.helpers.empty:IsShown(), "no trackers shows empty state")
fx.Done()
