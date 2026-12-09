local Build = setfenv(assert(loadfile(".tools/tests/layout_fixture.lua")), getfenv(1))()
local RepBuild = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()
local G = assert(loadfile(".tools/tests/hub_grid.lua"))()
local W = dofile(".tools/tests/repfinder_walk.lua")

local function Has(list, text)
    for _, f in ipairs(list) do
        if f:find(text, 1, true) then return true end
    end
    return false
end

local function Panel(page, name)
    for _, p in ipairs(page.panels) do
        if p.gridName == name then return p end
    end
end

local function Clean(list) return table.concat(list, "; ") end

local function Case(name, fn)
    local fx = Build({ atlases = "all", state = "typical" })
    local UI = fx.ns.UI
    eq(Clean(G.Check(fx.page, UI)), "", name .. ": the clean fixture is silent before the seed")
    local good, err = pcall(fn, fx, fx.page, UI)
    ok(good, name .. ": " .. tostring(err))
    fx.Done()
end

local function Child(parent, w, h, point, rel, x, y)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    f:SetPoint(point, rel, point, x, y)
    return f
end

Case("row far below the content", function(_, page, UI)
    local ready = Panel(page, "ready")
    Child(ready.area.content, 50, 36, "TOPLEFT", ready.area.content, 0, -2000)
    local f = G.Thumbs(page, UI)
    ok(Has(f, "taller than its height"), "Thumbs extent: " .. Clean(f))
    ok(Has(f, "no thumb"), "Thumbs real extent: " .. Clean(f))
    ok(#G.Check(page, UI) > 0)
end)

Case("row above the content", function(_, page, UI)
    local ready = Panel(page, "ready")
    Child(ready.area.content, 50, 36, "TOPLEFT", ready.area.content, 0, 40)
    ok(Has(G.Thumbs(page, UI), "above its top"))
end)

Case("tabs over the title", function(_, page, UI)
    local band = page.band
    local tabs = { band.tabRep, band.tabFavor }
    for i = 1, 6 do
        local b = UI.Style.Button(band, { text = "T" .. i, width = 80, height = 22, template = "UIMenuButtonStretchTemplate" })
        b.bandTab = true
        tabs[#tabs + 1] = b
    end
    band:SetActions({ tabs[1], tabs[2], tabs[3], tabs[4], tabs[5], tabs[6], tabs[7], tabs[8], band.hide, band.plan })
    local f = G.Band(page, UI)
    ok(Has(f, "title"), "Band title: " .. Clean(f))
end)

Case("a long title", function(_, page, UI)
    page.band:SetTitle(string.rep("W", 200))
    eq(Clean(G.Band(page, UI)), "", "the band caps a long title before its actions")
    page.band.title:SetWidth(1000)
    local f = G.Band(page, UI)
    ok(Has(f, "title"), "Band long title: " .. Clean(f))
end)

Case("actions overlap", function(_, page, UI)
    local band = page.band
    band.tabFavor:SetPoint("RIGHT", band.tabRep, "LEFT", 4, 0)
    local f = G.Band(page, UI)
    ok(Has(f, "overlap"), "Band overlap: " .. Clean(f))
end)

Case("a stray frame on the page", function(_, page, UI)
    local stray = UI.Style.Button(page, { text = "Stray", width = 60, height = 22, template = "UIMenuButtonStretchTemplate" })
    stray:SetPoint("TOPLEFT", page, "TOPLEFT", 300, -300)
    local f = G.Check(page, UI)
    ok(Has(f, "not on the grid"), "Check stray: " .. Clean(f))
    local allow = W.Allow({ { "stray", "a helper the page owns" } })
    page.stray = stray
    local g = G.Check(page, UI, allow)
    ok(not Has(g, "not on the grid"), "an allowed helper: " .. Clean(g))
    eq(#allow.Unused(), 0)
    local never = W.Allow({ { "gone", "never matched" } })
    G.Check(page, UI, never)
    eq(#never.Unused(), 1, "an unmatched allow entry is stale")
end)

Case("a missing band", function(_, page, UI)
    page.band:Hide()
    page.band = nil
    ok(Has(G.Check(page, UI), "no title band"))
end)

Case("content over the footer", function(_, page, UI)
    local factions = Panel(page, "factions")
    Child(factions.body, 20, 10, "TOPLEFT", factions, 0, -250)
    local f = G.Inside(page, UI)
    ok(Has(f, "outside"), "Inside footer strip: " .. Clean(f))
end)

Case("hand-placed rows below the body", function(_, page, UI)
    local progress = Panel(page, "progress")
    Child(progress.body, 50, 36, "TOPLEFT", progress.body, 0, -100)
    local f = G.Clipped(page, UI)
    ok(Has(f, "last row ends at 136, body 106"), "Clipped body children: " .. Clean(f))
end)

Case("a hidden panel is not clipped", function(_, page, UI)
    local progress = Panel(page, "progress")
    local rows = {}
    for i = 1, 3 do rows[i] = UI.TwoLineRow(progress.body, { height = 36 }) end
    progress:Stack(rows)
    ok(Has(G.Clipped(page, UI), "last row ends at 116, body 106"))
    progress:Hide()
    eq(#G.Clipped(page, UI), 0)
end)

Case("one pixel too wide or tall", function(_, page, UI)
    local ready = Panel(page, "ready")
    ready:SetWidth(383)
    ok(Has(G.Slots(page, UI), "383x272"))
    ready:SetWidth(382)
    ready:SetHeight(273)
    ok(Has(G.Slots(page, UI), "382x273"))
end)

Case("one pixel outside on each side", function(_, page, UI)
    local progress = Panel(page, "progress")
    local sides = {
        { -1, 40 }, { 333, 40 }, { 10, 25 }, { 10, 113 },
    }
    for _, s in ipairs(sides) do
        local f = Child(progress.body, 50, 20, "TOPLEFT", progress, s[1], -s[2])
        local x = G.Inside(page, UI)
        ok(Has(x, "outside"), "side " .. s[1] .. "," .. s[2] .. ": " .. Clean(x))
        f:Hide()
    end
end)

Case("band edges to the pixel", function(_, page, UI)
    local plan = page.band.plan
    for _, at in ipairs({ { 13, -13 }, { 691, -13 }, { 600, -7 }, { 600, -19 } }) do
        plan:ClearAllPoints()
        plan:SetPoint("TOPLEFT", page, "TOPLEFT", at[1], at[2])
        local f = G.Band(page, UI)
        ok(Has(f, "outside the band"), "edge " .. at[1] .. "," .. at[2] .. ": " .. Clean(f))
    end
    plan:ClearAllPoints()
    plan:SetPoint("TOPLEFT", page, "TOPLEFT", 690, -18)
    local clean = G.Band(page, UI)
    ok(not Has(clean, "outside the band"), "exactly on the edge is inside: " .. Clean(clean))
end)

Case("an EditBox in the band", function(_, page, UI)
    local box = CreateFrame("EditBox", nil, page.band)
    box:SetSize(50, 20)
    box:SetPoint("TOPLEFT", page, "TOPLEFT", 300, -60)
    ok(Has(G.Band(page, UI), "outside the band"))
end)

Case("a panel without a grid name", function(_, page, UI)
    local ready = Panel(page, "ready")
    ready.gridName = nil
    ready:SetPoint("TOPLEFT", page, "TOPLEFT", 15, -48)
    ok(Has(G.Slots(page, UI), "Ready now at 15,48"), Clean(G.Slots(page, UI)))
    ready.title:SetText("")
    ok(Has(G.Slots(page, UI), "slot 0,6,0,4 at 15,48"), Clean(G.Slots(page, UI)))
end)

Case("a slot off the grid", function(_, page, UI)
    local ready = Panel(page, "ready")
    ready.gridSlot = { 10, 6, 0, 4 }
    ok(Has(G.Slots(page, UI), "outside the grid"))
    ready.gridSlot = { 0.5, 6, 0, 4 }
    ok(Has(G.Slots(page, UI), "outside the grid"))
    ready.gridSlot = { 0, 6, 4, 4 }
    ok(Has(G.Slots(page, UI), "outside the grid"))
end)

Case("a zero or negative size and a scale", function(_, page, UI)
    local progress = Panel(page, "progress")
    local flat = Child(progress.body, 50, 20, "TOPLEFT", progress, 5, -40)
    flat:SetWidth(-5)
    ok(Has(G.Inside(page, UI), "size"), "negative width: " .. Clean(G.Inside(page, UI)))
    flat:SetSize(50, 0)
    ok(Has(G.Inside(page, UI), "size"), "zero height")
    flat:SetSize(50, 20)
    flat:SetScale(2)
    ok(Has(G.Inside(page, UI), "scaled"), "scaled frame: " .. Clean(G.Inside(page, UI)))
    flat:SetScale(1)
    progress.body:SetScale(2)
    ok(Has(G.Inside(page, UI), "scaled"), "scaled ancestor")
end)

Case("an unresolved scroll frame", function(_, page, UI)
    local ready = Panel(page, "ready")
    ready.area.scroll:ClearAllPoints()
    local good, f = pcall(G.Inside, page, UI)
    ok(good, "Inside does not error: " .. tostring(f))
    ok(good and Has(f, "unresolved"), "an unresolved scroll frame is a finding")
end)

do
    local EXEMPT = W.Allow({ { "reputation", "keeps its nav row and 109 px header; the spec leaves it off the grid" } })
    local rfx = RepBuild({})
    eq(#G.Judge("reputation", rfx.win, rfx.ns.UI, EXEMPT), 0, "an exempt page that fails the grid is accepted")
    ok(Has(G.Judge("reputation", rfx.win, rfx.ns.UI), "no grid panels"), "without the exemption it is a finding")
    rfx.Done()
    eq(#EXEMPT.Unused(), 0)

    local fx = Build({ atlases = "all", state = "typical" })
    local UI = fx.ns.UI
    local function Rhythm() return W.Allow({ { "progress: no gaps", "the fixture's three stat cells sit side by side" } }) end
    eq(#G.Judge("layout", fx.page, UI, nil, Rhythm()), 0, "a gridded page passes")
    local stale = W.Allow({ { "layout", "seeded" } })
    ok(Has(G.Judge("layout", fx.page, UI, stale, Rhythm()), "stale exemption layout"))
    fx.Done()
end
