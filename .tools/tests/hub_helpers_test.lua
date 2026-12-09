local focus
_G.GetMouseFoci = function() return { focus } end
local Build = setfenv(assert(loadfile(".tools/tests/hub_pages_fixture.lua")), getfenv(1))()

local function Add(key, hub, extra)
    local spec = { key = key, title = key, description = key .. " description", hub = hub }
    for k, v in pairs(extra or {}) do spec[k] = v end
    ns.Hub.AddFeature(spec)
    return spec
end

local function Find(groups, key)
    for _, g in ipairs(groups) do
        for _, row in ipairs(g.rows) do
            if row.key == key then return row, g end
        end
    end
end

do
    local fx = Build({ empty = true, probe = false })
    local H = ns.HubHelpers
    local launched, opened, toggled = 0, {}, 0
    local running = false
    local realOpen = ns.Hub.Open
    ns.Hub.Open = function(...) opened[#opened + 1] = { ... }; return true end

    Add("Hidden", { helper = false })
    Add("Plain", nil, { launcher = { text = "Open", onClick = function() launched = launched + 1 end }, options = function() return {} end })
    Add("NoLauncher", {})
    Add("Sectioned", { section = { id = "x", group = "tools", order = 60, title = "X", build = function() end, show = function() end } },
        { launcher = { text = "Open", onClick = function() launched = launched + 100 end } })
    Add("Toggler", { helper = { state = function() return "Running", "green" end, running = function() return running end, toggle = function() toggled = toggled + 1 end } },
        { launcher = { text = "Open", onClick = function() launched = launched + 1000 end } })
    Add("Overrides", { helper = { open = function() launched = launched + 10000 end } },
        { launcher = { text = "Open", onClick = function() launched = launched + 1 end } })
    Add("Gated", {}, { requires = { "Auctionator" }, options = function() return {} end, launcher = { text = "Open", onClick = function() end } })
    Add("Off", { helper = { state = function() return "never", "green" end } }, { launcher = { text = "Open", onClick = function() end } })
    fx.hubFx.SetRunning("Off", false)
    Add("Broken", { helper = { state = function() error("state boom") end } })
    Add("Quality", {}, { tab = "qol" })
    Add("Third", {}, { tab = "thirdparty" })
    Add("Odd", {}, { tab = "nonsense" })

    local errs = #fx.errors
    local groups = H.Groups()
    local stateErrors = #fx.errors - errs
    eq(#groups, 3, "three groups")
    eq(groups[1].id, "helpers"); eq(groups[1].label, "Helpers")
    eq(groups[2].id, "qol"); eq(groups[2].label, "QoL")
    eq(groups[3].id, "thirdparty"); eq(groups[3].label, "3rd Party")
    ok(not Find(groups, "Hidden"), "helper false hides the row")
    eq(Find(groups, "Quality") and select(2, Find(groups, "Quality")).id, "qol", "tab qol")
    eq(select(2, Find(groups, "Odd")).id, "helpers", "an unknown tab falls into Helpers")

    local row = Find(groups, "Plain")
    eq(row.title, "Plain"); eq(row.description, "Plain description")
    ok(row.open and row.settings and not row.toggle, "hub nil gives a default row: Open and Settings")
    row.open()
    eq(launched, 1, "Open = the launcher")
    row.settings()
    eq(fx.hubFx.calls.featureOptions[1], "Plain", "Settings opens the feature's options")
    local none = Find(groups, "NoLauncher")
    ok(not none.open and not none.settings and not none.toggle and none.state == nil, "no launcher and no options: no controls")

    local sec = Find(groups, "Sectioned")
    sec.open()
    eq(opened[1][1], "x", "section default Open opens the section")
    eq(launched, 1, "and not the launcher")

    local tog = Find(groups, "Toggler")
    ok(tog.toggle and not tog.open, "toggle suppresses launcher Open")
    eq(tog.toggleLabel, "Start", "Start while not running")
    eq(tog.state, "Running"); eq(tog.stateColor, "green")
    running = true
    eq(Find(H.Groups(), "Toggler").toggleLabel, "Stop", "Stop while running")
    local refreshed = 0
    local realRefresh = ns.Hub.Refresh
    ns.Hub.Refresh = function() refreshed = refreshed + 1 end
    tog.toggle()
    ns.Hub.Refresh = realRefresh
    eq(toggled, 1, "a click calls toggle"); eq(refreshed, 1, "then Hub.Refresh")

    Find(groups, "Overrides").open()
    eq(launched, 10001, "open overrides the launcher")

    local gated = Find(groups, "Gated")
    eq(gated.state, "Requires: Auctionator"); eq(gated.stateColor, "grey")
    ok(not gated.toggle and not gated.open and not gated.settings, "gated: no actions")
    fx.hubFx.SetLoaded("Auctionator", true)
    ok(Find(H.Groups(), "Gated").open, "once loaded it is a normal row")
    fx.hubFx.SetLoaded("Auctionator", false)

    local off = Find(groups, "Off")
    eq(off.state, "Off"); eq(off.stateColor, "grey")
    ok(off.settings and not off.open and not off.toggle, "off: Settings only")

    local broken = Find(groups, "Broken")
    ok(broken and broken.state == nil, "an erroring state keeps the row without a state")
    eq(stateErrors, 1, "and reaches the error handler once")
    for i = #fx.errors, 1, -1 do fx.errors[i] = nil end
    ns.Hub.Open = realOpen
    fx.Done()
end

local function Names(list)
    local out = {}
    for _, row in ipairs(list) do out[#out + 1] = row.title:GetText() end
    return table.concat(out, "|")
end

for _, run in ipairs({ { name = "plain", atlases = "none" }, { name = "atlases", atlases = "all" }, { name = "skinned", skinned = true } }) do
    run.empty, run.probe = true, false
    local fx = Build(run)
    local L = ns.UI.Layout
    local running, toggled = false, 0
    Add("Tracker", { helper = { state = function() return "Idle", "grey" end, running = function() return running end, toggle = function() toggled = toggled + 1 end } },
        { options = function() return {} end })
    Add("Opener", {}, { launcher = { text = "Open", onClick = function() end } })
    Add("Gated", {}, { requires = { "Auctionator" } })
    Add("Mute", {}, { description = false })
    Add("Quality", {}, { tab = "qol" })
    fx.OpenHelpers()
    local page = fx.helpers
    ok(page and page:IsShown(), run.name .. ": the Helpers page is built and shown")
    eq(page.title:GetText(), "Helpers"); eq(page.head:GetHeight(), L.HEADER_H)
    eq(#page.view.headers, 2, run.name .. ": two groups")
    eq(page.view.headers[1].label:GetText(), "Helpers"); eq(page.view.headers[1].count:GetText(), "4")
    eq(page.view.headers[2].label:GetText(), "QoL"); ok(page.view.headers[2].locked)
    eq(Names(page.view.rows), "Tracker|Opener|Gated|Mute|Quality")
    for _, row in ipairs(page.view.rows) do
        eq(row:GetHeight(), 36, run.name .. ": rows are 36 px high")
        eq(row.title:GetText(), row.data.title)
    end
    local t, o, g = page.view.rows[1], page.view.rows[2], page.view.rows[3]
    eq(t.title.points[1][4], L.LABEL_X, "title at LABEL_X")
    eq(t.desc:GetText(), "Tracker description")
    eq(t.state:GetText(), "Idle")
    ok(t.startButton:IsShown() and t.gear:IsShown() and not t.openButton:IsShown(), "tracker: Start and gear, no Open")
    eq(t.startButton:GetText(), "Start"); eq(t.startButton.width, 64); eq(t.startButton.height, 22)
    eq(t.startButton.template, "UIMenuButtonStretchTemplate")
    eq(t.gear.width, 20); eq(t.gear.height, 20)
    ok(o.openButton:IsShown() and not o.startButton:IsShown() and not o.gear:IsShown(), "opener: Open only")
    eq(o.openButton:GetText(), "Open"); eq(o.openButton.width, 64)
    ok(not g.startButton:IsShown() and not g.openButton:IsShown() and not g.gear:IsShown(), "gated: no controls")
    eq(g.state:GetText(), "Requires: Auctionator")
    eq(o.openButton.points[1][4], t.openButton.points[1][4], "slots keep their place whichever control is absent")
    eq(o.state.points[1][4], t.state.points[1][4], "so the state column lines up")
    eq(o.state:GetWidth(), t.state:GetWidth())

    local gr, gg, gb = ns.UI.Style.Color("gold")
    local hr = ns.UI.Style.Color("grey")
    fx.env.Fire(t.startButton, "OnEnter")
    local tip = fx.env.tooltip
    eq(tip.lines[1].left, "Start"); eq(tip.lines[1].r, gr); eq(tip.lines[1].g, gg); eq(tip.lines[1].b, gb)
    eq(tip.lines[2].left, "Tracker"); eq(tip.lines[2].r, hr, "feature title in grey")
    fx.env.Fire(t.startButton, "OnLeave")
    fx.env.Fire(o.openButton, "OnEnter")
    eq(fx.env.tooltip.lines[1].left, "Open"); eq(fx.env.tooltip.lines[2].left, "Opener")
    fx.env.Fire(o.openButton, "OnLeave")
    fx.env.Fire(t.gear, "OnEnter")
    eq(fx.env.tooltip.lines[1].left, "Settings"); eq(fx.env.tooltip.lines[1].r, gr, "Settings in gold")
    eq(fx.env.tooltip.lines[2].left, "Tracker"); eq(fx.env.tooltip.lines[2].r, hr)
    fx.env.Fire(t.gear, "OnLeave")
    fx.env.Fire(t, "OnEnter")
    tip = fx.env.tooltip
    eq(tip.lines[1].left, "Tracker"); eq(tip.lines[1].r, gr, "the row's tooltip: gold title")
    eq(tip.lines[2].left, "Tracker description"); ok(tip.lines[2].r ~= hr, "and the description in white")
    fx.env.Fire(t, "OnLeave")

    local mute = page.view.rows[4]
    fx.env.tooltip.shown = false
    ok(mute.hl and not mute.hl:IsShown(), "the wash starts hidden")
    fx.env.Fire(mute, "OnEnter")
    ok(mute.hl:IsShown(), "hover washes the row")
    ok(not (fx.env.tooltip.shown and fx.env.tooltip.owner == mute), "a feature with no description and no state shows no row tooltip")
    fx.env.Fire(mute, "OnLeave")
    ok(not mute.hl:IsShown(), "the wash clears on leave")
    fx.env.Fire(t, "OnEnter")
    fx.env.Fire(t.startButton, "OnEnter")
    t.IsMouseOver = function() return true end
    fx.env.Fire(t, "OnLeave")
    ok(t.hl:IsShown(), "the wash stays while the mouse is on a child button")
    t.IsMouseOver = nil
    fx.env.Fire(t.startButton, "OnLeave")
    t.mouseOver = false
    fx.env.Fire(t.startButton, "OnLeave")
    ok(not t.hl:IsShown(), "and clears once the mouse has left the row")
    local area = page.area
    focus, area.mouseOver = t, true
    ns.Hub.Refresh(); fx.env.RunTimers()
    ok(t.hl:IsShown(), "a redraw keeps the wash under the mouse")
    ok(fx.env.tooltip.shown and fx.env.tooltip.owner == t, "and the row's tooltip")
    focus = t.startButton
    ns.Hub.Refresh(); fx.env.RunTimers()
    ok(t.hl:IsShown(), "a button of the row keeps the wash")
    ok(not (fx.env.tooltip.shown and fx.env.tooltip.owner == t), "but the row shows no tooltip")
    area.mouseOver, focus = false, t
    ns.Hub.Refresh(); fx.env.RunTimers()
    ok(not t.hl:IsShown(), "a row outside the viewport gets no wash")
    ok(not (fx.env.tooltip.shown and fx.env.tooltip.owner == t), "and no tooltip")
    area.mouseOver, focus = true, nil
    ns.Hub.Refresh(); fx.env.RunTimers()
    ok(not t.hl:IsShown(), "a row that is not the mouse focus gets no wash")
    ok(not (fx.env.tooltip.shown and fx.env.tooltip.owner == t), "and no tooltip")
    area.mouseOver = false
    fx.env.Fire(t, "OnEnter"); fx.env.Fire(t, "OnHide")
    ok(not t.hl:IsShown(), "hiding the row clears the wash")
    fx.env.Fire(t.startButton, "OnClick")
    eq(toggled, 1, "Start calls toggle")
    running = true
    fx.env.RunTimers()
    eq(t.startButton:GetText(), "Stop", "the page redrew with Stop after the click")
    ok(fx.helpers.view.rows[1] == t, "the row is reused")
    eq(#fx.errors, 0)

    fx.env.Fire(t.gear, "OnClick")
    eq(fx.hubFx.calls.featureOptions[1], "Tracker", "the gear opens the feature's options")
    area = page.area
    area:SetScroll(20)
    ns.Hub.Refresh(); fx.env.RunTimers()
    eq(area:GetScroll(), area:GetScroll(), "a refresh keeps a valid scroll")
    fx.Done()
end

do
    local fx = Build({ empty = true, probe = false })
    fx.OpenHelpers()
    ok(fx.helpers.empty:IsShown(), "with no helper the empty state shows")
    ok(not fx.helpers.area:IsShown(), "and the list is hidden")
    fx.Done()
end

do
    local fx = Build({ empty = true, probe = false })
    local launched = 0
    ns.Hub.AddFeature({ key = "Crashed", title = "Crashed", description = "d", options = function() return {} end,
        launcher = { text = "Open", onClick = function() launched = launched + 1 end },
        hub = { helper = { state = function() return "Running", "green" end, running = function() return true end, toggle = function() end } } })
    fx.hubFx.SetFailed("Crashed", true)
    local row
    for _, g in ipairs(ns.HubHelpers.Groups()) do
        for _, r in ipairs(g.rows) do if r.key == "Crashed" then row = r end end
    end
    ok(row, "a failed feature keeps its row")
    ok(row.settings and not row.open and not row.toggle and not row.state, "a failed feature offers only Settings")
    fx.Done()
end
