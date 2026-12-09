local focus
_G.GetMouseFoci = function() return { focus } end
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
    local errs = #fx.errors
    local A, B = Fn({ text = "a1" }), Fn({ text = "b1" }, { text = "b2" })
    Stub("A", A); Stub("B", B)
    local ready = T.Collect()
    eq(#ready, 3, "collects every line"); eq(ready[1].text, "a1", "in feature order")
    eq(ready[2].text, "b1")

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

local function Texts(list)
    local out = {}
    for _, f in ipairs(list) do out[#out + 1] = f.label:GetText() end
    return table.concat(out, "|")
end

for _, run in ipairs({ { name = "plain", atlases = "none" }, { name = "atlases", atlases = "all" }, { name = "skinned", skinned = true } }) do
    run.probe = false
    local fx = Build(run)
    local L = ns.UI.Layout
    local page = fx.today
    ok(page and page:IsShown(), run.name .. ": the Today page is built and shown")
    eq(page.title:GetText(), "Today"); eq(page.head:GetHeight(), L.HEADER_H)
    eq(#page.view.headers, 2, run.name .. ": two groups")
    local ready, running = page.view.headers[1], page.view.headers[2]
    eq(ready.label:GetText(), "Ready now"); eq(ready.count:GetText(), "2"); ok(ready.locked, "Ready header is locked")
    eq(running.label:GetText(), "Running"); eq(running.count:GetText(), "1"); ok(running.locked)
    eq(ready:GetHeight(), L.HEADER_H)
    eq(#page.view.rows, 3)
    ok(page.view.rows[3]:IsShown(), "all rows are shown")
    for _, row in ipairs(page.view.rows) do eq(row:GetHeight(), L.HEADER_H, "rows are HEADER_H high") end
    local link, plain, run1 = page.view.rows[1], page.view.rows[2], page.view.rows[3]
    ok(link.scripts.OnClick, "the line with a section is clickable")
    eq(link.where:GetText(), "Reputation", "its target section's rail title shows")
    ok(not plain.scripts.OnClick, "a line without a section has no click")
    ok(not plain.where, "and no section title")
    ok(run1.scripts.OnClick and run1.where:GetText() == "Helpers", "a running entry without a section links to Helpers")
    local opened
    local realOpen = ns.Hub.Open
    ns.Hub.Open = function(...) opened = { ... }; return realOpen(...) end
    fx.env.Fire(link, "OnClick")
    ns.Hub.Open = realOpen
    eq(ns.Hub.Current(), "reputation", "the click really opened the target page")
    fx.Open()
    eq(opened and opened[1], "reputation"); eq(opened and opened[2] and opened[2].faction, 529, "click opens the target")
    fx.env.Fire(link, "OnEnter")
    local tip = fx.env.tooltip
    eq(tip.lines[1] and tip.lines[1].left, "Open Reputation", "the tooltip names the target section")
    local gr, gg, gb = ns.UI.Style.Color("gold")
    eq(tip.lines[1].r, gr, "in gold"); eq(tip.lines[1].g, gg); eq(tip.lines[1].b, gb)
    local hr = ns.UI.Style.Color("grey")
    eq(tip.lines[2].r, hr, "and the line text in grey")
    eq(tip.lines[2] and tip.lines[2].left, link.item.text, "and the full line text")
    ok(link.hl:IsShown(), "a clickable row washes on hover")
    local area = page.area
    focus, area.mouseOver = link, true
    ns.Hub.Refresh(); fx.env.RunTimers()
    ok(link.hl:IsShown(), "a row under the mouse keeps its wash across a refresh")
    ok(fx.env.tooltip.shown and fx.env.tooltip.owner == link, "and its tooltip")
    area.mouseOver = false
    ns.Hub.Refresh(); fx.env.RunTimers()
    ok(not link.hl:IsShown(), "a row outside the viewport gets no wash")
    ok(not (fx.env.tooltip.shown and fx.env.tooltip.owner == link), "and no tooltip")
    area.mouseOver, focus = true, nil
    ns.Hub.Refresh(); fx.env.RunTimers()
    ok(not link.hl:IsShown(), "a row that is not the mouse focus gets no wash")
    ok(not (fx.env.tooltip.shown and fx.env.tooltip.owner == link), "and no tooltip")
    area.mouseOver = false
    fx.env.Fire(link, "OnLeave")
    ok(not link.hl:IsShown(), "and clears on leave")
    fx.env.Fire(plain, "OnEnter")
    ok(not plain.hl, "a row without a section has no wash")
    ok(not fx.env.tooltip.shown or fx.env.tooltip.owner ~= plain, "and no tooltip while its text is not cut")
    local isCut = ns.UI.IsCut
    ns.UI.IsCut = function() return true end
    fx.env.Fire(plain, "OnEnter")
    ns.UI.IsCut = isCut
    eq(fx.env.tooltip.lines[1] and fx.env.tooltip.lines[1].left, plain.item.text, "a cut row shows its full text")
    fx.env.Fire(plain, "OnLeave")

    fx.farm.entry = { text = "Farming", section = "reputation", target = { faction = 7 } }
    ns.Hub.Refresh(); fx.env.RunTimers()
    local farm = page.view.rows[3]
    eq(farm.where:GetText(), "Reputation", "a running entry with a section links to it")
    opened = nil
    ns.Hub.Open = function(...) opened = { ... }; return realOpen(...) end
    fx.env.Fire(farm, "OnClick")
    ns.Hub.Open = realOpen
    eq(opened[1], "reputation"); eq(opened[2].faction, 7, "and opens it with its target")
    fx.Open()
    fx.farm.entry = { text = "Farming" }
    ns.Hub.Refresh(); fx.env.RunTimers()
    farm = page.view.rows[3]
    eq(farm.where:GetText(), "Helpers", "a running entry without a section links to Helpers")
    opened = nil
    ns.Hub.Open = function(...) opened = { ... }; return realOpen(...) end
    fx.env.Fire(farm, "OnClick")
    ns.Hub.Open = realOpen
    eq(opened[1], "helpers"); eq(opened[2], nil)
    fx.Open()

    fx.rep.lines = { { text = "Only one" } }
    ns.Hub.Refresh()
    fx.env.RunTimers()
    eq(page.view.headers[1].count:GetText(), "1", run.name .. ": Refresh redraws the new count")
    eq(Texts({ page.view.rows[1] }), "Only one")
    fx.rep.lines = {}
    ns.Hub.Refresh(); fx.env.RunTimers()
    eq(page.view.headers[1].count:GetText(), "0", "ready empty, running not: Ready shows 0")
    ok(page.note and page.note:IsShown() and page.note:GetText() == "Nothing ready right now.", "with the one grey line")
    eq(page.note.points[1][4], L.LABEL_X, "at LABEL_X")
    fx.Done()
end

do
    local fx = Build({ empty = true, probe = false })
    local page = fx.today
    ok(page.empty:IsShown(), "empty: the empty state shows")
    eq(page.empty.heading:GetText(), "Nothing ready right now.")
    ok(not page.area:IsShown(), "and the list is hidden")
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
