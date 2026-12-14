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

do
    local F = assert(loadfile(".tools/tests/frames.lua"))()
    local env = F.Install()
    local page = CreateFrame("Frame")
    page:SetSize(800, 470)
    local function Frame(parent, w, h) local f = CreateFrame("Frame", nil, parent or page); if w then f:SetSize(w, h) end; return f end
    local function Rect(o) local x, y, w, h = G.Rect(o, page); return x, y, w, h end
    local function Is(o, ex, ey, ew, eh, msg)
        local x, y, w, h = Rect(o)
        eq(x, ex, msg and (msg .. " x")); eq(y, ey, msg and (msg .. " y")); eq(w, ew, msg and (msg .. " w")); eq(h, eh, msg and (msg .. " h"))
    end

    local a = Frame(page, 100, 50)
    a:SetPoint("TOPLEFT", page, "TOPLEFT", 10, -20)
    Is(a, 10, 20, 100, 50, "one anchor and a size")
    Is(page, 0, 0, 800, 470, "the page")

    local b = Frame()
    b:SetPoint("TOPLEFT", page, "TOPLEFT", 5, -5)
    b:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -5, 5)
    Is(b, 5, 5, 790, 460, "two opposite points")

    local c = Frame(page, 30, 10); c:SetPoint("TOPLEFT", a, "BOTTOMLEFT", 0, -4)
    local d = Frame(page, 5, 5); d:SetPoint("TOPLEFT", c, "TOPRIGHT", 2, 0)
    local e = Frame(page, 3, 3); e:SetPoint("TOPLEFT", d, "BOTTOMLEFT", 0, -1)
    Is(c, 10, 74, 30, 10, "chain 1"); Is(d, 42, 74, 5, 5, "chain 2"); Is(e, 42, 80, 3, 3, "chain 3")

    local m = Frame(page, 40, 20); m:SetPoint("CENTER", page, "CENTER", 0, 0)
    Is(m, 380, 225, 40, 20, "CENTER anchor")
    local r = Frame(page, 40, 20); r:SetPoint("BOTTOMRIGHT", a, "BOTTOMRIGHT", -2, 3)
    Is(r, 68, 47, 40, 20, "BOTTOMRIGHT on both ends")

    local fs = page:CreateFontString()
    fs:SetText("hello"); fs:SetPoint("LEFT", a, "LEFT", 0, 0)
    Is(fs, 10, 39, 25, 12, "a font string measures itself")
    fs:SetWidth(60)
    Is(fs, 10, 39, 60, 12, "a set width wins")

    local u = Frame(page, 10, 10); u:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    local x, why = G.Rect(u, page)
    eq(x, nil); ok(type(why) == "string" and why ~= "", "an anchor outside the page is unresolved")
    local lone = Frame(page); lone:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    x, why = G.Rect(lone, page)
    eq(x, nil); ok(why:find("size", 1, true), "one anchor without a size is unresolved")
    x, why = G.Rect(Frame(page, 5, 5), page)
    eq(x, nil); ok(why:find("anchor", 1, true), "no anchor is unresolved")

    local p, q = Frame(page, 5, 5), Frame(page, 5, 5)
    p:SetPoint("TOPLEFT", q, "TOPLEFT", 0, 0); q:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    x, why = G.Rect(p, page)
    eq(x, nil); ok(why:find("cycle", 1, true), "an anchor cycle returns, never loops")

    local hidden = Frame(page, 10, 10); hidden:SetPoint("TOPLEFT", page, "TOPLEFT", 900, 0); hidden:Hide()
    env.Restore()
end

local function Fresh(opts, fn)
    local fx = Build(opts or { atlases = "all", state = "typical" })
    local UI = fx.ns.UI
    eq(Clean(G.Check(fx.page, UI)), "", "the clean fixture is silent before the seed")
    fn(fx, fx.page, UI)
    fx.Done()
end

Fresh(nil, function(_, page, UI)
    Panel(page, "ready"):SetPoint("TOPLEFT", page, "TOPLEFT", 15, -48)
    local f = G.Slots(page, UI)
    ok(Has(f, "ready at 15,48"), "Slots: " .. Clean(f))
    ok(Has(G.Check(page, UI), "ready at 15,48"))
end)

Fresh(nil, function(_, page, UI)
    Panel(page, "progress"):Hide()
    local f = G.Cover(page, UI)
    ok(Has(f, "column 0 track 4 not covered"), "Cover: " .. Clean(f))
    ok(Has(f, "column 5 track 5 not covered"))
    ok(not Has(f, "column 0 track 3"), "only the hidden panel's tracks")
end)

Fresh(nil, function(_, page, UI)
    page.gridTracks = 4
    Panel(page, "progress"):Hide()
    Panel(page, "factions"):Hide()
    ok(Has(G.Cover(page, UI), "not covered"), "compact grids still reject internal gaps")
    ok(not Has(G.Cover(page, UI), "track 4 not covered"), "trailing tracks need no filler")
end)

Fresh(nil, function(_, page, UI)
    UI.Panel(page, { slot = { 0, 6, 0, 4 }, title = "Dup" })
    local f = G.Cover(page, UI)
    ok(Has(f, "column 0 track 0 covered twice"), "Cover: " .. Clean(f))
    UI.Panel(page, { slot = { 0, 6, 0, 4 }, title = "Dup" })
    ok(Has(G.Cover(page, UI), "column 0 track 0 covered 3 times"))
end)

Fresh(nil, function(_, page, UI)
    local progress = Panel(page, "progress")
    local rows = {}
    for i = 1, 3 do rows[i] = UI.TwoLineRow(progress.body, { height = 36 }) end
    progress:Stack(rows)
    local f = G.Clipped(page, UI)
    ok(Has(f, "last row ends at 116, body 106"), "Clipped: " .. Clean(f))
end)

Fresh(nil, function(_, page, UI)
    local ready = Panel(page, "ready")
    ready:Stack({})
    local progress = Panel(page, "progress")
    progress:Hide()
    eq(#G.Clipped(page, UI), 0, "a hidden panel is not clipped")
    ok(ready.area ~= nil)
end)

Fresh(nil, function(_, page, UI)
    page.band.plan:ClearAllPoints()
    page.band.plan:SetPoint("TOPLEFT", page, "TOPLEFT", 700, -36)
    local f = G.Band(page, UI)
    ok(Has(f, "Plan route at y 36..58 outside the band"), "Band: " .. Clean(f))
end)

Fresh(nil, function(_, page, UI)
    page.band.plan:ClearAllPoints()
    page.band.plan:SetPoint("TOPLEFT", page, "TOPLEFT", 770, -13)
    local f = G.Band(page, UI)
    ok(Has(f, "Plan route at x 770"), "Band x: " .. Clean(f))
end)

Fresh(nil, function(_, page, UI)
    local extra = UI.Style.Button(page.band, { text = "Extra", width = 60, template = "UIMenuButtonStretchTemplate" })
    extra:SetPoint("LEFT", page.band, "LEFT", 300, 0)
    local f = G.Band(page, UI)
    ok(Has(f, "2 labelled buttons"), "Band: " .. Clean(f))
    extra.bandTab = true
    page.band:SetSummary("")
    extra:ClearAllPoints()
    extra:SetPoint("LEFT", page.band, "LEFT", 300, 0)
    local tabbed = G.Band(page, UI)
    eq(#tabbed, 0, "a bandTab button is allowed: " .. Clean(tabbed))
    extra.bandTab = nil
    extra.bandDropdown = true
    local dropped = G.Band(page, UI)
    eq(#dropped, 0, "a dropdown button is allowed beside the one labelled button: " .. Clean(dropped))
    local more = {}
    for i = 1, 3 do
        more[i] = UI.Style.Button(page.band, { text = "Drop " .. i, width = 60, template = "UIMenuButtonStretchTemplate" })
        more[i]:SetPoint("LEFT", page.band, "LEFT", 300 + i * 68, 0)
        more[i].bandDropdown = true
    end
    more[3]:Hide()
    eq(#G.Band(page, UI), 0, "three dropdowns are allowed: " .. Clean(G.Band(page, UI)))
    more[3]:Show()
    ok(Has(G.Band(page, UI), "4 dropdown buttons, at most 3"), "a fourth dropdown: " .. Clean(G.Band(page, UI)))
    more[3].bandDropdown = nil
    ok(Has(G.Band(page, UI), "2 labelled buttons without bandTab or bandDropdown"),
        "an unmarked second labelled button: " .. Clean(G.Band(page, UI)))
    for i = 1, 3 do more[i]:Hide() end
    extra.bandDropdown = nil
    extra:Hide()
    eq(#G.Band(page, UI), 0, "a hidden button does not count")
end)

Fresh(nil, function(_, page, UI)
    local ready = Panel(page, "ready")
    ready.area:SetContentHeight(900)
    ready.area.thumb:Hide()
    local f = G.Thumbs(page, UI)
    ok(Has(f, "ready"), "Thumbs: " .. Clean(f))
    ready.area.thumb:Show()
    eq(#G.Thumbs(page, UI), 0)
end)

Fresh(nil, function(_, page, UI)
    local ready = Panel(page, "ready")
    local fs = ready.header:CreateFontString()
    fs:SetText("stray")
    fs:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    local f = G.Inside(page, UI)
    ok(Has(f, "unresolved"), "Inside: " .. Clean(f))
    fs:Hide()
    eq(#G.Inside(page, UI), 0, "a hidden unresolved frame is skipped")
end)

Fresh(nil, function(_, page, UI)
    local ready = Panel(page, "ready")
    local box = CreateFrame("EditBox", nil, ready.header, "SearchBoxTemplate")
    box:SetSize(120, 22)
    box:SetPoint("LEFT", ready.header, "LEFT", 6, 0)
    eq(Clean(G.Inside(page, UI)), "", "the game's search box art is not judged")
    box:ClearAllPoints()
    box:SetPoint("LEFT", ready.header, "LEFT", 6, 40)
    ok(Has(G.Inside(page, UI), "outside"), "but the box itself is")
    local plain = CreateFrame("Frame", nil, ready.header)
    plain:SetSize(20, 20)
    plain:SetPoint("LEFT", ready.header, "LEFT", 6, 0)
    box:Hide()
    plain:CreateTexture(nil, "ARTWORK")
    ok(Has(G.Inside(page, UI), "unresolved"), "any other frame's unplaced art still fails")
end)

Fresh(nil, function(_, page, UI)
    local progress = Panel(page, "progress")
    local out = CreateFrame("Frame", nil, progress.body)
    out:SetSize(50, 20)
    out:SetPoint("TOPLEFT", progress, "TOPLEFT", 370, 0)
    local f = G.Inside(page, UI)
    ok(Has(f, "progress:") and Has(f, "outside"), "Inside overflow: " .. Clean(f))
    out:Hide()
    eq(#G.Inside(page, UI), 0, "hidden: skipped")
    out:Show()
    progress.body:Hide()
    eq(#G.Inside(page, UI), 0, "a hidden ancestor hides its descendants")
end)

Fresh(nil, function(_, page, UI)
    local ready = Panel(page, "ready")
    local tall = CreateFrame("Frame", nil, ready.area.content)
    tall:SetSize(50, 20)
    tall:SetPoint("TOPLEFT", ready.area.content, "TOPLEFT", 0, -5000)
    eq(Clean(G.Inside(page, UI)), "", "under a scroll area only the horizontal extent counts")
    tall:SetPoint("TOPLEFT", ready.area.content, "TOPLEFT", 400, -5)
    ok(Has(G.Inside(page, UI), "outside"), "a row wider than the scroll frame is found")
end)

Fresh(nil, function(_, page, UI)
    local factions = Panel(page, "factions")
    local row = UI.TwoLineRow(factions, { height = 26 })
    row:SetRowWidth(200)
    row:Set({ title = "Escaped" })
    row:SetPoint("BOTTOMLEFT", factions, "BOTTOMLEFT", 6, 0)
    local f = G.Inside(page, UI)
    ok(Has(f, "factions: /") and Has(f, "outside 404,214 382x220"), "a row parented to the panel over its footer is bounded by the body: " .. Clean(f))
    row:Hide()
    eq(Clean(G.Inside(page, UI)), "", "hidden: skipped")
end)

Fresh(nil, function(fx, page, UI)
    local ready = Panel(page, "ready")
    local rows = ready.rows
    rows[3]:ClearAllPoints()
    rows[3]:SetPoint("TOPLEFT", ready:Body(), "TOPLEFT", 0, -(2 * 40 + 3))
    local f = G.Rhythm(page, UI)
    ok(Has(f, "ready: twoLineRow at 83, want 80"), "Rhythm: a stacked row 3 px off: " .. Clean(f))
    ok(Has(G.Check(page, UI), "ready: twoLineRow at 83"), "Check runs the rhythm")
    eq(#fx.errors, 0)
end)

Fresh({ atlases = "all", state = "sparse" }, function(_, page, UI)
    local running = Panel(page, "running")
    eq(running.columns, 2)
    local third = running.rows[3]
    third:ClearAllPoints()
    third:SetPoint("TOPLEFT", running:Body(), "TOPLEFT", UI.Grid.INSET, -(22 + 7))
    local f = G.Rhythm(page, UI)
    ok(Has(f, "running: factLine at 29, want 26"), "Rhythm: a column stack is checked per column: " .. Clean(f))
end)

Fresh(nil, function(_, page, UI)
    local progress = Panel(page, "progress")
    for _, cell in ipairs(page.cells) do cell:Hide() end
    local body = progress:Body()
    local a, b, c = body:CreateFontString(), body:CreateFontString(), CreateFrame("Frame", nil, body)
    a.gridName, b.gridName, c.gridName = "heading", "label", "lone"
    a:SetText("Most to pick up"); a:SetPoint("TOPLEFT", body, "TOPLEFT", 6, 0)
    b:SetText("Argent Dawn"); b:SetPoint("TOPLEFT", body, "TOPLEFT", 6, -14)
    c:SetSize(100, 20); c:SetPoint("TOPLEFT", body, "TOPLEFT", 200, -40)
    local f = G.Rhythm(page, UI)
    ok(Has(f, "progress: label at 14, want 16"), "Rhythm: a hand-placed body is checked: " .. Clean(f))
    ok(Has(f, "progress: lone first at 40, want 0"), "a frame with no predecessor must sit at the top: " .. Clean(f))
    eq(#f, 2, "nothing else is flagged")
    local allow = W.Allow({ { "progress: label after heading", "seeded: a label tucked under its heading" },
        { "progress: lone at top", "seeded: a frame placed apart" },
        { "progress: gone after heading", "seeded: never matches" } })
    local named = G.Rhythm(page, UI, allow)
    eq(Clean(named), "", "an allowlisted gap is silent")
    eq(table.concat(allow.Unused(), ","), "progress: gone after heading")
    eq(#allow.Unused(), 1, "the entry nothing matches is reported stale")
end)

do
    local fx = Build({ atlases = "all", state = "typical", realWidths = true })
    local band = fx.page.band
    eq(fx.ns.UI.TextWidth(band.title), #band.title:GetText() * 0.55 * 20, "real widths follow the title role's 20 px font")
    local row = Panel(fx.page, "ready").rows[2]
    eq(fx.ns.UI.TextWidth(row.detail), #row.detail:GetText() * 0.55 * 10, "and the small role's 10 px font")
    fx.Done()
    local plain = Build({ atlases = "all", state = "typical" })
    eq(plain.ns.UI.TextWidth(plain.page.band.title), #plain.page.band.title:GetText() * 5, "off by default: 5 px a character")
    plain.Done()
end

local RUNS = {
    { atlases = "all" }, { atlases = "none" }, { atlases = "all", skinned = true },
    { atlases = "all", realWidths = true }, { atlases = "none", skinned = true, realWidths = true },
}
for _, run in ipairs(RUNS) do
    for _, state in ipairs({ "typical", "sparse", "full", "variant" }) do
        local fx = Build({ atlases = run.atlases, skinned = run.skinned, state = state, realWidths = run.realWidths })
        local label = (run.atlases .. (run.skinned and " skinned " or " ") .. (run.realWidths and "real widths " or "") .. state)
        local f = G.Check(fx.page, fx.ns.UI)
        eq(#f, 0, label .. ": " .. Clean(f))
        if state == "full" then
            ok(Panel(fx.page, "ready").area.thumb:IsShown(), label .. ": ready scrolls")
            ok(Panel(fx.page, "factions").area.thumb:IsShown(), label .. ": factions scrolls")
        end
        if state == "typical" then
            eq(Panel(fx.page, "ready").area.thumb:IsShown(), false, label .. ": four rows fit")
        end
        fx.Done()
    end
end

do
    local fx = Build({ atlases = "all", state = "typical" })
    local UI = fx.ns.UI
    for _, state in ipairs({ "full", "sparse", "typical", "variant", "full", "typical" }) do
        fx.SetState(state)
        local f = G.Check(fx.page, UI)
        eq(#f, 0, "SetState " .. state .. ": " .. Clean(f))
    end
    fx.Done()
end

local EXEMPT = W.Allow({ { "reputation", "keeps its nav row and 109 px header; the spec leaves it off the grid" } })
do
    local rfx = RepBuild({})
    local f = G.Check(rfx.win, rfx.ns.UI)
    eq(#f, 1); eq(f[1], "no grid panels")
    eq(#G.Judge("reputation", rfx.win, rfx.ns.UI, EXEMPT), 0, "the reputation page is exempt")
    rfx.Done()
end
eq(#EXEMPT.Unused(), 0, "no stale exemption entry")

do
    local fx = Build({ atlases = "all", state = "typical" })
    local stale = W.Allow({ { "layout", "seeded: this page passes the grid" } })
    local f = G.Judge("layout", fx.page, fx.ns.UI, stale, W.Allow({ { "progress: no gaps", "cells side by side" } }))
    ok(Has(f, "stale exemption layout"), "an exempt page that passes is stale")
    eq(#stale.Unused(), 0)
    eq(#W.Allow({ { "gone", "never matched" } }).Unused(), 1, "an unmatched entry is reported unused")
    fx.Done()
end
