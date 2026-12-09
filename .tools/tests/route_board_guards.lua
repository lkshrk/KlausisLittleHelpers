-- Runs in the calling test's environment (setfenv): ok, eq and the fixtures' globals are that file's.
local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
local Build = setfenv(assert(loadfile(".tools/tests/route_page_fixture.lua")), getfenv(1))()
local GRID = assert(loadfile(".tools/tests/hub_grid.lua"))()
local Checks = assert(loadfile(".tools/tests/layout_panel_checks.lua"))()

local STATES = { "none", "typical", "full", "paused", "finished", "off", "notReady", "combat", "mixed", "untimed", "long", "capOne", "reloaded" }
local LAYOUT = { one = true, typical = true, full = true }
local G = { STATES = STATES }

local Hidden = setfenv(assert(loadfile(".tools/tests/today_page_guards.lua")), getfenv(1))().Hidden

local function Lists(W)
    return {
        controls = W.Allow(HUB.Join(HUB.controls, {
            { "routeStopRow", "Stops panel row, 36 px" },
            { "twoLineRow", "Add panel row, 26 px" },
        })),
        highlights = W.Allow({}),
        alphas = W.Allow({ { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9): title bar" } }),
        blanks = W.Allow({}),
        meaning = W.Allow({
            { "done:routeStopRow.doneIcon", "a done leg's number slot on the Stops panel" },
            { "done:twoLineRow.icon", "an Add row whose stops are all in the route" },
            { "done:panel.icon", "a passed travel step in the Next stop panel's Getting there column" },
            { "done:iconButton.icon", "the Add row's source switch: an on/off check, drawn with the same file as the done check when no atlas exists" },
        }),
    }
end

local function Run(run, state, extra)
    local opts = { atlases = run.atlases, skinned = run.skinned, realWidths = run.realWidths, state = state }
    for k, v in pairs(extra or {}) do opts[k] = v end
    return Build(opts)
end

function G.Design(ctx)
    local W, Walk, Report, Controls = ctx.W, ctx.Walk, ctx.Report, ctx.Controls
    local lists = Lists(W)
    local fx = Run({ atlases = "all" }, "typical")
    local L = fx.ns.UI.Layout
    local row = fx.page.stopRows[2]
    row:SetHeight(30)
    local found = table.concat(Controls(fx.page, W.Allow({ { "routeStopRow", "seed" }, { "twoLineRow", "seed" } }), L), "; ")
    ok(found:find("routeStopRow at " .. row:GetWidth() .. "x30", 1, true), "seeded: a 30 px stop row is flagged: " .. found)
    row:SetHeight(36)
    local add = fx.page.byName.add.rows[2]
    add:SetHeight(30)
    found = table.concat(Controls(fx.page, W.Allow({ { "routeStopRow", "seed" }, { "twoLineRow", "seed" } }), L), "; ")
    ok(found:find("twoLineRow at " .. add:GetWidth() .. "x30", 1, true), "seeded: a 30 px Add row is flagged: " .. found)
    add:SetHeight(L.HEADER_H)
    fx.Done()
    for _, run in ipairs({ { name = "all atlases", atlases = "all" }, { name = "no atlases", atlases = "none" }, { name = "skinned", skinned = true } }) do
        local f = Run(run, "typical")
        for _, state in ipairs(STATES) do
            f.SetState(state)
            local what = "route, " .. run.name .. ", " .. state .. ": "
            local function Check(list, label) Report(list, what .. label) end
            local restore = Hidden(f.hub)
            Walk(f, lists, run, "", f.ns.UI.Layout, Check)
            restore()
        end
        f.Done()
    end
    for _, key in ipairs({ "controls", "highlights", "alphas", "blanks", "meaning" }) do
        Report(lists[key].Unused(), "stale Route " .. key .. " allowlist entries")
    end
end

local QUIET_UNCUT = { summaryHit = true, titleHit = true, ["rows[]"] = true, ["lines[]"] = true, factLine = true, twoLineRow = true }

local function Hoverable(page, W, cut)
    local n = 0
    W.Each(page, function(o)
        if not (o.scripts and o.scripts.OnEnter and W.Visible(o, page)) then return end
        if cut or not QUIET_UNCUT[W.Kind(o) or W.Label(o)] then n = n + 1 end
    end)
    return n
end

function G.Tooltips(ctx)
    local W, Hover = ctx.W, ctx.Hover
    local plain = W.Allow(HUB.Join(HUB.plain, {
        { "titleHit", "cut panel header text, shown in full" },
        { "summaryHit", "cut band text, shown in full" },
        { "rows[]", "the Next stop head's cut name or lines, shown in full" },
    }))
    local item, titleOnly = W.Allow({}), W.Allow({})
    for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true } }) do
        local fx = Run(run, "typical")
        local UI = fx.ns.UI
        for _, state in ipairs(STATES) do
            fx.SetState(state)
            local what = "route, " .. run.name .. ", " .. state
            local function Pass(label, least)
                local bad = Hover(fx.hub, fx.env.Fire, UI, plain, item, titleOnly)
                local _, seen = Hover(fx.page, fx.env.Fire, UI, W.Allow({}), W.Allow({}), W.Allow({}))
                ok(least >= 8, what .. ": " .. label .. " bar keeps at least 8: " .. least)
                ok(seen >= least, what .. ": " .. label .. " tooltips were shown: " .. seen .. ", want at least " .. least)
                ok(#bad == 0, what .. ": " .. label .. " tooltip shapes: " .. table.concat(bad, "; "))
            end
            Pass("rows and tools", Hoverable(fx.page, W, false))
            local isCut = UI.IsCut
            UI.IsCut = function() return true end
            Pass("cut text", Hoverable(fx.page, W, true))
            UI.IsCut = isCut
        end
        fx.Done()
    end
    local seed = Run({}, "typical")
    local row = seed.page.stopRows[3]
    local enter = row.scripts.OnEnter
    row:SetScript("OnEnter", function() end)
    local isCut = seed.ns.UI.IsCut
    seed.ns.UI.IsCut = function() return true end
    local _, quiet = Hover(seed.page, seed.env.Fire, seed.ns.UI, W.Allow({}), W.Allow({}), W.Allow({}))
    local want = Hoverable(seed.page, W, true)
    seed.ns.UI.IsCut = isCut
    ok(quiet < want, "seeded: a silent stop row drops the count under the derived bar: " .. quiet .. " of " .. want)
    row:SetScript("OnEnter", enter)
    seed.Done()
    ok(#plain.Unused() == 0, "stale Route tooltip allowlist entries: " .. table.concat(plain.Unused(), ", "))
end

local MAX_BLANK = 80
local BLANK_EXEMPT = {}

local function Blanks(page)
    local out = {}
    for _, panel in ipairs(page.panels) do
        if panel.body:IsShown() then
            local _, by, _, bh = GRID.Rect(panel.body, page)
            local low
            for _, c in ipairs(panel:Body().children) do
                if c:IsShown() then
                    local _, y, _, h = GRID.Rect(c, page)
                    if y and (not low or y + h > low) then low = y + h end
                end
            end
            out[panel.gridName] = by and math.max(0, by + bh - (low or by)) or 0
        end
    end
    return out
end

local function TooBlank(page, state, allow)
    local bad = {}
    for name, blank in pairs(Blanks(page)) do
        if blank > MAX_BLANK and not (allow and allow.Match(state .. ": " .. name)) then bad[#bad + 1] = name .. " leaves " .. blank .. " px blank" end
    end
    table.sort(bad)
    return bad
end

local function Plain(text) return ((text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function TipText(env)
    local parts = {}
    for _, l in ipairs(env.tooltip.lines or {}) do
        parts[#parts + 1] = tostring(l.left or "")
        if l.right then parts[#parts + 1] = tostring(l.right) end
    end
    return table.concat(parts, "\n")
end

local function Cuts(fx, W, allow)
    local UI, page, bad = fx.ns.UI, fx.page, {}
    W.Each(page, function(o)
        if o.kind ~= "FontString" or not W.Visible(o, page) or (o:GetText() or "") == "" or not UI.IsCut(o) then return end
        local text = Plain(o:GetText())
        local owner = o.parent
        while owner and owner ~= page and not (owner.scripts and owner.scripts.OnEnter) do owner = owner.parent end
        local label = W.Label(o)
        local shown = false
        if owner and owner ~= page then
            fx.env.Fire(owner, "OnEnter")
            shown = TipText(fx.env):find(text, 1, true) ~= nil
            fx.env.Fire(owner, "OnLeave")
        end
        if not shown and not allow.Match(label) then bad[#bad + 1] = label .. " cut without its full text on hover: " .. text end
    end)
    return bad
end

local function Bottoms(page)
    local low, list = {}, {}
    for _, panel in ipairs(page.panels) do
        local x, y, _, h = GRID.Rect(panel, page)
        if x then low[x] = math.max(low[x] or 0, y + h) end
    end
    for x, b in pairs(low) do list[#list + 1] = x .. ":" .. b end
    table.sort(list)
    return low, list
end

local WHOLE_LINE2 = { typical = true, full = true, long = true, reloaded = true }

local function Line2Cuts(fx)
    local out = {}
    for i, row in ipairs(fx.page.stopRows) do
        if fx.ns.UI.IsCut(row.detail) then out[#out + 1] = "row " .. i .. " " .. row.detail:GetText() end
    end
    return out
end

local function BandOf(fx, ctx)
    local UI = fx.ns.UI
    fx.page.cells = {}
    local bad = Checks.BandProblems(fx.page, ctx, UI.Layout, UI)
    fx.page.cells = nil
    return bad
end

local function LayoutSeeds(fx, ctx, rhythm)
    local row = fx.page.stopRows[9]
    local w = row.detail:GetWidth()
    eq(#Line2Cuts(fx), 0, "typical at real widths: every line 2 whole")
    row.detail:SetWidth(w - 40)
    local cut = table.concat(Line2Cuts(fx), "; ")
    ok(cut:find("row 9", 1, true) ~= nil, "seeded: a line 2 cut 40 px short is flagged: " .. cut)
    row.detail:SetWidth(w)
    local UI, W = fx.ns.UI, ctx.W
    local stops = fx.page.byName.stops
    local sp = stops.points[1]
    sp[5] = sp[5] - 1
    local found = table.concat(GRID.Judge("route", fx.page, UI, nil, rhythm), "; ")
    ok(found:find("stops", 1, true) ~= nil, "seeded: the Stops panel 1 px down is flagged: " .. found)
    sp[5] = sp[5] + 1
    local rp = fx.page.stopRows[4].points[1]
    rp[5] = rp[5] - 3
    found = table.concat(Checks.PanelProblems(stops, ctx, UI.Layout, UI), "; ")
    ok(found:find("row 4", 1, true) ~= nil, "seeded: a stop row 3 px down is flagged: " .. found)
    rp[5] = rp[5] + 3
    local cur = fx.page.byName.current
    local items = cur.items
    items:Hide()
    local blank = table.concat(TooBlank(fx.page, "typical"), "; ")
    ok(blank:find("current", 1, true) ~= nil, "seeded: a Next stop panel with a hole under it is flagged: " .. blank)
    items:Show()
    eq(#TooBlank(fx.page, "typical"), 0, "restored: no blank")
    local stale = W.Allow({ { "typical: stops", "seed: never needed" } })
    TooBlank(fx.page, "typical", stale)
    eq(table.concat(stale.Unused(), ","), "typical: stops", "seeded: an exemption that excuses no blank is stale")
    local foot = stops.footerText
    local text = foot:GetText()
    foot:SetText("Plan route puts these in the fastest order from where you stand.")
    found = table.concat(Cuts(fx, W, W.Allow({})), "; ")
    ok(found:find("footerText cut", 1, true) ~= nil, "seeded: a cut footer without a tooltip is flagged: " .. found)
    foot:SetText(text)
    fx.SetState("none")
    eq(#BandOf(fx, ctx), 0, "the band passes before the seed")
    local pp = ctx.Point(fx.page.band.plan, "RIGHT")
    pp[4] = -4
    local bad = table.concat(BandOf(fx, ctx), "; ")
    ok(bad:find("band action gap -4", 1, true) ~= nil, "seeded: Plan route 4 px in from the band edge is flagged: " .. bad)
    pp[4] = 0
    eq(#BandOf(fx, ctx), 0, "restored: Plan route on the band edge")
    local help = fx.page.band.help.points[1]
    help[5] = -10
    ok(table.concat(GRID.Band(fx.page, fx.ns.UI), "; "):find("help outside the band", 1, true), "seeded: help below the band is flagged")
    help[5] = 0
end

function G.Layout(ctx)
    local W = ctx.W
    local rhythm = W.Allow({})
    local blankAllow = W.Allow(BLANK_EXEMPT)
    local cutAllow = W.Allow({})
    local runs = { { name = "plain" }, { name = "skinned", skinned = true }, { name = "real widths", realWidths = true },
        { name = "skinned real widths", skinned = true, realWidths = true } }
    local seed = Run({ realWidths = true }, "typical")
    LayoutSeeds(seed, ctx, W.Allow({}))
    seed.Done()
    local states = { "one" }
    for _, s in ipairs(STATES) do states[#states + 1] = s end
    local function Judge(fx, run, state, how)
        local UI = fx.ns.UI
        local L = UI.Layout
        local what = "route, " .. run.name .. ", " .. state .. how
        local f = GRID.Judge("route", fx.page, UI, nil, rhythm)
        ok(#f == 0, what .. ": the grid guard: " .. table.concat(f, "; "))
        for _, panel in ipairs(fx.page.panels) do
            local shown = panel.gridName ~= "current" or fx.page.view.state == "active"
            eq(panel:IsShown(), shown, what .. ": " .. panel.gridName .. " visibility")
            if shown and LAYOUT[state] then
                local bad = Checks.PanelProblems(panel, ctx, L, UI)
                ok(#bad == 0, what .. ", " .. panel.gridName .. ": " .. table.concat(bad, "; "))
            end
        end
        local band = BandOf(fx, ctx)
        ok(#band == 0, what .. ": band: " .. table.concat(band, "; "))
        eq(fx.page.band.plan:IsShown(), fx.page.view.state ~= "active", what .. ": Plan route shows only without a route")
        if state == "typical" or state == "full" then
            local blank = TooBlank(fx.page, state, blankAllow)
            ok(#blank == 0, what .. ": no panel over " .. MAX_BLANK .. " px blank: " .. table.concat(blank, "; "))
        end
        if run.realWidths then
            local cut = Cuts(fx, W, cutAllow)
            ok(#cut == 0, what .. ": cut text shows in full on hover: " .. table.concat(cut, "; "))
        end
        if run.realWidths and WHOLE_LINE2[state] then
            local cut = Line2Cuts(fx)
            ok(#cut == 0, what .. ": no stop row cuts its line 2: " .. table.concat(cut, "; "))
        end
        local low, list = Bottoms(fx.page)
        local first
        for _, b in pairs(low) do
            first = first or b
            ok(b == first, what .. ": every panel bottom on one line: " .. table.concat(list, ", "))
        end
    end
    for _, run in ipairs(runs) do
        for i, state in ipairs(states) do
            local fx = Run(run, state)
            Judge(fx, run, state, " (first draw)")
            local after = states[i % #states + 1]
            fx.SetState(after)
            Judge(fx, run, after, " (after " .. state .. ")")
            fx.Done()
        end
    end
    local empty = Run({}, "notReady")
    local stops = empty.page.byName.stops
    ok(stops.empty:IsShown(), "route, notReady: the Stops empty state shows")
    local c = ctx.Point(stops.empty, "CENTER")
    ok(c and c[2] == stops.body, "route, notReady: the empty state is centred on the Stops body")
    empty.Done()
    ok(#rhythm.Unused() == 0, "stale Route rhythm entries: " .. table.concat(rhythm.Unused(), ", "))
    ok(#blankAllow.Unused() == 0, "stale Route blank exemptions: " .. table.concat(blankAllow.Unused(), ", "))
    ok(#cutAllow.Unused() == 0, "stale Route cut exemptions: " .. table.concat(cutAllow.Unused(), ", "))
end

return G
