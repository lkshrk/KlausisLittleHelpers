local Build = setfenv(assert(loadfile(".tools/tests/hub_pages_fixture.lua")), getfenv(1))()

local function Fn(...)
    local out = {}
    for _, v in ipairs({ ... }) do out[#out + 1] = v end
    return function() return out end
end

local function Stub(key, today, running)
    ns.Hub.AddFeature({ key = key, title = key, hub = { today = today, running = running, helper = false } })
end

do
    local fx = Build({ empty = true, probe = false })
    local T = ns.HubToday
    eq(T.SECTION.icon, "hubToday")
    eq(T.SECTION.count(), nil, "no Ready lines, no count")
    local errs
    local A, B = Fn({ text = "a1" }), Fn({ text = "b1" }, { text = "b2" })
    Stub("A", A); Stub("B", B)
    local ready = T.Collect()
    eq(#ready, 3, "collects every line"); eq(ready[1].text, "a1", "in feature order")
    eq(ready[2].text, "b1")

    do
        local runs, boom = 0, 0
        ns.Hub.AddFeature({ key = "Boom", title = "Boom", hub = { helper = false,
            today = function() boom = boom + 1; error("today failed") end,
            running = function() runs = runs + 1 end } })
        local before = #fx.errors
        local text, style = T.SECTION.count()
        eq(text, "3"); eq(style, "white"); eq(runs, 0, "the count asks no running entries")
        eq(boom, 1, "the provider is asked once"); eq(#fx.errors - before, 1, "its error is reported once")
        fx.hubFx.SetRunning("Boom", false)
        errs = #fx.errors
    end
    fx.hubFx.SetRunning("B", false)
    ready = T.Collect()
    eq(#ready, 1, "a feature that is not running gives no line")
    fx.hubFx.SetRunning("B", true)

    Stub("C", function() error("boom") end)
    Stub("J", function() return { { text = "j1" } } end, function() error("run boom") end)
    Stub("K", function() error("today boom") end, function() return { text = "k running" } end)
    Stub("D", function() return { { text = "d1" }, { color = "red" }, "junk" } end)
    Stub("E", function() return "not a table" end)
    Stub("F", function() return nil end)
    ready = T.Collect()
    eq(#ready, 5, "an erroring feature, a non-table result and a line without text add nothing")
    eq(ready[4].text, "j1", "a feature whose running errors keeps its today lines")
    local _, ran = T.Collect()
    eq(#ran, 1, "a feature whose today errors keeps its running entry"); eq(ran[1].text, "k running")
    eq(#fx.errors - errs, 6, "each failure reaches the error handler once per collect: C, J and K, twice")
    for i = #fx.errors, errs + 1, -1 do fx.errors[i] = nil end

    Stub("G", nil, function() return { text = "Farming" } end)
    Stub("H", nil, function() return nil end)
    Stub("I", nil, function() return { section = "x" } end)
    local _, running = T.Collect()
    eq(#running, 2, "running entries"); eq(running[1].text, "k running"); eq(running[2].text, "Farming")
    for i = #fx.errors, 1, -1 do fx.errors[i] = nil end
    fx.Done()
end

do
    local fx = Build({ empty = true, probe = false })
    local T = ns.HubToday
    Stub("Fine", Fn({ text = "fine" }), function() return { text = "fine running" } end)
    Stub("Crashed", Fn({ text = "crashed" }), function() return { text = "crashed running" } end)
    fx.hubFx.SetFailed("Crashed", true)
    local ready, running = T.Collect()
    eq(#ready, 1, "a failed feature gives no today line"); eq(ready[1].text, "fine")
    eq(#running, 1, "and no running entry"); eq(running[1].text, "fine running")
    fx.Done()
end

do
    local fx = Build({ empty = true, probe = false })
    local asked = 0
    Stub("Count", function() asked = asked + 1; return { { text = "one" } } end)
    fx.Open()
    eq(asked, 1, "opening Today asks each provider once for the page and the rail count")
    asked = 0
    ns.Hub.Refresh(); fx.env.RunTimers()
    eq(asked, 1, "a refresh on Today asks once")
    ns.Hub.Open("helpers")
    asked = 0
    ns.Hub.Refresh(); fx.env.RunTimers()
    eq(asked, 1, "a refresh on another page asks once for the rail count")
    ns.Hub.Refresh(); fx.env.RunTimers()
    eq(asked, 2, "nothing is kept across refreshes")
    ns.HubToday.Collect(); ns.HubToday.Collect()
    eq(asked, 4, "a call outside a pass is never cached")
    fx.Done()
end

do
    local fx = Build({ empty = true, probe = false })
    local calls = { today = 0, running = 0, progress = 0, count = 0 }
    ns.Hub.AddFeature({ key = "Counted", title = "Counted", hub = { helper = false,
        today = function() calls.today = calls.today + 1 end,
        running = function() calls.running = calls.running + 1; return { text = "c" } end,
        progress = function() calls.progress = calls.progress + 1 end,
        section = { id = "counted", group = "track", order = 99, title = "Counted", build = function(h) return CreateFrame("Frame", nil, h) end, show = function() end,
            count = function() calls.count = calls.count + 1 end } } })
    ns.Hub.Open("today"); for k in pairs(calls) do calls[k] = 0 end
    ns.Hub.Refresh(); fx.env.RunTimers()
    eq(calls.today, 1, "one pass asks today once"); eq(calls.running, 1, "rail and page share one running call")
    eq(calls.count, 1, "the rail count is asked once"); eq(calls.progress, 0, "the Dashboard has no separate progress panel")
    for k in pairs(calls) do calls[k] = 0 end
    local page = fx.today
    fx.env.Fire(page, "OnUpdate", 1.0); fx.env.RunTimers()
    eq(calls.running, 1, "the one-second tick asks running once"); eq(calls.today, 0, "and today never")
    eq(calls.progress, 0); eq(calls.count, 0, "and redraws no rail count")
    for k in pairs(calls) do calls[k] = 0 end
    ns.Hub.Pass(function()
        ns.Hub.CountOf("counted"); ns.Hub.CountOf("counted"); ns.Hub.Running(); ns.Hub.Running()
    end)
    eq(calls.progress, 0, "retired progress panel is not queried"); eq(calls.count, 1, "CountOf is memoised"); eq(calls.running, 1)
    local before = calls.running; ns.Hub.Running(); ns.Hub.Running()
    eq(calls.running - before, 2, "outside a pass nothing is memoised")
    fx.Done()
end
