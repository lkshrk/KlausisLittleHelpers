-- Runs in the calling test's environment (setfenv): ok, eq and CreateFrame are that file's.
local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
local Build = setfenv(assert(loadfile(".tools/tests/route_page_fixture.lua")), getfenv(1))()

local RUNS = { { name = "all atlases", atlases = "all" }, { name = "no atlases", atlases = "none" }, { name = "skinned", skinned = true } }
local G = {}

local function Lists(W)
    return {
        controls = W.Allow(HUB.Join(HUB.controls, {
            { "routeRow", "stop row, 36 px" },
            { "zoneHeader", "Add to this route header, Layout.HEADER_H" },
        })),
        highlights = W.Allow({}),
        alphas = W.Allow({ { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9): title bar" } }),
        blanks = W.Allow({}),
        meaning = W.Allow({ { "done:iconButton.icon", "the source switch's check: an on/off mark, drawn with the same file as the done check when no atlas exists" } }),
    }
end

local function Point(o, name)
    for _, p in ipairs(o.points or {}) do
        if p[1] == name then return p end
    end
end

local function Problems(page, L, Rhythm)
    local bad = {}
    local function At(o, point, rel, x, y, what)
        local p = Point(o, point)
        if not p or p[2] ~= rel or p[4] ~= x or p[5] ~= y then bad[#bad + 1] = what end
    end
    local list, side = page.list, page.side
    At(page.head, "TOPLEFT", page, L.PAD, -L.PAD, "header off PAD")
    if page.rule:GetHeight() ~= 1 then bad[#bad + 1] = "rule not 1 px" end
    At(list, "TOPLEFT", page.rule, 0, -L.ROW_GAP, "list top")
    At(list, "BOTTOMLEFT", page, L.PAD, L.BOTTOM, "list bottom")
    if list:GetWidth() ~= 800 - 3 * L.PAD - 300 then bad[#bad + 1] = "list width " .. tostring(list:GetWidth()) end
    At(side, "TOPRIGHT", page.rule, 0, -L.ROW_GAP, "side top")
    At(side, "BOTTOMRIGHT", page, -L.PAD, L.BOTTOM, "side bottom")
    if side:GetWidth() ~= 300 then bad[#bad + 1] = "side width " .. tostring(side:GetWidth()) end
    At(page.sideList, "TOPLEFT", side, 0, -(L.HEADER_H + L.ROW_GAP), "side list under its header")
    if page.sideHeader:GetHeight() ~= L.HEADER_H then bad[#bad + 1] = "side header height" end
    At(page.stop, "RIGHT", page.head, 0, 0, "Stop at the header's right edge")
    At(page.refresh, "RIGHT", page.stop, -L.ROW_GAP, 0, "Refresh a ROW_GAP left of Stop")
    for i, line in ipairs(page.lines) do
        if line:IsShown() then
            if line:GetHeight() ~= L.HEADER_H then bad[#bad + 1] = "line " .. i .. " at " .. line:GetHeight() end
            At(line, "TOPLEFT", page.sideList.content, 0, -((i - 1) * (L.HEADER_H + L.ROW_GAP)), "line " .. i .. " off the rhythm")
            At(line.add, "RIGHT", line, -L.LABEL_X, 0, "line " .. i .. " Add off LABEL_X")
            At(line.check, "LEFT", line, L.LABEL_X, 0, "line " .. i .. " check off LABEL_X")
        end
    end
    if page.list:IsShown() then
        local rows, n = Rhythm(list.content, L)
        for _, b in ipairs(rows) do bad[#bad + 1] = "rows: " .. b end
        if n ~= #page.view.rows then bad[#bad + 1] = "rows not on one rhythm: " .. n end
        for i, row in ipairs(page.view.rows) do
            if row:GetHeight() ~= 36 then bad[#bad + 1] = "row " .. i .. " at " .. row:GetHeight() end
        end
    end
    return bad
end

function G.Design(ctx)
    local W, Walk, Report, L = ctx.W, ctx.Walk, ctx.Report, ns.UI.Layout
    local lists = Lists(W)
    for _, run in ipairs(RUNS) do
        local opts = { atlases = run.atlases, skinned = run.skinned, legs = 3 }
        local fx = Build(opts)
        local function Check(list, what) Report(list, "route page, " .. run.name .. ": " .. what) end
        if run == RUNS[1] then
            local seed = CreateFrame("Frame", nil, UIParent)
            local tall = fx.ns.RouteStopRow(seed, {})
            tall:SetHeight(30)
            local found = table.concat(ctx.Controls(seed, lists.controls, L), "; ")
            ok(found:find("routeRow at", 1, true), "seeded: a 30 px stop row is flagged: " .. found)
        end
        ok(#fx.page.view.rows == 3 and #fx.page.lines == 6, run.name .. ": the walk reaches the rows and every source line")
        Walk(fx, lists, run, "", L, Check)
        fx.ns.RouteMix.SetEnabled("writs", false)
        fx.counts.repgivers = 2
        fx.ns.RoutePage.Update()
        Walk(fx, lists, run, "a source off: ", L, Check)
        fx.SetLegs(0)
        fx.ns.RoutePage.Update()
        ok(fx.page.empty:IsShown(), run.name .. ": the empty state shows")
        Walk(fx, lists, run, "no route: ", L, Check)
        fx.Done()
    end
    for _, key in ipairs({ "controls", "highlights", "alphas", "blanks", "meaning" }) do
        Report(lists[key].Unused(), "stale Route page " .. key .. " allowlist entries")
    end
end

function G.Tooltips(ctx)
    local W, Hover = ctx.W, ctx.Hover
    local plain = W.Allow(HUB.Join(HUB.plain, { { "titleHit", "overflow: a cut source title shown in full" } }))
    local item, titleOnly = W.Allow({}), W.Allow({})
    for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true } }) do
        local fx = Build({ skinned = run.skinned, legs = 3 })
        local UI = fx.ns.UI
        if run.name == "plain" then
            local seed = CreateFrame("Frame", nil, UIParent)
            local hit = CreateFrame("Frame", nil, seed)
            seed.countHit = hit
            hit:SetScript("OnEnter", function(self) UI.ShowLinesTooltip(self, { { left = "Rep hand-ins", gold = true }, { left = "Not loaded yet.", grey = true } }) end)
            local found = table.concat((Hover(seed, fx.env.Fire, UI, W.Allow({}), W.Allow({}), W.Allow({}))), "; ")
            ok(found:find("data tooltip has no white line on countHit", 1, true), "seeded: a count tooltip with only grey lines is flagged: " .. found)
        end
        local function Pass(what)
            local bad, seen = Hover(fx.hub, fx.env.Fire, UI, plain, item, titleOnly)
            ok(seen >= 20, "route page, " .. run.name .. ": " .. what .. " tooltips were shown: " .. seen)
            ok(#bad == 0, "route page, " .. run.name .. ": " .. what .. " tooltip shapes: " .. table.concat(bad, "; "))
        end
        Pass("rows and sources")
        fx.ns.RouteMix.SetEnabled("quests", false)
        fx.ns.RoutePage.Update()
        Pass("a source off")
        fx.SetLegs(0)
        fx.ns.RoutePage.Update()
        Pass("no route")
        local isCut = UI.IsCut
        UI.IsCut = function() return true end
        Pass("cut text")
        UI.IsCut = isCut
        fx.Done()
    end
    ok(#plain.Unused() == 0, "stale Route page tooltip allowlist entries: " .. table.concat(plain.Unused(), ", "))
end

function G.Layout(ctx)
    local Rhythm, L = ctx.Rhythm, ns.UI.Layout
    for _, run in ipairs({ { name = "route", legs = 3 }, { name = "no route" } }) do
        local fx = Build({ legs = run.legs })
        local bad = Problems(fx.page, L, Rhythm)
        ok(#bad == 0, "route page, " .. run.name .. ": layout: " .. table.concat(bad, "; "))
        if run.legs then
            local list = fx.page.list
            list:SetPoint("TOPLEFT", fx.page.rule, "BOTTOMLEFT", 0, -9)
            fx.page.lines[2]:SetHeight(30)
            fx.page.view.rows[2]:SetHeight(30)
            local found = table.concat(Problems(fx.page, L, Rhythm), "; ")
            ok(found:find("list top", 1, true) and found:find("line 2 at 30", 1, true) and found:find("row 2 at 30", 1, true),
                "seeded: a list off the rule, a 30 px source line and a 30 px row are flagged: " .. found)
            eq(#fx.page.view.rows, 3, "route page: the seeded run has its rows")
        else
            ok(fx.page.empty:IsShown(), "route page: the empty state shows")
            local c = Point(fx.page.empty, "CENTER")
            ok(c and c[2] == fx.page.list, "route page: the empty state is centred on the list")
        end
        fx.Done()
    end
end

return G
