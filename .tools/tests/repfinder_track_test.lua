local Build = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()
local fx = Build({ tracker = "start", planner = "ready" })
local page = fx.win.page
for _, fm in pairs(fx.model.byId) do
    page:Update(fm, {})
    eq(page.trackButton, nil, "tracking does not occupy the faction page")
    eq(page.giversButton, nil, "route actions do not occupy the faction page")
    eq(page.header:GetHeight(), fx.win.overview.header:GetHeight(), "both views retain the same header height")
end
fx.Done()
