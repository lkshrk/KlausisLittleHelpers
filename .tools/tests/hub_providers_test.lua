local Build = setfenv(assert(loadfile(".tools/tests/hub_pages_fixture.lua")), getfenv(1))()

local fx = Build({ empty = true, probe = false })
local Hub = ns.Hub
local asked = 0
local function Add(key, running)
    Hub.AddFeature({ key = key, title = key, hub = { helper = false, running = running } })
end
Add("First", function() asked = asked + 1; return { text = "first" } end)
Add("Broken", function() error("broken provider") end)
Add("NoText", function() return { detail = "no text" } end)
Add("Last", function() return { text = "last" } end)

local errs = #fx.errors
local running = Hub.Running()
eq(#running, 2, "a failing provider and an entry without text add nothing")
eq(running[1].text, "first"); eq(running[2].text, "last", "features after the failing one stay listed")
eq(#fx.errors, errs + 1, "the failure reaches the error handler once")

asked = 0
Hub.Pass(function() Hub.Running(); Hub.Running() end)
eq(asked, 1, "one draw asks a provider once")
Hub.Pass(function() Hub.Pass(Hub.Running); Hub.Running() end)
eq(asked, 2, "a nested draw shares it, the next draw asks again")
Hub.Running(); Hub.Running()
eq(asked, 4, "nothing is kept outside a draw")

pcall(Hub.Pass, function() Hub.Running(); error("draw failed") end)
asked = 0
Hub.Running(); Hub.Running()
eq(asked, 2, "a failed draw leaves nothing cached")

Hub.Open("helpers")
fx.env.RunTimers()
asked = 0
Hub.Refresh(); Hub.Refresh()
fx.env.RunTimers()
eq(asked, 1, "a burst of refreshes asks once for the rail and the page")
