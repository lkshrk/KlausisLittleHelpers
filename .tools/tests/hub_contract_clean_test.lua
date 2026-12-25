local Build = setfenv(assert(loadfile(".tools/tests/hub_pages_fixture.lua")), getfenv(1))()

local fn = function() end
do
    local fx = Build({ empty = true, probe = false })
    local C = ns.HubContract
    local e = C.Entry({ text = "Fishing", detail = "3 items", bar = { cur = 1, max = 4 }, value = "1 min", paused = true, pause = fn, stop = fn })
    eq(e.detail, "3 items")
    for _, key in ipairs({ "bar", "value", "paused", "pause", "stop" }) do eq(e[key], nil, "an entry has no " .. key) end


    eq(C.Count("31/40", "done"), "31/40"); eq(select(2, C.Count("31/40", "done")), "done")
    eq(C.Count(5), nil); eq(C.Count(""), nil); eq(C.Count(nil, "done"), nil)
    eq(select(2, C.Count("x", {})), nil); eq(select(2, C.Count("x", "")), nil)

    local errs = #fx.errors
    ns.Hub.AddFeature({ key = "Probe2", title = "Probe2", hub = { helper = false,
        running = function() return { text = "r", detail = 5 } end } })
    local running = ns.Hub.Running()
    eq(#running, 1); eq(running[1].text, "r"); eq(running[1].detail, nil)
    eq(#fx.errors, errs, "no error reached the handler")

    ns.Hub.AddFeature({ key = "Probe3", title = "Probe3", hub = { helper = false, running = function() return { text = "colored", color = "red" } end } })
    local shown = ns.Hub.Running()
    eq(shown[#shown].color, nil, "an entry carries no color")
    ns.Hub.Open("helpers")
    eq(#fx.errors, errs, "drawing an entry with a stray color raises nothing")

    local secretText, secretNum = "SECRET", 7
    local wasSecret = _G.issecretvalue
    _G.issecretvalue = function(v) return v == secretText or v == secretNum or v == false end
    eq(C.Count(secretText, "done"), nil, "a secret count text is no count")
    eq(select(2, C.Count("x", secretText)), nil, "a secret style is dropped"); eq((C.Count("x", secretText)), "x")
    errs = #fx.errors
    ns.Hub.AddFeature({ key = "Probe4", title = "Probe4", hub = { helper = false,
        running = function() return { text = secretText } end } })
    local run2 = ns.Hub.Running()
    for _, entry in ipairs(run2) do ok(entry.text ~= secretText, "no secret entry is kept") end
    eq(#fx.errors, errs, "a secret value raises nothing")
    _G.issecretvalue = wasSecret
end
