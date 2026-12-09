-- Runs in the calling test's environment (setfenv): ok, eq and the fixtures' globals are that file's.
local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
local Build = setfenv(assert(loadfile(".tools/tests/layout_fixture.lua")), getfenv(1))()

local RUNS = { { name = "all atlases", atlases = "all" }, { name = "no atlases" }, { name = "skinned", skinned = true } }
local STATES = { "typical", "sparse", "full", "variant" }
local G = { RUNS = RUNS, STATES = STATES }

local function Pick(list, keys)
    local out = {}
    for _, e in ipairs(list) do
        if keys[e[1]] then out[#out + 1] = e end
    end
    return out
end

local function Join(...) return HUB.Join(...) end

local OWN_CONTROLS = {
    { "twoLineRow", "two-line row, 36 or 26 px" },
    { "statCell", "progress cell, the panel body high" },
    { "zoneHeader", "group header in a panel body, HEADER_H" },
}

local OWN_PLAIN = {
    { "summaryHit", "title band summary cut, shown in full" },
    { "titleHit", "panel title cut, shown in full" },
    { "rows[]", "a fact line's cut label or value, shown in full" },
    { "cells[]", "a cell without a section, cut text shown in full" },
}

function G.Lists(W)
    return {
        controls = W.Allow(Join(Pick(HUB.controls, { ["lines[]"] = true, railRunning = true, railMore = true, settings = true, close = true }), OWN_CONTROLS)),
        highlights = W.Allow({}),
        alphas = W.Allow({ { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9): title bar" } }),
        blanks = W.Allow({}),
        meaning = W.Allow({ { "done:twoLineRow.icon", "a row whose state is met: Nothing ready, a met plan step" } }),
    }
end

local function SeedPage()
    local page = CreateFrame("Frame", nil, UIParent)
    page:SetSize(800, 470)
    return page
end

local function SeedRows(UI, panel, n)
    local rows = {}
    for i = 1, n do
        rows[i] = UI.TwoLineRow(panel:Body(), { height = 36 })
        rows[i]:Set({ title = "Row " .. i, detail = "Detail" })
    end
    return rows
end

local function Counts(root, W)
    local seen = {}
    W.Each(root, function(o)
        local kind = W.Kind(o)
        if kind then seen[kind] = (seen[kind] or 0) + 1 end
    end)
    return seen
end

local function DesignSeeds(fx, ctx, lists)
    local W, Walk, Controls = ctx.W, ctx.Walk, ctx.Controls
    local UI, L = fx.ns.UI, fx.ns.UI.Layout
    local seed = CreateFrame("Frame", nil, UIParent)
    seed.rows = {}
    local row = UI.TwoLineRow(seed, { height = 36 })
    row:SetSize(300, 30)
    seed.rows[1] = row
    seed.cell = UI.StatCell(seed, { width = 118, height = 100 })
    local found = table.concat(Controls(seed, W.Allow(OWN_CONTROLS), L), "; ")
    ok(found:find("twoLineRow at 300x30", 1, true), "seeded: a 30 px two-line row is flagged: " .. found)
    ok(found:find("statCell at 118x100", 1, true), "seeded: a 100 px stat cell is flagged: " .. found)
    ok(table.concat(Controls(seed, W.Allow({}), L), "; "):find("unlisted control", 1, true), "seeded: unlisted board parts are flagged")

    local washed = CreateFrame("Frame", nil, UIParent)
    washed.rows = {}
    local wrow = UI.TwoLineRow(washed, { height = 36 })
    wrow:Set({ title = "Row", detail = "Detail" })
    wrow:SetScript("OnEnter", function(self)
        self.hl:Show()
        self.hl:SetColorTexture(1, 1, 1, 0.2)
    end)
    washed.rows[1] = wrow
    local got = {}
    Walk({ ns = fx.ns, hub = washed, env = fx.env }, lists, { name = "seed", atlases = "all" }, "", L,
        function(list) for _, m in ipairs(list) do got[#got + 1] = m end end)
    found = table.concat(got, "; ")
    ok(found:find("hover wash alpha 0.2", 1, true), "seeded: a two-line row washing at alpha 0.2 is flagged: " .. found)
end

function G.Design(ctx)
    local W, Walk, Report = ctx.W, ctx.Walk, ctx.Report
    local lists = G.Lists(W)
    for _, run in ipairs(RUNS) do
        local fx = Build(run)
        local L = fx.ns.UI.Layout
        if run == RUNS[1] then DesignSeeds(fx, ctx, G.Lists(W)) end
        local function Check(list, what) Report(list, "board, " .. run.name .. ": " .. what) end
        for _, state in ipairs(STATES) do
            fx.SetState(state)
            local seen = Counts(fx.hub, W)
            ok((seen.titleBand or 0) == 1 and (seen.statCell or 0) == 3 and (seen.panel or 0) >= 3, run.name .. ", " .. state .. ": the walk reaches the band, panels and cells")
            if state == "full" then
                ok((seen.twoLineRow or 0) >= 27 and (seen.factLine or 0) >= 3, run.name .. ", full: the walk reaches the rows and fact lines: " .. tostring(seen.twoLineRow))
            end
            Walk(fx, lists, run, state .. ": ", L, Check)
        end
        fx.Done()
    end
    for _, key in ipairs({ "controls", "highlights", "alphas", "blanks", "meaning" }) do
        Report(lists[key].Unused(), "stale board " .. key .. " allowlist entries")
    end
end

local PART_KINDS = { "twoLineRow", "statCell", "factLine", "panelTool", "summaryHit", "titleHit" }

local function Classify(W, owner)
    local kind = W.Kind(owner)
    if kind == "iconButton" and owner.parent and W.Label(owner.parent) == "header" then return "panelTool" end
    return kind or W.Label(owner)
end

local function Counting(W, fire, UI, counts)
    return function(o, event)
        if event ~= "OnEnter" then return fire(o, event) end
        local plain, lines = UI.ShowTooltip, UI.ShowLinesTooltip
        local function Wrap(f)
            return function(owner, ...)
                local key = Classify(W, owner)
                counts[key] = (counts[key] or 0) + 1
                return f(owner, ...)
            end
        end
        UI.ShowTooltip, UI.ShowLinesTooltip = Wrap(plain), Wrap(lines)
        fire(o, event)
        UI.ShowTooltip, UI.ShowLinesTooltip = plain, lines
    end
end

local function TooltipSeeds(fx, ctx)
    local W, Hover = ctx.W, ctx.Hover
    local UI, fire = fx.ns.UI, fx.env.Fire
    local seed = CreateFrame("Frame", nil, UIParent)
    seed.rows = {}
    local row = UI.TwoLineRow(seed, { height = 36 })
    row:Set({ title = "Row", detail = "Detail", tooltip = { { left = "Untitled" } } })
    seed.rows[1] = row
    local none = function() return W.Allow({}) end
    local found = table.concat((Hover(seed, fire, UI, none(), none(), none())), "; ")
    ok(found:find("no gold title on twoLineRow", 1, true), "seeded: a two-line row tooltip without a gold first line is flagged: " .. found)

    local page = SeedPage()
    local panel = UI.Panel(page, { slot = { 0, 6, 0, 2 }, title = "Seed" })
    panel:AddTool("add", UI.IconButton(page, { size = 16, icon = "add", onClick = function() end,
        tooltip = { { left = "Add", gold = true }, { left = "Plain detail" } } }))
    found = table.concat((Hover(page, fire, UI, none(), none(), none())), "; ")
    ok(found:find("action line 2 not grey on iconButton", 1, true), "seeded: a panel tool with a white second line is flagged: " .. found)

    local scrolled = UI.Panel(page, { slot = { 6, 6, 0, 4 }, title = "Seed", scroll = true })
    local plainRow = UI.TwoLineRow(scrolled:Body(), { height = 26 })
    plainRow:Set({ title = "Row", note = "Note" })
    plainRow:SetScript("OnEnter", function(self) UI.ShowTooltip(self, "Row") end)
    scrolled:Stack({ plainRow })
    found = table.concat((Hover(scrolled.area, fire, UI, none(), none(), none())), "; ")
    ok(found:find("plain tooltip on twoLineRow", 1, true), "seeded: a plain tooltip on a two-line row in a scrolling panel is flagged: " .. found)

    local cut = UI.IsCut
    UI.IsCut = function() return true end
    found = table.concat((Hover(page, fire, UI, none(), none(), none())), "; ")
    UI.IsCut = cut
    ok(found:find("plain tooltip on titleHit", 1, true), "seeded: a cut panel title is flagged without its allowlist entry: " .. found)
end

function G.Tooltips(ctx)
    local W, Hover = ctx.W, ctx.Hover
    local plain = W.Allow(Join(Pick(HUB.plain, { ["lines[]"] = true, settings = true }), OWN_PLAIN))
    local item, titleOnly = W.Allow({}), W.Allow({})
    local first = true
    for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true } }) do
        local fx = Build(run)
        local UI, fire = fx.ns.UI, fx.env.Fire
        if first then
            first = false
            TooltipSeeds(fx, ctx)
        end
        local counts = {}
        local counted = Counting(W, fire, UI, counts)
        for _, state in ipairs(STATES) do
            fx.SetState(state)
            local function Pass(what, least)
                local bad, seen = Hover(fx.hub, counted, UI, plain, item, titleOnly)
                ok(seen >= least, "board, " .. run.name .. ", " .. state .. ": " .. what .. " tooltips were shown: " .. seen)
                ok(#bad == 0, "board, " .. run.name .. ", " .. state .. ": " .. what .. " tooltip shapes: " .. table.concat(bad, "; "))
            end
            local typical = state == "typical"
            Pass("rows", typical and 8 or 3)
            local isCut = UI.IsCut
            UI.IsCut = function() return true end
            Pass("cut text", typical and 8 or 3)
            local rowPanels = 0
            for _, panel in ipairs(fx.page.panels) do
                if panel.area and panel:IsShown() then
                    rowPanels = rowPanels + 1
                    local bad, seen = Hover(panel.area, fire, UI, W.Allow({}), item, titleOnly)
                    ok(#bad == 0, "board, " .. run.name .. ", " .. state .. ", " .. tostring(panel.gridName) .. ": a cut two-line row never shows a plain tooltip: " .. table.concat(bad, "; "))
                    if typical and panel.gridName == "ready" then ok(seen >= 4, "board, " .. run.name .. ": cut rows showed tooltips: " .. seen) end
                end
            end
            ok(rowPanels >= 2, "board, " .. run.name .. ", " .. state .. ": scrolling panels checked: " .. rowPanels)
            UI.IsCut = isCut
            if typical then
                for _, kind in ipairs(PART_KINDS) do
                    ok((counts[kind] or 0) >= 1, "board, " .. run.name .. ": a " .. kind .. " tooltip was shown")
                end
            end
        end
        fx.Done()
    end
    ok(#plain.Unused() == 0, "stale board tooltip allowlist entries: " .. table.concat(plain.Unused(), ", "))
end

local Checks = assert(loadfile(".tools/tests/layout_panel_checks.lua"))()
local PanelProblems, BandProblems = Checks.PanelProblems, Checks.BandProblems

local function LayoutSeeds(fx, ctx)
    local UI, L = fx.ns.UI, fx.ns.UI.Layout
    local function Seeded(scroll)
        local panel = UI.Panel(SeedPage(), { slot = { 0, 6, 0, 4 }, title = "Seed", scroll = scroll })
        local rows = SeedRows(UI, panel, 2)
        panel:Stack(rows)
        return panel, rows
    end
    for _, scroll in ipairs({ true, false }) do
        local panel = Seeded(scroll)
        eq(table.concat(PanelProblems(panel, ctx, L, UI), "; "), "", "a clean stacked panel passes the rhythm and edge checks (scroll " .. tostring(scroll) .. ")")
    end
    local panel, rows = Seeded(true)
    rows[1]:ClearAllPoints()
    rows[1]:SetPoint("TOPLEFT", panel:Body(), "TOPLEFT", 0, -4)
    local found = table.concat(PanelProblems(panel, ctx, L, UI), "; ")
    ok(found:find("first row at 4, want 0", 1, true), "seeded: a first row at y -4 is flagged: " .. found)
    panel, rows = Seeded(true)
    rows[2]:ClearAllPoints()
    rows[2]:SetPoint("TOPLEFT", panel:Body(), "TOPLEFT", 0, -(36 + L.ROW_GAP + 2))
    found = table.concat(PanelProblems(panel, ctx, L, UI), "; ")
    ok(found:find("twoLineRow at 42, want 40", 1, true), "seeded: a 2 px gap between rows is flagged by the rhythm: " .. found)
    local cols = UI.Panel(SeedPage(), { slot = { 0, 6, 0, 4 }, title = "Columns", scroll = true })
    local four = SeedRows(UI, cols, 4)
    cols:Stack(four, { columns = 2 })
    eq(table.concat(PanelProblems(cols, ctx, L, UI), "; "), "", "a clean two-column panel passes")
    four[2]:ClearAllPoints()
    four[2]:SetPoint("TOPLEFT", cols:Body(), "TOPLEFT", 150, 0)
    found = table.concat(PanelProblems(cols, ctx, L, UI), "; ")
    ok(found:find("column 2 first row x 150, want " .. (math.floor((cols:BodyWidth() - UI.Grid.GUTTER) / 2) + UI.Grid.GUTTER), 1, true),
        "seeded: a second column off its x is flagged: " .. found)
    panel = Seeded(false)
    panel.rows[1]:ClearAllPoints()
    panel.rows[1]:SetPoint("TOPLEFT", panel:Body(), "TOPLEFT", 0, 0)
    found = table.concat(PanelProblems(panel, ctx, L, UI), "; ")
    ok(found:find("first row x 0, want " .. UI.Grid.INSET, 1, true), "seeded: a first row off INSET in a plain body is flagged: " .. found)
end

function G.Layout(ctx)
    local L
    for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true }, { name = "real widths", realWidths = true },
        { name = "skinned real widths", skinned = true, realWidths = true } }) do
        local fx = Build(run)
        local UI = fx.ns.UI
        L = UI.Layout
        if run.name == "plain" then LayoutSeeds(fx, ctx) end
        for _, state in ipairs(STATES) do
            fx.SetState(state)
            local what = "board, " .. run.name .. ", " .. state
            local panels = 0
            for _, panel in ipairs(fx.page.panels) do
                if panel:IsShown() then
                    panels = panels + 1
                    local bad = PanelProblems(panel, ctx, L, UI)
                    ok(#bad == 0, what .. ", " .. tostring(panel.gridName) .. ": " .. table.concat(bad, "; "))
                end
            end
            ok(panels >= 3, what .. ": panels checked: " .. panels)
            local bad = BandProblems(fx.page, ctx, L, UI)
            ok(#bad == 0, what .. ": band and cells: " .. table.concat(bad, "; "))
        end
        fx.SetState("typical")
        local ready, progress = fx.page.panels[1], fx.page.panels[2]
        ok(#ready.rows == 4 and #ready.tools == 0, "board, " .. run.name .. ": the typical ready panel stacks its rows")
        ok(#progress.tools == 0 and progress.rows[1] == nil, "board, " .. run.name .. ": the progress panel stacks nothing, its cells sit on the body")
        local factions = fx.page.panels[4]
        ok(#factions.tools == 2 and factions.footer ~= nil, "board, " .. run.name .. ": the factions panel carries two tools and a footer")
        fx.Done()
    end
end

return G
