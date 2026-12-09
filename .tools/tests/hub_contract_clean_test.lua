local Build = setfenv(assert(loadfile(".tools/tests/hub_pages_fixture.lua")), getfenv(1))()

local fn = function() end
do
    local fx = Build({ empty = true, probe = false })
    local C = ns.HubContract
    local line = C.Line({ text = "Quest turn-ins", color = "green", section = "route", target = { a = 1 }, value = 2, valueColor = "green",
        icon = "add", iconFile = 134400, detail = "Wild Guardians", action = { icon = "add", verb = "Add to the route", run = fn }, junk = 1 })
    eq(line.text, "Quest turn-ins"); eq(line.value, "2", "a number value becomes text"); eq(line.junk, nil, "unknown fields are not copied")
    eq(line.action.verb, "Add to the route"); eq(line.action.run, fn)
    eq(C.Line({ color = "green" }), nil, "no text, no line"); eq(C.Line({ text = "" }), nil); eq(C.Line("x"), nil)
    local bad = C.Line({ text = "t", target = 5, detail = "", iconFile = {}, action = { verb = "x", run = fn } })
    eq(bad.target, nil); eq(bad.detail, nil); eq(bad.iconFile, nil); eq(bad.action, nil, "an action without icon is dropped")
    local e = C.Entry({ text = "Fishing", bar = { cur = 5, max = 0 }, paused = "yes", pause = fn, stop = 3 })
    eq(e.bar, nil); eq(e.paused, nil); eq(e.pause, fn); eq(e.stop, nil)
    eq(C.Entry({ text = "R", bar = { cur = 1, max = 4, reaction = 6 } }).bar.reaction, 6)
    eq(C.Entry({ text = "R", paused = true }).paused, true)
    local cell = C.Cell({ title = "Books", value = "31 / 40", cur = 31, max = 40, ticks = { 0.25, "x", 1.5, 0.5 } })
    eq(#cell.ticks, 2); eq(cell.ticks[2], 0.5)
    eq(C.Cell({ title = "Route", value = "No route", cur = 3 }).cur, nil, "cur without max is dropped")
    eq(C.Cell({ title = "Route", value = "No route", tip = "Full message." }).tip, "Full message.")
    eq(C.Cell({ title = "Route", value = "No route", tip = 4 }).tip, nil, "a non-string tip is dropped")
    eq(C.Cell({ title = "Route" }), nil); eq(C.Cell({ title = "R", value = "x", ticks = { 2 } }).ticks, nil, "an emptied tick list is dropped")

    eq(C.Entry({ text = "R", bar = { cur = 1, max = math.huge } }).bar, nil, "an infinite max drops the bar")
    eq(C.Entry({ text = "R", bar = { cur = 0 / 0, max = 4 } }).bar, nil, "NaN drops the bar")
    local inf = C.Cell({ title = "T", value = "v", cur = math.huge, max = 4 })
    eq(inf.cur, nil); eq(inf.max, nil)
    eq(C.Cell({ title = "T", value = "v", cur = 1, max = math.huge }).max, nil)
    eq(C.Line({ text = "t", value = math.huge }).value, nil, "an infinite value is dropped")

    eq(C.Count("31/40", "done"), "31/40"); eq(select(2, C.Count("31/40", "done")), "done")
    eq(C.Count(5), nil); eq(C.Count(""), nil); eq(C.Count(nil, "done"), nil)
    eq(select(2, C.Count("x", {})), nil); eq(select(2, C.Count("x", "")), nil)

    local errs = #fx.errors
    ns.Hub.AddFeature({ key = "Probe2", title = "Probe2", hub = { helper = false,
        today = function() return { { text = "ok" }, { text = "t", bar = "x", target = 5 } } end,
        running = function() return { text = "r", bar = { max = -1 } } end } })
    local ready, running = ns.HubToday.Collect()
    eq(#ready, 2, "both lines survive a malformed optional field"); eq(ready[2].text, "t"); eq(ready[2].target, nil)
    eq(#running, 1); eq(running[1].text, "r"); eq(running[1].bar, nil)
    eq(#fx.errors, errs, "no error reached the handler")

    ns.Hub.AddFeature({ key = "Probe3", title = "Probe3", hub = { helper = false, running = function() return { text = "colored", color = "red" } end } })
    local _, shown = ns.HubToday.Collect()
    eq(shown[#shown].color, nil, "an entry carries no color")
    ns.Hub.Open("today")
    eq(#fx.errors, errs, "drawing an entry with a stray color raises nothing")

    local secretText, secretNum = "SECRET", 7
    local wasSecret = _G.issecretvalue
    _G.issecretvalue = function(v) return v == secretText or v == secretNum or v == false end
    eq(C.Entry({ text = "R", paused = false }).paused, nil, "a secret flag is dropped")
    eq(C.Line({ text = secretText }), nil, "a secret text makes no line")
    local sl = C.Line({ text = "t", detail = secretText, value = secretNum, section = secretText })
    eq(sl.detail, nil); eq(sl.value, nil); eq(sl.section, nil)
    eq(C.Entry({ text = "R", bar = { cur = secretNum, max = 9 } }).bar, nil, "a secret number drops the bar")
    eq(C.Cell({ title = "T", value = secretNum }), nil, "a secret value is no value")
    eq(C.Count(secretText, "done"), nil, "a secret count text is no count")
    eq(select(2, C.Count("x", secretText)), nil, "a secret style is dropped"); eq((C.Count("x", secretText)), "x")
    errs = #fx.errors
    ns.Hub.AddFeature({ key = "Probe4", title = "Probe4", hub = { helper = false,
        today = function() return { { text = secretText }, { text = "kept" } } end,
        running = function() return { text = secretText } end } })
    local r2, run2 = ns.HubToday.Collect()
    ok(r2[#r2].text == "kept", "the plain line survives next to a secret one")
    for _, entry in ipairs(run2) do ok(entry.text ~= secretText, "no secret entry is kept") end
    eq(#fx.errors, errs, "a secret value raises nothing")
    _G.issecretvalue = wasSecret
end
