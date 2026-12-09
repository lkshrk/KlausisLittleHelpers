local G = assert(loadfile(".tools/tests/hub_grid.lua"))()
local W = dofile(".tools/tests/repfinder_walk.lua")
local Checks = assert(loadfile(".tools/tests/layout_panel_checks.lua"))()
local Build = setfenv(assert(loadfile(".tools/tests/layout_fixture.lua")), getfenv(1))()
local ctx = { Point = function(o, name)
    for _, p in ipairs(o.points or {}) do
        if p[1] == name then return p end
    end
end }
local function Move(f, dx, dy) local p = f.points[1]; f:ClearAllPoints(); f:SetPoint(p[1], p[2], p[3], p[4] + dx, p[5] - dy) end
local function Allow() return W.Allow({ { "progress: no gaps", "the fixture's three stat cells sit side by side" } }) end
local fx = Build({ atlases = "all", state = "typical" })
local UI, page = fx.ns.UI, fx.page
local allow = Allow()
eq(table.concat(G.Judge("layout", page, UI, nil, allow), "; "), "", "the fixture passes with its rhythm allowlist")
eq(table.concat(allow.Unused(), ", "), "", "and uses it")
local _, examined = G.Rhythm(page, UI, Allow()); ok(examined >= 6, "gaps were examined: " .. tostring(examined))
ok(table.concat(G.Judge("layout", page, UI, nil, W.Allow({})), "; "):find("progress: no gaps examined", 1, true), "seeded: side-by-side cells with no allowlist are reported")
local ready = page.panels[1]
Move(ready.rows[4], 2, 3)
local found = table.concat(G.Rhythm(page, UI, Allow()), "; ")
ok(found:find("ready: twoLineRow at 123, want 120", 1, true), "seeded: the last row moved (+2, +3) is flagged by its predecessor: " .. found)
ok(found:find("ready: twoLineRow off its column by 2", 1, true), "and as a near miss")
Move(ready.rows[4], -2, -3)
fx.SetState("sparse")
local lone = page.panels[3].rows[2]
Move(lone, 1, 3)
found = table.concat(G.Judge("layout", page, UI, nil, Allow()), "; ")
ok(found:find("running: factLine first at 3, want 0", 1, true), "seeded: the lone column-2 line moved (+1, +3) is flagged: " .. found)
local bad = table.concat(Checks.PanelProblems(page.panels[3], ctx, UI.Layout, UI), "; ")
ok(bad:find("row 2 at x", 1, true), "seeded: PanelProblems checks every row, not only each column's first: " .. bad)
Move(lone, -1, -3)
fx.SetState("typical")
local tick = UI.Style.Text(ready:Body(), "small", "grey"); tick:SetText("10"); tick.gridName = "tickLabel"
tick:SetPoint("TOPLEFT", ready.rows[4], "BOTTOMLEFT", 0, -2); tick:SetSize(20, 10)
found = table.concat(G.Rhythm(page, UI, Allow()), "; ")
ok(found:find("ready: tickLabel at", 1, true), "seeded: an unknown kind is keyed by its gridName: " .. found)
eq(#G.Rhythm(page, UI, W.Allow({ { "ready: tickLabel after twoLineRow", "seeded label under a row" }, { "progress: no gaps", "cells" } })), 0, "a reasoned entry accepts it")
local stale = W.Allow({ { "ready: nothing after nothing", "seeded stale entry" } })
G.Rhythm(page, UI, stale); eq(table.concat(stale.Unused(), ", "), "ready: nothing after nothing", "a stale rhythm entry is reported")
tick:Hide()
local function Count(text, needle)
    local n, at = 0, 1
    while true do
        local i = text:find(needle, at, true)
        if not i then return n end
        n, at = n + 1, i + 1
    end
end
local _, _, stats = G.Rhythm(page, UI, Allow())
eq(#stats, 4, "Rhythm returns one stat per panel")
eq(stats[1].name .. ":" .. stats[1].count, "ready:4", "with its name and shown child count")
Move(ready.rows[2], 7, 0)
found = table.concat(G.Rhythm(page, UI, Allow()), "; ")
eq(Count(found, "twoLineRow off its column by 7"), 1, "seeded: one row +7 px is flagged once: " .. found)
Move(ready.rows[2], -7, 0)
for _, row in ipairs(ready.rows) do Move(row, 7, 0) end
found = table.concat(G.Rhythm(page, UI, Allow()), "; ")
eq(Count(found, "off its column by 7"), 4, "seeded: a whole column +7 px is flagged on every row: " .. found)
for _, row in ipairs(ready.rows) do Move(row, -7, 0) end
local dupe = UI.Style.Text(ready:Body(), "small", "grey"); dupe:SetText("copy"); dupe.gridName = "dupe"
dupe:SetPoint("TOPLEFT", ready:Body(), "TOPLEFT", 0, 0); dupe:SetSize(ready.rows[1]:GetWidth(), ready.rows[1]:GetHeight())
found = table.concat(G.Rhythm(page, UI, Allow()), "; ")
ok(found:find("dupe overlaps", 1, true) or found:find("overlaps dupe", 1, true), "seeded: a child on top of another is flagged: " .. found)
dupe:Hide()
local progress = page.panels[2]
local cellsShown = {}
progress:SetEmpty({ heading = "Nothing" })
eq(table.concat(G.Judge("layout", page, UI, nil, Allow()), "; "), "", "a panel showing its empty state is not 'no shown children'")
progress:SetEmpty(nil)
for i, cell in ipairs(page.cells) do cellsShown[i] = cell; cell:Hide() end
found = table.concat(G.Judge("layout", page, UI, nil, Allow()), "; ")
ok(found:find("progress: no shown children", 1, true), "seeded: a shown body with no shown child is flagged: " .. found)
ok(not table.concat(G.Judge("layout", page, UI, nil, W.Allow({ { "progress: empty", "seeded" } })), "; "):find("no shown children", 1, true), "an 'empty' entry accepts it")
for _, cell in ipairs(cellsShown) do cell:Show() end
local anchor = progress.body.points[1]
progress.body:ClearAllPoints()
found = table.concat(G.Rhythm(page, UI, Allow()), "; ")
ok(found:find("progress: body unresolved", 1, true), "seeded: a body that cannot be resolved is flagged: " .. found)
progress.body:SetPoint(anchor[1], anchor[2], anchor[3], anchor[4], anchor[5])
eq(table.concat(G.Judge("layout", page, UI, nil, Allow()), "; "), "", "restored page is clean")
ready.rows[2]:Hide()
found = table.concat(Checks.PanelProblems(ready, ctx, UI.Layout, UI), "; ")
ok(found:find("row 2 hidden", 1, true), "seeded: a hidden listed row is flagged: " .. found)
ready.rows[2]:Show()
local third = ready.rows[3]
third:SetParent(UIParent)
found = table.concat(Checks.PanelProblems(ready, ctx, UI.Layout, UI), "; ")
ok(found:find("row 3 not in the body", 1, true), "seeded: a row outside the body is flagged: " .. found)
third:SetParent(ready:Body())
eq(table.concat(Checks.PanelProblems(ready, ctx, UI.Layout, UI), "; "), "", "restored rows are clean")
do
    local function Seed()
        local p = UI.Panel(page, { slot = { 0, 6, 0, 4 }, title = "Span", scroll = true })
        p.gridName = "span"
        local rows = {}
        for i = 1, 5 do
            rows[i] = UI.TwoLineRow(p:Body(), { height = i == 2 and 26 or 36 })
            rows[i]:Set({ title = "Row " .. i, detail = i ~= 2 and "Detail" or nil })
        end
        rows[3].stackSpan = "all"
        p:Stack(rows, { columns = 2 })
        return p, rows
    end
    local saved = page.panels
    for _, other in ipairs(saved) do other:Hide() end
    local p, rows = Seed()
    page.panels = { p }
    local function Problems() return table.concat(Checks.PanelProblems(p, ctx, UI.Layout, UI), "; ") end
    local function Rhythm() return table.concat(G.Rhythm(page, UI, W.Allow({})), "; ") end
    eq(Problems(), "", "a two-column stack with a span in the middle is clean")
    eq(Rhythm(), "", "and so is its rhythm (the span sits under the taller column, rows 4 and 5 under the span)")
    Move(rows[3], 0, 3)
    ok(Problems():find("row 3 at x", 1, true), "seeded: the span 3 px low is flagged by the stack check: " .. Problems())
    ok(Rhythm():find("span: twoLineRow at 43, want 40", 1, true), "and by the rhythm against the taller column (the rows under it follow it): " .. Rhythm())
    Move(rows[3], 0, -3)
    Move(rows[5], 0, 2)
    ok(Problems():find("row 5 at x", 1, true), "seeded: the row after the span in column 2 misplaced is flagged: " .. Problems())
    ok(Rhythm():find("twoLineRow at", 1, true), "and by the rhythm: " .. Rhythm())
    Move(rows[5], 0, -2)
    eq(Problems(), "", "restored")
    page.panels = saved
    p:Hide()
    for _, other in ipairs(saved) do other:Show() end
end
do
    local p = page.panels[2]
    for _, cell in ipairs(page.cells) do cell:Hide() end
    local body = p:Body()
    local a, b = body:CreateFontString(), body:CreateFontString()
    a.gridName, b.gridName = "heading", "label"
    a:SetText("Head"); a:SetPoint("TOPLEFT", body, "TOPLEFT", 6, 0); a:SetSize(100, 14)
    b:SetText("Tucked"); b:SetPoint("TOPLEFT", body, "TOPLEFT", 13, -14); b:SetSize(100, 14)
    local tucked = W.Allow({ { "progress: label after heading", "seeded" } })
    found = table.concat(G.Rhythm(page, UI, tucked), "; ")
    ok(found:find("progress: label off its column by 7", 1, true) and not found:find("label at", 1, true), "seeded: an allowlisted gap does not silence a +7 x offset: " .. found)
    local lost = body:CreateFontString()
    lost.gridName = "lost"; lost:SetText("Lost"); lost:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    found = table.concat(G.Rhythm(page, UI, tucked), "; ")
    ok(found:find("progress: unresolved child lost", 1, true), "seeded: a child with no resolvable anchor is flagged: " .. found)
    ok(Count(table.concat(G.Judge("layout", page, UI, nil, tucked), "; "), "lost") == 1, "and Judge reports it once")
    a:Hide(); b:Hide(); lost:Hide()
    for _, cell in ipairs(page.cells) do cell:Show() end
end
fx.Done()
