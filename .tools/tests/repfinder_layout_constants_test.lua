local Build = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()
local W = assert(loadfile(".tools/tests/repfinder_walk.lua"))()

local function Find(root, suffix)
    local found
    W.Each(root, function(o, path) if not found and path:sub(-#suffix) == suffix then found = o end end)
    return found
end

local function Point(o, name)
    for _, p in ipairs(o.points or {}) do
        if p[1] == name then return p end
    end
end

local QUEST_LOG = { questRow = true, stepRow = true, alsoLabel = true }

-- Quest log rows, their steps and the Also label stack with no gap, like the game's quest log.
local function Rhythm(content, L)
    local byY, lines = {}, {}
    for _, c in ipairs(content.children or {}) do
        local p = Point(c, "TOPLEFT")
        local placed = c.kind ~= "Texture" and (c.kind ~= "FontString" or (c.height or 0) > 0)
        if p and c.shown ~= false and placed then
            local y = -p[5]
            local line = byY[y]
            if not line then
                line = { y = y, height = 0, items = {} }
                byY[y] = line
                lines[#lines + 1] = line
            end
            line.height = math.max(line.height, c.height or 0)
            line.items[#line.items + 1] = c
        end
    end
    table.sort(lines, function(a, b) return a.y < b.y end)
    local bad, stacked = {}, 0
    for i = 2, #lines do
        local prev, line = lines[i - 1], lines[i]
        local kind, prevKind = W.Kind(line.items[1]), W.Kind(prev.items[1])
        local gap = L.ROW_GAP
        if kind == "zoneHeader" then
            gap = L.GROUP_GAP
            if prevKind == "zoneHeader" then stacked = stacked + 1 end
        elseif prevKind ~= "zoneHeader" and QUEST_LOG[kind] and QUEST_LOG[prevKind] then
            gap = 0
        end
        local want = prev.y + prev.height + gap
        if line.y ~= want then bad[#bad + 1] = tostring(kind) .. " at " .. line.y .. ", want " .. want end
    end
    return bad, #lines, stacked
end

local function Edges(win, L)
    local bad = {}
    local function X(o, point, want, what)
        local p = o and Point(o, point)
        if not p or p[4] ~= want then bad[#bad + 1] = what .. " " .. point .. " x " .. tostring(p and p[4]) .. ", want " .. want end
    end
    local function Bottom(o, point, what)
        local p = o and Point(o, point)
        if not p or p[5] ~= L.BOTTOM then bad[#bad + 1] = what .. " bottom " .. tostring(p and p[5]) .. ", want " .. L.BOTTOM end
    end
    X(Find(win, "overview/grid"), "TOPLEFT", L.PAD, "overview grid")
    X(Find(win, "page/left"), "TOPLEFT", L.PAD, "quest list")
    X(Find(win, "page/rewards"), "TOPLEFT", L.PAD, "rewards")
    X(Find(win, "page/emptyArea"), "TOPLEFT", L.PAD, "empty area")
    X(Find(win, "page/rewards"), "BOTTOMRIGHT", -L.PAD, "rewards")
    X(Find(win, "page/detail"), "BOTTOMRIGHT", -L.PAD, "detail")
    Bottom(Find(win, "overview/grid"), "BOTTOMRIGHT", "overview grid")
    Bottom(Find(win, "page/left"), "BOTTOMLEFT", "quest list")
    Bottom(Find(win, "page/detail"), "BOTTOMRIGHT", "detail")
    Bottom(Find(win, "page/detail/scroll"), "BOTTOMRIGHT", "detail body")
    X(Find(win, "scrollChild/noMatch"), "TOPLEFT", L.LABEL_X, "no-match line")
    X(Find(win, "page/left/countIcon"), "TOPLEFT", L.LABEL_X, "count icon")
    W.Each(win, function(o, path)
        if W.Kind(o) == "zoneHeader" then
            if o.height ~= L.HEADER_H then bad[#bad + 1] = path .. " header height " .. tostring(o.height) end
            X(o.label, "LEFT", L.LABEL_X, path .. " label")
        end
        if W.Label(o) == "nav" then
            for _, c in ipairs(o.children) do
                local p = Point(c, "LEFT") or Point(c, "RIGHT")
                if p and type(p[2]) == "table" and p[2] ~= o and math.abs(p[4]) ~= L.NAV_GAP then
                    bad[#bad + 1] = path .. "/" .. W.Label(c) .. " nav gap " .. tostring(p[4])
                end
            end
        end
    end)
    return bad
end

local fx = Build({})
local L = fx.R.UI.Layout

local function Seed(specs)
    local seed = CreateFrame("Frame", nil, UIParent)
    for _, spec in ipairs(specs) do
        local f = CreateFrame("Button", nil, seed)
        f:SetSize(100, spec[3])
        if spec[1] == "zoneHeader" then f.SetLocked, f.fold = function() end, true end
        f:SetPoint("TOPLEFT", seed, "TOPLEFT", spec[4] or 0, -spec[2])
    end
    return seed
end
local found = table.concat((Rhythm(Seed({ { "zoneHeader", 0, 26 }, { "row", 26, 26 }, { "row", 56, 26 }, { "zoneHeader", 86, 26 },
    { "zoneHeader", 116, 26 } }), L)), "; ")
ok(found:find("nil at 26, want 30", 1, true), "seeded: a row without ROW_GAP after its header is flagged: " .. found)
ok(found:find("zoneHeader at 86, want 92", 1, true), "seeded: a header without GROUP_GAP after a row is flagged")
ok(found:find("zoneHeader at 116, want 122", 1, true), "seeded: a header 4 px too far after a collapsed header is flagged")
local function Book(seed, y, h)
    local f = CreateFrame("Button", nil, seed)
    f:SetSize(100, h)
    f.pin, f.sub, f.SetRowWidth = true, true, function() end
    f:SetPoint("TOPLEFT", seed, "TOPLEFT", 0, -y)
end
local bseed = CreateFrame("Frame", nil, UIParent)
Book(bseed, 0, 36); Book(bseed, 36, 36); Book(bseed, 76, 36)
found = table.concat((Rhythm(bseed, L)), "; ")
eq(found, "bookRow at 36, want 40", "seeded: book rows without ROW_GAP between them are flagged")
local shuffled, seedLines, seedStacked = Rhythm(Seed({ { "row", 30, 26, 388 }, { "zoneHeader", 0, 26 }, { "zoneHeader", 66, 26 }, { "row", 30, 26 },
    { "zoneHeader", 102, 26 } }), L)
eq(#shuffled, 0, "pooled rows reused out of order still group by line: " .. table.concat(shuffled, "; "))
eq(seedLines, 4); eq(seedStacked, 1, "a header straight after a collapsed one is counted")
local seed = CreateFrame("Frame", nil, UIParent)
local nav = CreateFrame("Frame", nil, seed); seed.nav = nav
local a = CreateFrame("Button", nil, nav); nav.a = a
local b = CreateFrame("Button", nil, nav); nav.b = b; b:SetPoint("LEFT", a, "RIGHT", 6, 0)
local header = CreateFrame("Button", nil, seed); seed.header = header
header.SetLocked, header.fold = function() end, true; header:SetSize(100, 24)
header.label = header:CreateFontString(); header.label:SetPoint("LEFT", header, "LEFT", 8, 0)
found = table.concat(Edges(seed, L), "; ")
ok(found:find("nav gap 6", 1, true), "seeded: a nav gap off NAV_GAP is flagged: " .. found)
ok(found:find("header height 24", 1, true), "seeded: a header off HEADER_H is flagged")
ok(found:find("label LEFT x 8", 1, true), "seeded: a header label off LABEL_X is flagged")
ok(found:find("overview grid TOPLEFT x nil", 1, true), "seeded: a missing content edge is flagged")

local function RailRhythm(rail, lay)
    local bad, items = {}, {}
    local function Collect(pool, kind)
        for _, o in ipairs(pool) do
            local p = o.shown ~= false and Point(o, "TOPLEFT")
            if p then items[#items + 1] = { kind = kind, y = -p[5], x = p[4], o = o } end
        end
    end
    Collect(rail.labels, "label"); Collect(rail.lines, "line")
    table.sort(items, function(x, y) return x.y < y.y end)
    if not items[1] or items[1].kind ~= "label" or items[1].y ~= lay.PAD then bad[#bad + 1] = "first label not at PAD: " .. tostring(items[1] and items[1].y) end
    for i, it in ipairs(items) do
        if it.kind == "label" and it.x ~= lay.LABEL_X then bad[#bad + 1] = "label " .. i .. " x " .. tostring(it.x) .. ", want " .. lay.LABEL_X end
        local prev = items[i - 1]
        if prev then
            local want
            if it.kind == "line" and prev.kind == "label" then want = prev.y + prev.o:GetStringHeight() + lay.ROW_GAP
            elseif it.kind == "line" then want = prev.y + lay.HEADER_H
            else want = prev.y + lay.HEADER_H + lay.GROUP_GAP end
            if prev.kind == "label" and it.kind == "label" then want = nil; bad[#bad + 1] = "label " .. i .. " follows a label with no line" end
            if want and it.y ~= want then bad[#bad + 1] = it.kind .. " " .. i .. " at " .. it.y .. ", want " .. want end
        end
    end
    local runs = {}
    for _, o in ipairs(rail.runLines) do
        local p = o.shown ~= false and Point(o, "BOTTOMLEFT")
        if p then runs[#runs + 1] = { x = p[4], y = p[5] } end
    end
    table.sort(runs, function(x, y) return x.y < y.y end)
    local more = rail.more and rail.more.shown ~= false and Point(rail.more, "BOTTOMLEFT")
    local slot = more and lay.HEADER_H or 0
    if not runs[1] then bad[#bad + 1] = "no running line shown"; return bad, #items end
    if runs[1].y ~= lay.BOTTOM + slot then bad[#bad + 1] = "running block bottom " .. runs[1].y .. ", want " .. lay.BOTTOM + slot end
    for i, r in ipairs(runs) do
        if r.x ~= 0 then bad[#bad + 1] = "running line " .. i .. " x " .. r.x end
        if runs[i - 1] and r.y ~= runs[i - 1].y + lay.HEADER_H then bad[#bad + 1] = "running line " .. i .. " at " .. r.y .. ", want " .. runs[i - 1].y + lay.HEADER_H end
    end
    if more then
        local inside = more[5] >= lay.BOTTOM and more[5] + rail.more:GetStringHeight() <= lay.BOTTOM + lay.HEADER_H
        if more[4] ~= lay.LABEL_X or not inside then bad[#bad + 1] = "more line at " .. more[4] .. "," .. more[5] .. " outside its slot" end
    end
    local top = runs[#runs]
    local heading = rail.runHeading and rail.runHeading.shown ~= false and Point(rail.runHeading, "BOTTOMLEFT")
    if heading then
        if heading[4] ~= lay.LABEL_X then bad[#bad + 1] = "running heading x " .. heading[4] end
        if heading[5] ~= top.y + lay.HEADER_H + lay.ROW_GAP then bad[#bad + 1] = "running heading at " .. heading[5] .. ", want " .. top.y + lay.HEADER_H + lay.ROW_GAP end
    end
    local last = items[#items]
    if last and last.y + lay.HEADER_H > rail:GetHeight() - (top.y + lay.HEADER_H) then bad[#bad + 1] = "running block overlaps the section lines" end
    return bad, #items
end

local function RailSeed(spec)
    local rail = CreateFrame("Frame", nil, UIParent)
    rail.labels, rail.lines, rail.runLines = {}, {}, {}
    rail.more = rail:CreateFontString(); rail.more:Hide()
    local function Label(y, x)
        local fs = rail:CreateFontString(); fs:SetText("Go"); fs:SetPoint("TOPLEFT", rail, "TOPLEFT", x or 10, -y)
        rail.labels[#rail.labels + 1] = fs
        return fs
    end
    local function Line(y)
        local line = CreateFrame("Button", nil, rail); line:SetSize(149, 26); line:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, -y)
        rail.lines[#rail.lines + 1] = line
    end
    local h = Label(spec.first or 14, spec.labelX):GetStringHeight()
    Line(spec.line1 or (14 + h + 4)); Line(spec.line2 or (14 + h + 4 + 26))
    Label(spec.second or (14 + h + 4 + 52 + 10))
    Line(spec.line3 or (14 + h + 4 + 52 + 10 + h + 4))
    rail:SetSize(150, 470)
    for i = 1, 2 do
        local run = CreateFrame("Button", nil, rail); run:SetSize(149, 26)
        run:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", i == 1 and spec.runX or 0, i == 1 and (spec.bottom or 10) or (spec.run2 or 36))
        rail.runLines[i] = run
    end
    rail.runHeading = rail:CreateFontString(); rail.runHeading:SetText("Running")
    rail.runHeading:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 10, spec.heading or 66)
    return rail
end
local seedL = { PAD = 14, LABEL_X = 10, ROW_GAP = 4, GROUP_GAP = 10, HEADER_H = 26, BOTTOM = 10 }
eq(table.concat((RailRhythm(RailSeed({}), seedL)), "; "), "", "the seeded rail follows the rhythm")
local function Seeded(spec) return table.concat((RailRhythm(RailSeed(spec), seedL)), "; ") end
found = Seeded({ first = 20 }); ok(found:find("first label not at PAD", 1, true), "seeded: a first label off PAD is flagged: " .. found)
found = Seeded({ labelX = 6 }); ok(found:find("x 6, want 10", 1, true), "seeded: a label off LABEL_X is flagged: " .. found)
found = Seeded({ line1 = 40 }); ok(found:find("line 2 at 40", 1, true), "seeded: a line off ROW_GAP below its label is flagged: " .. found)
found = Seeded({ line2 = 70 }); ok(found:find("line 3 at 70", 1, true), "seeded: a gap between lines is flagged: " .. found)
found = Seeded({ second = 80 }); ok(found:find("label 4 at 80", 1, true), "seeded: a group off GROUP_GAP is flagged: " .. found)
found = Seeded({ bottom = 14 }); ok(found:find("running block bottom 14", 1, true), "seeded: a running block off BOTTOM is flagged: " .. found)
found = Seeded({ runX = 3 }); ok(found:find("running line 1 x 3", 1, true), "seeded: a running line off x 0 is flagged: " .. found)
found = Seeded({ run2 = 40 }); ok(found:find("running line 2 at 40", 1, true), "seeded: a gap between running lines is flagged: " .. found)
found = Seeded({ heading = 70 }); ok(found:find("running heading at 70", 1, true), "seeded: a heading off ROW_GAP is flagged: " .. found)
found = Seeded({ line3 = 330, bottom = 10, run2 = 36, heading = 66 }); ok(not found:find("overlaps", 1, true), "a rail with room does not overlap")
found = Seeded({ line3 = 420 }); ok(found:find("overlaps the section lines", 1, true), "seeded: a section line running into the running block is flagged: " .. found)

local hubWin = fx.hub
local railBad, railItems = RailRhythm(hubWin.rail, L)
ok(railItems >= 4, "the rail has labels and lines to check: " .. railItems)
ok(#railBad == 0, "hub rail rhythm: " .. table.concat(railBad, "; "))
ok(#hubWin.rail.runLines > 0 and hubWin.rail.runLines[1].shown ~= false, "the running block is shown")
local function Shown(list)
    local out = {}
    for _, f in ipairs(list) do if f:IsShown() then out[#out + 1] = f end end
    return out
end
local overflow = {}
for i = 1, 14 do overflow[i] = { text = "Running " .. i } end
hubWin.rail:Update(fx.ns.Hub.Sections(), "reputation", {}, overflow)
ok(hubWin.rail.more:IsShown(), "the rail shows its +N more line")
railBad = RailRhythm(hubWin.rail, L)
ok(#railBad == 0, "hub rail rhythm with +N more: " .. table.concat(railBad, "; "))
fx.ns.Hub.Refresh()
fx.env.RunTimers()
railBad = RailRhythm(hubWin.rail, L)
ok(#railBad == 0, "hub rail rhythm after Refresh: " .. table.concat(railBad, "; "))
ok(not hubWin.rail.more:IsShown(), "Refresh brings back the single running entry")
eq(#Shown(hubWin.rail.runLines), 1, "one running line, as Probe left it")
eq(Shown(hubWin.rail.lines)[2].count:GetText(), "1", "the rail count is back")
local host = hubWin.pageHost
eq(host:GetWidth(), 800, "the page host is 800 wide"); eq(host:GetHeight(), 470, "and 470 high")
eq(Point(host, "TOPLEFT")[4], 150, "the page host starts right of the 150 px rail")
eq(Point(host, "TOPLEFT")[5], 0, "the page host starts right below the title bar")

local function Lists(what, want)
    local checked, stackedAll = {}, 0
    for _, suffix in ipairs({ "overview/grid/scroll/scrollChild", "left/list/scroll/scrollChild", "rewards/area/scroll/scrollChild" }) do
        local content = Find(fx.win, suffix)
        if content and W.Visible(content, fx.win) then
            local bad, n, stacked = Rhythm(content, L)
            checked[#checked + 1] = suffix
            stackedAll = stackedAll + stacked
            ok(n >= 3, what .. " " .. suffix .. " has lines to check: " .. n)
            ok(#bad == 0, what .. " " .. suffix .. " vertical rhythm: " .. table.concat(bad, "; "))
        end
    end
    eq(table.concat(checked, ", "), table.concat(want, ", "), what .. " checks every list it shows")
    return stackedAll
end
local bad = Edges(fx.win, L)
ok(#bad == 0, "edges, insets and gaps from R.UI.Layout: " .. table.concat(bad, "; "))
local OV, QL, RW = "overview/grid/scroll/scrollChild", "left/list/scroll/scrollChild", "rewards/area/scroll/scrollChild"
Lists("quests view", { OV, QL })

local R, model, fm = fx.R, fx.model, fx.fm
local view = { selected = { [576] = 100 }, expanded = { [100] = true } }
R.SetKindCollapsed("classic", true); R.SetCollapsed("zone:Felwood", true)
fx.win.overview:Update(model, R.Settings(), R.OverviewOptions())
fx.win.page:Update(fm, view)
ok(Lists("collapsed groups", { OV, QL }) >= 2, "a collapsed kind and a collapsed zone put a header right after a header")
R.SetKindCollapsed("classic", false); R.SetCollapsed("zone:Felwood", false)

fx.ns.CharData("repFinder").favourites = {}
fx.win.overview:Update(model, R.Settings(), R.OverviewOptions())
local hint = Find(fx.win, "overview/grid/scroll/scrollChild/hint")
ok(hint and hint.shown ~= false, "the empty Favourites hint shows")
eq(hint and Point(hint, "TOPLEFT")[4], L.LABEL_X, "the Favourites hint at LABEL_X")
local repeatOnly = {}
for k, v in pairs(fm) do repeatOnly[k] = v end
repeatOnly.groups = { zones = {}, repeatable = fm.groups.repeatable, later = {} }
fx.win.page:Update(repeatOnly, {})
local empty = Find(fx.win, "left/list/scroll/scrollChild/empty")
ok(empty and empty.shown ~= false, "the one-line empty text shows for a faction with only repeatables")
eq(empty and Point(empty, "TOPLEFT")[4], L.LABEL_X, "the quest list's empty line at LABEL_X")
fx.win.page:Update(fm, view)

fx.win.page:SetView("rewards")
local vendorLine = Find(fx.win, "rewards/area/scroll/scrollChild/vendors[]")
ok(vendorLine and vendorLine.shown ~= false, "the rewards view checks its vendor lines")
eq(#fx.win.page.rewards.vendors, 2, "both vendor lines are laid out")
Lists("rewards view", { OV, RW })
local rewardsHeader = Find(fx.win, "rewards/area/scroll/scrollChild/headers[]")
fx.env.Fire(rewardsHeader, "OnClick")
ok(Lists("collapsed standing", { OV, RW }) >= 1, "a collapsed standing puts a header right after a header")
fx.Done()

local BookEdges = setfenv(assert(loadfile(".tools/tests/books_layout_edges.lua")), getfenv(1))()(Point, W)
local BuildBooks = setfenv(assert(loadfile(".tools/tests/books_window_fixture.lua")), getfenv(1))()
local books = BuildBooks({ atlases = "all" })
local BL = books.ns.UI.Layout
local function BookSeed(opts)
    local pseed = CreateFrame("Frame", nil, UIParent)
    pseed.header = CreateFrame("Frame", nil, pseed)
    pseed.list = CreateFrame("Frame", nil, pseed)
    pseed.list:SetPoint("TOPLEFT", pseed, "TOPLEFT", opts.listX or BL.PAD, -43)
    pseed.list:SetPoint("BOTTOMLEFT", pseed, "BOTTOMLEFT", BL.PAD, BL.BOTTOM)
    pseed.list:SetWidth(opts.listW or 392)
    pseed.detail = CreateFrame("Frame", nil, pseed)
    pseed.detail:SetPoint("TOPLEFT", pseed, "TOPLEFT", opts.paneX or (BL.PAD + 392 + BL.PAD), opts.paneTop or -43)
    if not opts.noRight then pseed.detail:SetPoint("BOTTOMRIGHT", pseed, "BOTTOMRIGHT", opts.paneRight or -BL.PAD, opts.paneBottom or BL.BOTTOM) end
    return pseed
end
found = table.concat(BookEdges(BookSeed({ listX = 10 }), BL), "; ")
ok(found:find("list x TOPLEFT 10, want 14", 1, true), "seeded: a list off PAD is flagged: " .. found)
ok(found:find("count icon CENTER nil", 1, true), "seeded: a missing count icon point is flagged")
found = table.concat(BookEdges(BookSeed({ paneX = 400 }), BL), "; ")
ok(found:find("detail x TOPLEFT 400, want 420", 1, true), "seeded: a pane off the list's right edge plus PAD is flagged: " .. found)
found = table.concat(BookEdges(BookSeed({ paneTop = -50 }), BL), "; ")
ok(found:find("detail top TOPLEFT -50, want -43", 1, true), "seeded: a pane top off the list's is flagged: " .. found)
found = table.concat(BookEdges(BookSeed({ noRight = true }), BL), "; ")
ok(found:find("detail right BOTTOMRIGHT nil, want -14", 1, true) and found:find("detail bottom BOTTOMRIGHT nil, want 10", 1, true), "seeded: a pane without a BOTTOMRIGHT is flagged: " .. found)
found = table.concat(BookEdges(BookSeed({ paneRight = -20, paneBottom = 4 }), BL), "; ")
ok(found:find("detail right BOTTOMRIGHT -20, want -14", 1, true) and found:find("detail bottom BOTTOMRIGHT 4, want 10", 1, true), "seeded: a pane with wrong right and bottom insets is flagged")
found = table.concat(BookEdges(BookSeed({ listW = 300 }), BL), "; ")
ok(found:find("list width 300, want 392", 1, true), "seeded: a list of the wrong width is flagged: " .. found)

local BOOK_LIST = "list/scroll/scrollChild"
local function BookList(what, least)
    local content = Find(books.win, BOOK_LIST)
    local wrong, n, stacked = Rhythm(content, BL)
    ok(n >= least, what .. ": the book list has lines to check: " .. n)
    ok(#wrong == 0, what .. ": book list vertical rhythm: " .. table.concat(wrong, "; "))
    return stacked
end
local bookBad = BookEdges(books.win, BL)
ok(#bookBad == 0, "book window edges, insets and gaps from UI.Layout: " .. table.concat(bookBad, "; "))
BookList("book list", 3)
books.Mixed()
ok(books.win.hint and books.win.hint.shown, "a hint block is open")
eq(Point(books.win.hint, "TOPLEFT")[2], books.win.detail.content, "the hint block sits in the pane")
eq(Point(books.win.hint, "TOPLEFT")[4], 0); eq(Point(books.win.hint, "TOPLEFT")[5], 0, "at the pane's top-left")
BookList("hint open", 3)
for _, h in ipairs(books.win.headers) do if not h.collapsed then books.env.Fire(h, "OnClick"); break end end
ok(BookList("collapsed continent", 2) >= 1, "a collapsed continent puts a header right after a header")
books.AllHidden()
ok(books.win.empty.shown and books.win.list.shown == false, "the empty state replaces the list")
eq(Point(books.win.empty, "CENTER")[2], books.win.emptyArea, "the empty state is centred in the area under the header")
eq(books.win.detail.shown, false, "the pane hides with the empty state")
books.Done()

setfenv(assert(loadfile(".tools/tests/repfinder_track_guards.lua")), getfenv(1))().Layout({ Build = Build, Edges = Edges })
setfenv(assert(loadfile(".tools/tests/repfinder_givers_guards.lua")), getfenv(1))().Layout({ Build = Build, Edges = Edges })
setfenv(assert(loadfile(".tools/tests/repfinder_writlink_guards.lua")), getfenv(1))().Layout({ Build = Build, Edges = Edges })
setfenv(assert(loadfile(".tools/tests/repfinder_currency_guards.lua")), getfenv(1))().Layout({ Build = Build, Edges = Edges })
setfenv(assert(loadfile(".tools/tests/hub_pages_guards.lua")), getfenv(1))().Layout({ W = W, Rhythm = Rhythm, Point = Point })
