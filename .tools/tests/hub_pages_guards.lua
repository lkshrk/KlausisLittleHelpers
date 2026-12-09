-- Runs in the calling test's environment (setfenv): ok, eq and the fixtures' globals are that file's.
local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
local Build = setfenv(assert(loadfile(".tools/tests/hub_pages_fixture.lua")), getfenv(1))()

local RUNS = { { name = "today, all atlases", atlases = "all" }, { name = "today, no atlases", atlases = "none" },
    { name = "today, skinned", skinned = true } }
local G = { RUNS = RUNS }

function G.Lists(W, own)
    return {
        controls = W.Allow(HUB.Join(HUB.controls, own or {
            { "rows[]", "Today row, Layout.HEADER_H" },
            { "zoneHeader", "Today group header, Layout.HEADER_H" },
        })),
        highlights = W.Allow({}),
        alphas = W.Allow({ { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9): title bar" } }),
        blanks = W.Allow({}),
        meaning = W.Allow({}),
    }
end

local function WashProblems(row, UI, fire)
    local hl = row.hl
    if not hl then return "no hover wash" end
    local c = hl.colorTexture
    if not c or c[1] ~= 1 or c[2] ~= 1 or c[3] ~= 1 or math.abs(c[4] - UI.HOVER_ALPHA) > 1e-6 then return "wash colour" end
    local full = #hl.points == 2
    for _, p in ipairs(hl.points) do full = full and (p[1] == "TOPLEFT" or p[1] == "BOTTOMRIGHT") and p[2] == row and p[4] == 0 and p[5] == 0 end
    if not full then return "wash inset" end
    if not fire then return nil end
    fire(row, "OnEnter")
    local shown = hl.shown ~= false
    fire(row, "OnLeave")
    if not shown then return "wash not shown on hover" end
    if hl.shown ~= false then return "wash stays after leave" end
end

local function RowProblems(page, L, fire)
    local bad = {}
    for i, row in ipairs(page.view.rows) do
        local wash = WashProblems(row, ns.UI, fire)
        if wash then bad[#bad + 1] = "row " .. i .. " " .. wash end
        if row:GetHeight() ~= 36 then bad[#bad + 1] = "row " .. i .. " at " .. row:GetHeight() end
        for _, name in ipairs({ "startButton", "openButton" }) do
            local b = row[name]
            if b.width ~= 64 or b.height ~= 22 or b.template ~= "UIMenuButtonStretchTemplate" then bad[#bad + 1] = name .. " at " .. b.width .. "x" .. b.height end
        end
        if row.gear.width ~= 20 or row.gear.height ~= 20 then bad[#bad + 1] = "gear at " .. row.gear.width end
        if row.title.points[1][4] ~= L.LABEL_X then bad[#bad + 1] = "title off LABEL_X" end
    end
    return bad
end

local function DesignHelpers(ctx)
    local W, Walk, Report = ctx.W, ctx.Walk, ctx.Report
    local L = ns.UI.Layout
    local own = { { "zoneHeader", "group header, Layout.HEADER_H" }, { "rows[]", "Today row: its page stays built, hidden, while Helpers shows" } }
    local lists = G.Lists(W, own)
    local seededRow = { GetHeight = function() return 30 end }
    local seeded = { view = { rows = { seededRow } } }
    seededRow.startButton = { width = 64, height = 24, template = "UIMenuButtonStretchTemplate" }
    seededRow.openButton, seededRow.gear = { width = 64, height = 22, template = "UIMenuButtonStretchTemplate" }, { width = 24, height = 24 }
    seededRow.title = { points = { { "TOPLEFT", nil, nil, 3 } } }
    local found = table.concat(RowProblems(seeded, L), "; ")
    ok(found:find("row 1 no hover wash", 1, true), "seeded: a row without a hover wash is flagged: " .. found)
    ok(found:find("row 1 at 30", 1, true) and found:find("startButton at 64x24", 1, true) and found:find("gear at 24", 1, true) and found:find("title off LABEL_X", 1, true),
        "seeded: a Helpers row off 36 px, a 24 px button, a 24 px gear and a stray title are flagged: " .. found)
    for _, run in ipairs(RUNS) do
        local name = run.name:gsub("^today", "helpers")
        local fx = Build(run)
        fx.OpenHelpers()
        local function Check(list, what) Report(list, name .. ": " .. what) end
        ok(#fx.helpers.view.rows >= 4 and #fx.helpers.view.headers >= 1, name .. ": the walk reaches the rows")
        Check(RowProblems(fx.helpers, L, fx.env.Fire), "row geometry and wash")
        if run == RUNS[1] then
            local row = fx.helpers.view.rows[1]
            local hl, alpha = row.hl, row.hl.colorTexture
            hl:SetColorTexture(1, 1, 1, 0.2)
            found = table.concat(RowProblems(fx.helpers, L, fx.env.Fire), "; ")
            ok(found:find("row 1 wash colour", 1, true), "seeded: a built row with an off-scale wash is flagged: " .. found)
            hl:SetColorTexture(alpha[1], alpha[2], alpha[3], alpha[4])
            local b = row.openButton
            local h = b.height
            b:SetSize(b.width, 24)
            found = table.concat(RowProblems(fx.helpers, L, fx.env.Fire), "; ")
            ok(found:find("openButton at 64x24", 1, true), "seeded: a built row's 24 px button is flagged: " .. found)
            b:SetSize(b.width, h)
            local row1 = fx.helpers.view.rows[1]
            row1:SetHeight(30)
            ok(table.concat(RowProblems(fx.helpers, L, fx.env.Fire), "; "):find("row 1 at 30", 1, true), "seeded: a built 30 px row is flagged")
            row1:SetHeight(36)
            Check(RowProblems(fx.helpers, L, fx.env.Fire), "restored rows are clean")
        end
        Walk(fx, lists, run, "", L, Check)
        fx.Done()
        local empty = Build({ atlases = run.atlases, skinned = run.skinned, empty = true, probe = false })
        empty.OpenHelpers()
        ok(empty.helpers.empty:IsShown(), name .. ": the empty state shows")
        Walk(empty, lists, run, "empty: ", L, Check)
        empty.Done()
    end
    for _, key in ipairs({ "controls", "highlights", "alphas", "blanks", "meaning" }) do
        Report(lists[key].Unused(), "stale Helpers " .. key .. " allowlist entries")
    end
end

function G.Design(ctx)
    DesignHelpers(ctx)
    setfenv(assert(loadfile(".tools/tests/route_page_guards.lua")), getfenv(1))().Design(ctx)
    setfenv(assert(loadfile(".tools/tests/writs_page_guards.lua")), getfenv(1))().Design(ctx)
    local W, Walk, Report = ctx.W, ctx.Walk, ctx.Report
    local lists = G.Lists(W)
    for _, run in ipairs(RUNS) do
        local fx = Build(run)
        local function Check(list, what) Report(list, run.name .. ": " .. what) end
        if run == RUNS[1] then
        local seed = CreateFrame("Frame", nil, UIParent)
        seed.rows = {}
        local tall = CreateFrame("Button", nil, seed); tall:SetSize(764, 30); seed.rows[1] = tall
        local found = table.concat(ctx.Controls(seed, lists.controls, ns.UI.Layout), "; ")
        ok(found:find("rows[] at 764x30", 1, true), "seeded: a Today row off HEADER_H is flagged: " .. found)
        end
        local rows = fx.today.view.rows
        ok(#rows == 4 and fx.today.view.headers[2], run.name .. ": the walk reaches both groups")
        Walk(fx, lists, run, "", ns.UI.Layout, Check)
        fx.rep.lines = {}
        ns.Hub.Refresh(); fx.env.RunTimers()
        Walk(fx, lists, run, "ready empty: ", ns.UI.Layout, Check)
        fx.Done()
        local empty = Build({ atlases = run.atlases, skinned = run.skinned, empty = true, probe = false })
        ok(empty.today.empty:IsShown(), run.name .. ": the empty state shows")
        Walk(empty, lists, run, "empty: ", ns.UI.Layout, Check)
        empty.Done()
    end
    for _, name in ipairs({ "controls", "highlights", "alphas", "blanks", "meaning" }) do
        Report(lists[name].Unused(), "stale Today " .. name .. " allowlist entries")
    end
end

function G.Tooltips(ctx)
    setfenv(assert(loadfile(".tools/tests/route_page_guards.lua")), getfenv(1))().Tooltips(ctx)
    setfenv(assert(loadfile(".tools/tests/writs_page_guards.lua")), getfenv(1))().Tooltips(ctx)
    local W, Hover = ctx.W, ctx.Hover
    local plain = W.Allow(HUB.Join(HUB.plain, { { "rows[]", "Today row text cut, shown in full" } }))
    local item, titleOnly = W.Allow({}), W.Allow({})
    for _, page in ipairs({ "today", "helpers" }) do
        for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true } }) do
            local fx = Build(run)
            if page == "helpers" then fx.OpenHelpers() end
            local UI = fx.ns.UI
            local function Pass(what)
                local bad, seen = Hover(fx.hub, fx.env.Fire, UI, plain, item, titleOnly)
                ok(seen >= (page == "today" and 3 or 9), page .. ", " .. run.name .. ": " .. what .. " tooltips were shown: " .. seen)
                ok(#bad == 0, page .. ", " .. run.name .. ": " .. what .. " tooltip shapes: " .. table.concat(bad, "; "))
            end
            if page == "helpers" and run.name == "plain" then
                local seed = CreateFrame("Frame", nil, UIParent)
                local row = CreateFrame("Frame", nil, seed)
                seed.rows = { row }
                row:SetScript("OnEnter", function(self) UI.ShowLinesTooltip(self, { { left = "Feature", gold = true } }) end)
                row:SetScript("OnLeave", function() end)
                local found = table.concat((Hover(seed, fx.env.Fire, UI, W.Allow({}), W.Allow({}), W.Allow({}))), "; ")
                ok(found:find("data tooltip has no white line on rows[]", 1, true), "seeded: a Helpers row tooltip with a title only is flagged: " .. found)
            end
            Pass("rows")
            local isCut = UI.IsCut
            UI.IsCut = function() return true end
            Pass("cut text")
            UI.IsCut = isCut
            fx.Done()
        end
    end
    ok(#plain.Unused() == 0, "stale Hub page tooltip allowlist entries: " .. table.concat(plain.Unused(), ", "))
end

local function HelpersLayout(ctx)
    local W, Rhythm, Point = ctx.W, ctx.Rhythm, ctx.Point
    local L = ns.UI.Layout
    local fx = Build({})
    fx.OpenHelpers()
    local page = fx.helpers
    local bad, n = Rhythm(page.area.content, L)
    ok(n >= 4, "helpers: has lines to check: " .. n)
    ok(#bad == 0, "helpers: vertical rhythm: " .. table.concat(bad, "; "))
    local head, rule = Point(page.head, "TOPLEFT"), page.rule
    eq(head[4], L.PAD, "helpers: the header at PAD"); eq(head[5], -L.PAD)
    eq(rule:GetHeight(), 1, "helpers: a 1 px rule")
    eq(Point(page.area, "TOPLEFT")[2], rule, "helpers: the list starts at the rule"); eq(Point(page.area, "TOPLEFT")[5], -L.ROW_GAP)
    eq(Point(page.area, "BOTTOMRIGHT")[5], L.BOTTOM, "helpers: the list bottom at BOTTOM")
    eq(Point(page.area, "BOTTOMRIGHT")[4], -L.PAD, "helpers: the list right edge at PAD")
    local headers = 0
    W.Each(page, function(o)
        if W.Kind(o) == "zoneHeader" then
            headers = headers + 1
            eq(o.height, L.HEADER_H, "helpers: header height")
            eq(Point(o.label, "LEFT")[4], L.LABEL_X, "helpers: header label at LABEL_X")
        end
    end)
    ok(headers >= 1, "helpers: headers checked")
    local first = page.view.rows[1]
    local right = Point(first.gear, "RIGHT")
    eq(right[4], -L.LABEL_X, "helpers: the gear slot at LABEL_X from the right edge")
    eq(Point(first.openButton, "RIGHT")[4], -(L.LABEL_X + 20 + L.ROW_GAP), "helpers: Open a ROW_GAP left of the gear")
    eq(Point(first.startButton, "RIGHT")[4], -(L.LABEL_X + 20 + L.ROW_GAP + 64 + L.ROW_GAP), "helpers: Start a ROW_GAP left of Open")
    fx.Done()
end

function G.Layout(ctx)
    HelpersLayout(ctx)
    setfenv(assert(loadfile(".tools/tests/route_page_guards.lua")), getfenv(1))().Layout(ctx)
    setfenv(assert(loadfile(".tools/tests/writs_page_guards.lua")), getfenv(1))().Layout(ctx)
    local W, Rhythm, Point = ctx.W, ctx.Rhythm, ctx.Point
    local L = ns.UI.Layout
    for _, run in ipairs({ { name = "full" }, { name = "ready empty" } }) do
        local fx = Build({})
        if run.name == "ready empty" then
            fx.rep.lines = {}
            ns.Hub.Refresh(); fx.env.RunTimers()
        end
        local content = fx.today.area.content
        local bad, n = Rhythm(content, L)
        ok(n >= 3, "today, " .. run.name .. ": has lines to check: " .. n)
        ok(#bad == 0, "today, " .. run.name .. ": vertical rhythm: " .. table.concat(bad, "; "))
        local area, head, rule = Point(fx.today.area, "TOPLEFT"), Point(fx.today.head, "TOPLEFT"), fx.today.rule
        eq(head[4], L.PAD, "today: the header at PAD"); eq(head[5], -L.PAD)
        eq(rule:GetHeight(), 1, "today: a 1 px rule")
        eq(area[2], rule, "today: the list starts at the rule"); eq(area[5], -L.ROW_GAP)
        eq(Point(fx.today.area, "BOTTOMRIGHT")[5], L.BOTTOM, "today: the list bottom at BOTTOM")
        eq(Point(fx.today.area, "BOTTOMRIGHT")[4], -L.PAD, "today: the list right edge at PAD")
        W.Each(fx.today, function(o)
            if W.Kind(o) == "zoneHeader" then
                eq(o.height, L.HEADER_H, "today: header height")
                eq(Point(o.label, "LEFT")[4], L.LABEL_X, "today: header label at LABEL_X")
            end
        end)
        fx.Done()
    end
end

return G
