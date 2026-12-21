-- Runs in the calling test's environment (setfenv): ok, eq and the fixtures' globals are that file's.
local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
local Build = setfenv(assert(loadfile(".tools/tests/icon_page_fixture.lua")), getfenv(1))()
local GRID = assert(loadfile(".tools/tests/hub_grid.lua"))()
local Checks = assert(loadfile(".tools/tests/layout_panel_checks.lua"))()

local STATES = { "typical", "searched", "empty", "copied" }
local G = { STATES = STATES }

local Hidden = setfenv(assert(loadfile(".tools/tests/today_page_guards.lua")), getfenv(1))().Hidden

local function Lists(W)
    return {
        controls = W.Allow(HUB.Join(HUB.controls, { { "iconCell", "a 36 px icon cell of the icon grid" },
            { "clearButton", "SearchBoxTemplate's own clear button, in the band's search box" } })),
        highlights = W.Allow({}),
        alphas = W.Allow({ { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9): title bar" } }),
        blanks = W.Allow({ { "SearchBoxTemplate", "the search box template draws its own Left/Middle/Right and magnifier art" } }),
        meaning = W.Allow({}),
    }
end

local function Run(run, state)
    return Build({ atlases = run.atlases, skinned = run.skinned, state = state })
end

function G.Design(ctx)
    local W, Walk, Report, Controls = ctx.W, ctx.Walk, ctx.Report, ctx.Controls
    local lists = Lists(W)
    local fx = Run({ atlases = "all" }, "typical")
    local cell = fx.Cells()[1]
    cell:SetSize(30, 30)
    local found = table.concat(Controls(fx.page, W.Allow({ { "iconCell", "seed" } }), fx.ns.UI.Layout), "; ")
    ok(found:find("iconCell at 30x30", 1, true), "seeded: a 30 px icon cell is flagged: " .. found)
    cell:SetSize(36, 36)
    fx.Done()
    for _, run in ipairs({ { name = "all atlases", atlases = "all" }, { name = "no atlases", atlases = "none" }, { name = "skinned", skinned = true } }) do
        local f = Run(run, "typical")
        for _, state in ipairs(STATES) do
            f.SetState(state)
            local what = "icons, " .. run.name .. ", " .. state .. ": "
            local function Check(list, label) Report(list, what .. label) end
            local restore = Hidden(f.hub)
            Walk(f, lists, run, "", f.ns.UI.Layout, Check)
            restore()
        end
        f.Done()
    end
    for _, key in ipairs({ "controls", "highlights", "alphas", "blanks", "meaning" }) do
        Report(lists[key].Unused(), "stale Icons " .. key .. " allowlist entries")
    end
end

local QUIET_UNCUT = { summaryHit = true }
local QUIET = { titleHit = true, box = true }

local function Hoverable(page, W, cut)
    local n = 0
    W.Each(page, function(o)
        if not (o.scripts and o.scripts.OnEnter and W.Visible(o, page)) or QUIET[W.Label(o)] then return end
        if cut or not QUIET_UNCUT[W.Label(o)] then n = n + 1 end
    end)
    return n
end

function G.Tooltips(ctx)
    local W, Hover = ctx.W, ctx.Hover
    local plain = W.Allow(HUB.Join(HUB.plain, { { "summaryHit", "cut band text, shown in full" } }))
    local item, titleOnly = W.Allow({}), W.Allow({})
    for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true } }) do
        local fx = Run(run, "typical")
        local UI = fx.ns.UI
        for _, state in ipairs(STATES) do
            fx.SetState(state)
            local what = "icons, " .. run.name .. ", " .. state
            local function Pass(label, least)
                local bad = Hover(fx.hub, fx.env.Fire, UI, plain, item, titleOnly)
                local _, seen = Hover(fx.page, fx.env.Fire, UI, W.Allow({}), W.Allow({}), W.Allow({}))
                ok(least >= 1, what .. ": " .. label .. " the filter keeps a tooltip: " .. least)
                ok(seen >= least, what .. ": " .. label .. " tooltips were shown: " .. seen .. ", want at least " .. least)
                ok(#bad == 0, what .. ": " .. label .. " tooltip shapes: " .. table.concat(bad, "; "))
            end
            Pass("cells and band", Hoverable(fx.page, W, false))
            local isCut = UI.IsCut
            UI.IsCut = function() return true end
            Pass("cut text", Hoverable(fx.page, W, true))
            UI.IsCut = isCut
        end
        fx.Done()
    end
    local seed = Run({}, "typical")
    local cell = seed.Cells()[1]
    local tipLines = seed.ns.IconSearch.TipLines
    seed.ns.IconSearch.TipLines = function() return { { left = "Icon" }, { left = "136225" } } end
    local bad = table.concat((Hover(seed.page, seed.env.Fire, seed.ns.UI, plain, item, titleOnly)), "; ")
    ok(bad:find("no gold title on iconCell", 1, true), "seeded: an icon cell tooltip without its gold title is flagged: " .. bad)
    seed.ns.IconSearch.TipLines = tipLines
    local enter = cell.scripts.OnEnter
    cell:SetScript("OnEnter", function() end)
    local _, quiet = Hover(seed.page, seed.env.Fire, seed.ns.UI, W.Allow({}), W.Allow({}), W.Allow({}))
    ok(quiet < Hoverable(seed.page, W, false), "seeded: a silent icon cell drops the count under the derived bar")
    cell:SetScript("OnEnter", enter)
    seed.Done()
    ok(#plain.Unused() == 0, "stale Icons tooltip allowlist entries: " .. table.concat(plain.Unused(), ", "))
end

local function BandOf(fx, ctx)
    local UI, page = fx.ns.UI, fx.page
    local panels = page.panels
    page.cells, page.panels = {}, { panels[1], panels[1] }
    local bad = Checks.BandProblems(page, ctx, UI.Layout, UI)
    page.cells, page.panels = nil, panels
    return bad
end

local function Seeds(fx, ctx)
    local UI, W = fx.ns.UI, ctx.W
    local panel = fx.page.panel
    local sp = panel.points[1]
    sp[5] = sp[5] - 1
    local found = table.concat(GRID.Judge("icons", fx.page, UI, nil, W.Allow({})), "; ")
    ok(found:find("icons", 1, true) ~= nil, "seeded: the Icons panel 1 px down is flagged: " .. found)
    sp[5] = sp[5] + 1
    local gp = panel.rows[1].points[1]
    gp[5] = gp[5] - 3
    found = table.concat(Checks.PanelProblems(panel, ctx, UI.Layout, UI), "; ")
    ok(found:find("row 1", 1, true) ~= nil, "seeded: the grid 3 px down is flagged: " .. found)
    gp[5] = gp[5] + 3
    local grid = fx.page.grid
    local h = grid:GetHeight()
    grid:SetHeight(h + 10)
    found = table.concat(GRID.Judge("icons", fx.page, UI, nil, W.Allow({})), "; ")
    ok(found:find("last row ends", 1, true) ~= nil, "seeded: a grid taller than the body is flagged: " .. found)
    grid:SetHeight(h)
    eq(#BandOf(fx, ctx), 0, "the band passes after the seeds")
end

function G.Layout(ctx)
    local W = ctx.W
    local rhythm = W.Allow({})
    local seed = Run({}, "typical")
    Seeds(seed, ctx)
    seed.Done()
    for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true } }) do
        local fx = Run(run, "typical")
        for _, state in ipairs(STATES) do
            fx.SetState(state)
            local UI, page = fx.ns.UI, fx.page
            local what = "icons, " .. run.name .. ", " .. state
            local f = GRID.Judge("icons", page, UI, nil, rhythm)
            ok(#f == 0, what .. ": the grid guard: " .. table.concat(f, "; "))
            local empty = state == "empty"
            eq(page.panel.empty:IsShown(), empty, what .. ": the empty state shows only without icons")
            local bad = Checks.PanelProblems(page.panel, ctx, UI.Layout, UI)
            ok(#bad == 0, what .. ", panel: " .. table.concat(bad, "; "))
            local band = BandOf(fx, ctx)
            ok(#band == 0, what .. ": band: " .. table.concat(band, "; "))
            eq(#page.band:Actions(), 2, what .. ": the search box and the filter")
            local anchor
            for _, pt in ipairs(page.search.points or {}) do if pt[1] == "RIGHT" then anchor = pt end end
            ok(anchor and anchor[2] == page.band.filter and anchor[3] == "LEFT", what .. ": the search box sits left of the filter")
            eq(page.grid:GetHeight(), page.panel:BodyHeight(), what .. ": the grid fills the body")
            if empty then
                local c = ctx.Point(page.panel.empty, "CENTER")
                ok(c and c[2] == page.panel.body, what .. ": the empty state is centred on the panel body")
            end
        end
        fx.Done()
    end
    ok(#rhythm.Unused() == 0, "stale Icons rhythm entries: " .. table.concat(rhythm.Unused(), ", "))
end

return G
