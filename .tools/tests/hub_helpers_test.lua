local Build = setfenv(assert(loadfile(".tools/tests/hub_pages_fixture.lua")), getfenv(1))()
for _, look in ipairs({ {}, { atlases = "all" }, { themed = true } }) do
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
    eq(page.band.title:GetText(), "Tracking")
    eq(#page.rows, 2, "only tracker sessions are listed")
    local a, b = page.rows[1], page.rows[2]
    eq(a:GetWidth(), b:GetWidth(), "equal tiles")
    eq(a.points[1][5], b.points[1][5], "tiles share a row")
    eq(page.band.summary:GetText(), "Nothing running")
    eq(page.panel.footerText:GetText(), "Start a reputation or farming session to track your gains. Fishing starts automatically.")
    ok(b.points[1][4] >= a:GetWidth(), "tiles do not overlap")
    eq(a.startButton:GetText(), "Start")
    fx.env.Fire(a.startButton, "OnClick")
    fx.env.RunTimers()
    eq(toggles, 1)
    eq(page.band.summary:GetText(), "1 of 2 running", "the title counts running trackers")
    eq(page.rows[1].startButton:GetText(), "Stop")
    ok(page.rows[1].desc:GetText():find("3 items", 1, true), "session detail is shown")
    ok(not page.rows[1].desc:GetText():find("00:00:05", 1, true), "tracking does not show a stale session clock")
    fx.hubFx.SetFailed("FarmTracker", true)
    ns.Hub.Refresh(); fx.env.RunTimers()
    eq(page.rows[1].state:GetText(), "Unavailable")
    ok(not page.rows[1].startButton:IsShown())
    fx.Done()
end
do
    local fx = Build({ empty = true, probe = false })
    local handIn = "+1,250 to hand in"
    ns.RepTracker = { HandInText = function() return handIn end }
    ns.Hub.AddFeature({ key = "RepTracker", title = "Rep Tracker", hub = {
        helper = { running = function() return true end, toggle = function() end },
        running = function() return { text = "Argent Dawn", detail = "Honored" } end,
    } })
    fx.OpenHelpers()
    local desc = fx.helpers.rows[1].desc
    eq(desc:GetText(), "Argent Dawn" .. ns.UI.Style.SEP .. "Honored" .. ns.UI.Style.SEP .. handIn, "the running Rep Tracker shows what can be handed in")
    handIn = nil
    ns.Hub.Refresh(); fx.env.RunTimers()
    eq(fx.helpers.rows[1].desc:GetText(), "Argent Dawn" .. ns.UI.Style.SEP .. "Honored", "and nothing extra without items")
    fx.Done()
end
local fx = Build({ empty = true, probe = false })
fx.OpenHelpers()
ok(fx.helpers.panel.empty:IsShown(), "no trackers shows empty state"); eq(#fx.helpers.rows, 0)
fx.Done()
fx = Build({ empty = true, probe = false })
ns.Hub.AddFeature({ key = "FarmTracker", title = "Farm Tracker", hub = { helper = { running = function() return false end, toggle = function() end } } })
fx.OpenHelpers()
eq(fx.helpers.panel.footerText:GetText(), "Start a farming session to track your gains. Fishing starts automatically.", "no reputation without the Rep Tracker")
fx.Done()
