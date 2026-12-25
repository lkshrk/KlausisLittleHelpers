-- Runs in the calling test's environment (setfenv): ok, eq and CreateFrame are that file's.
local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

local RUNS = { { name = "all atlases", atlases = "all" }, { name = "no atlases", atlases = "none" }, { name = "skinned", skinned = true } }
local G = {}

local function Lists(W)
    return {
        controls = W.Allow(HUB.Join({ { "close", "sidecar close button" }, { "settings", "title-bar settings gear" } }, {
            { "optionRow", "plan option row, Layout.HEADER_H" },
            { "zoneHeader", "plan group header, Layout.HEADER_H" },
            { "targetHost", "the amount field's 22 px raw host (a skinned button holding a plain edit box)" },
            { "standingArrow", "the standing dropdown arrow inside the amount field" },
            { "statusHit", "the standing line's click area: a raw button over the status text" },
        })),
        highlights = W.Allow({}),
        alphas = W.Allow({ { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9): title bar and the amount field" } }),
        blanks = W.Allow({}),
        meaning = W.Allow({}),
    }
end

local function Point(o, name)
    for _, p in ipairs(o.points or {}) do
        if p[1] == name then return p end
    end
end

local STATES = {
    { "idle: ", function() end },
    { "adding up: ", function(fx) fx.Search("600") end },
    { "options: ", function(fx) fx.Complete() end },
    { "picked: ", function(fx) fx.Pick(1) end },
    { "a group folded: ", function(fx) fx.env.Fire(fx.win.headers[1], "OnClick") end },
    { "offline: ", function(fx) fx.P.OnAHClosed() end },
}

function G.Design(ctx)
    local W, Walk, Report, L = ctx.W, ctx.Walk, ctx.Report, ns.UI.Layout
    local lists = Lists(W)
    for _, run in ipairs(RUNS) do
        local fx = Build({ atlases = run.atlases, skinned = run.skinned, reputation = true })
        local function Check(list, what) Report(list, "writs page, " .. run.name .. ": " .. what) end
        if run == RUNS[1] then
            local seed = CreateFrame("Frame", nil, UIParent)
            local tall = fx.ns.WritPage.UI.OptionRow(seed, 360)
            tall:SetHeight(30)
            local found = table.concat(ctx.Controls(seed, lists.controls, L), "; ")
            ok(found:find("optionRow at 360x30", 1, true), "seeded: a 30 px option row is flagged: " .. found)
            found = table.concat(ctx.Controls(fx.win, W.Allow({}), L), "; ")
            ok(found:find("unlisted control", 1, true) or found:find("targetHost at", 1, true), "seeded: an unlisted amount host is flagged: " .. found)
        end
        for _, state in ipairs(STATES) do
            state[2](fx)
            Walk(fx, lists, run, state[1], L, Check)
        end
        fx.Done()
        local quests = Build({ atlases = run.atlases, skinned = run.skinned, reputation = true, quests = true })
        quests.Search("8000")
        quests.Complete()
        quests.Pick(1)
        ok(#quests.win.side.area.pools.quest.all >= 3, run.name .. ": the camp quests show as rows in the plan pane")
        Walk(quests, lists, run, "camp quests: ", L, Check)
        quests.Done()
        local none = Build({ atlases = run.atlases, skinned = run.skinned, usable = false })
        ok(none.win.empty:IsShown(), run.name .. ": the empty state shows")
        Walk(none, lists, run, "no API: ", L, Check)
        none.Done()
    end
    for _, key in ipairs({ "controls", "highlights", "alphas", "blanks", "meaning" }) do
        Report(lists[key].Unused(), "stale Writs page " .. key .. " allowlist entries")
    end
end

function G.Tooltips(ctx)
    local W, Hover = ctx.W, ctx.Hover
    local plain = W.Allow(HUB.Join({
        { "statusHit", "overflow: a cut standing line shown in full" },
    }))
    local item, titleOnly = W.Allow({ { "lineRow", "the game's item tooltip for a writ, crate or receipt line, with its note added, and the game's quest tooltip for a camp quest line" } }), W.Allow({})
    for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true } }) do
        local fx = Build({ skinned = run.skinned })
        local UI = fx.ns.UI
        if run.name == "plain" then
            local seed = CreateFrame("Frame", nil, UIParent)
            local row = fx.ns.WritPage.UI.OptionRow(seed, 360)
            row:Set({ text = "A", data = 1, tooltipLines = { { left = "No gold title" } } })
            seed.optionRows = { row }
            local found = table.concat((Hover(seed, fx.env.Fire, UI, W.Allow({}), W.Allow({}), W.Allow({}))), "; ")
            ok(found:find("no gold title on optionRow", 1, true), "seeded: an option tooltip without a gold title is flagged: " .. found)
        end
        local function Pass(what, least)
            local bad, seen = Hover(fx.hub, fx.env.Fire, UI, plain, item, titleOnly)
            ok(seen >= least, "writs page, " .. run.name .. ": " .. what .. " tooltips were shown: " .. seen)
            ok(#bad == 0, "writs page, " .. run.name .. ": " .. what .. " tooltip shapes: " .. table.concat(bad, "; "))
        end
        local isCut = UI.IsCut
        local function Cut(on) UI.IsCut = on and function() return true end or isCut end
        Pass("idle", 2)
        fx.Search("1100")
        Cut(true)
        Pass("adding up, cut text", 3)
        Cut(false)
        fx.Complete()
        Pass("options", 8)
        fx.Pick(1)
        Pass("picked", 11)
        Cut(true)
        Pass("picked, cut text", 12)
        Cut(false)
        fx.P.OnAHClosed()
        Pass("offline", 12)
        fx.Done()
        local quests = Build({ skinned = run.skinned, quests = true })
        quests.Search("8000")
        quests.Complete()
        quests.Pick(1)
        local questBad, questSeen = Hover(quests.hub, quests.env.Fire, quests.ns.UI, plain, item, titleOnly)
        ok(questSeen >= 15 and #questBad == 0, "writs page, " .. run.name .. ": camp quest tooltip shapes (" .. questSeen .. "): " .. table.concat(questBad, "; "))
        quests.Done()
        local none = Build({ skinned = run.skinned, usable = false })
        local bad = Hover(none.hub, none.env.Fire, none.ns.UI, plain, item, titleOnly)
        ok(#bad == 0, "writs page, " .. run.name .. ": no API tooltip shapes: " .. table.concat(bad, "; "))
        none.Done()
    end
    do
        local fx = Build({ reputation = true })
        local UI = fx.ns.UI
        local isCut = UI.IsCut
        for _, cut in ipairs({ false, true }) do
            UI.IsCut = cut and function() return true end or isCut
            local bad, seen = Hover(fx.hub, fx.env.Fire, UI, plain, item, titleOnly)
            ok(seen >= 3 and #bad == 0, "writs page, linked status line, cut " .. tostring(cut) .. ": tooltip shapes: " .. table.concat(bad, "; "))
        end
        UI.IsCut = isCut
        fx.win.controls.statusHit:SetScript("OnEnter", function(self)
            UI.ShowLinesTooltip(self, { { left = "Open in Reputation" }, { left = "Alliance Camp", grey = true } })
        end)
        local found = table.concat((Hover(fx.hub, fx.env.Fire, UI, W.Allow({}), W.Allow({}), W.Allow({}))), "; ")
        ok(found:find("statusHit", 1, true), "seeded: an ungolded status link title is flagged: " .. found)
        fx.Done()
    end
    ok(#plain.Unused() == 0, "stale Writs page plain tooltip allowlist entries: " .. table.concat(plain.Unused(), ", "))
    ok(#item.Unused() == 0, "stale Writs page item tooltip allowlist entries: " .. table.concat(item.Unused(), ", "))
end

local function Problems(page, L, Rhythm)
    local bad = {}
    local function At(o, point, rel, relPoint, x, y, what)
        local p = Point(o, point)
        if not p or p[2] ~= rel or (relPoint and p[3] ~= relPoint) or p[4] ~= x or p[5] ~= y then bad[#bad + 1] = what end
    end
    local WL = ns.WritPage.UI.Layout
    At(page.controls, "TOPLEFT", page, "TOPLEFT", L.PAD, -L.PAD, "controls off PAD")
    if page.controls:GetWidth() ~= 800 - 2 * L.PAD then bad[#bad + 1] = "controls width " .. tostring(page.controls:GetWidth()) end
    if page.rule:GetHeight() ~= 1 then bad[#bad + 1] = "rule not 1 px" end
    At(page.rule, "TOPLEFT", page.controls, "BOTTOMLEFT", 0, -L.ROW_GAP, "rule under the controls")
    At(page.left, "TOPLEFT", page.rule, "BOTTOMLEFT", 0, -L.ROW_GAP, "left top")
    At(page.left, "BOTTOMLEFT", page, "BOTTOMLEFT", L.PAD, L.BOTTOM, "left bottom")
    if page.left:GetWidth() ~= WL.COLUMN_W then bad[#bad + 1] = "left width " .. tostring(page.left:GetWidth()) end
    At(page.side, "TOPRIGHT", page.rule, "BOTTOMRIGHT", 0, -L.ROW_GAP, "side top")
    if page.side:GetWidth() ~= WL.COLUMN_W then bad[#bad + 1] = "side width " .. tostring(page.side:GetWidth()) end
    if page.left:GetWidth() + WL.COLUMN_GAP + page.side:GetWidth() ~= 800 - 2 * L.PAD then bad[#bad + 1] = "columns do not fill the page" end
    local sideH = 470 - (L.PAD + page.controls:GetHeight() + L.ROW_GAP + 1 + L.ROW_GAP + L.BOTTOM)
    if page.side:GetHeight() ~= sideH then bad[#bad + 1] = "side height " .. tostring(page.side:GetHeight()) end
    At(page.side.reset, "BOTTOMLEFT", page.side, "BOTTOMLEFT", L.LABEL_X, L.ROW_GAP, "Reset in the footer")
    At(page.side.create, "BOTTOMRIGHT", page.side, "BOTTOMRIGHT", -L.LABEL_X, L.ROW_GAP, "Create at the right edge")
    At(page.list, "BOTTOMLEFT", page.left, "BOTTOMLEFT", L.LABEL_X, 0, "list bottom")
    At(page.list, "TOPLEFT", page.left, "TOPLEFT", L.LABEL_X, -L.HEADER_H, "list top")
    local rows, n = Rhythm(page.list.content, L)
    for _, b in ipairs(rows) do bad[#bad + 1] = "rows: " .. b end
    local rightX
    for _, row in ipairs(page.options) do
        if row:GetHeight() ~= L.HEADER_H then bad[#bad + 1] = "option row at " .. row:GetHeight() end
        local x = Point(row.right, "RIGHT") and Point(row.right, "RIGHT")[4]
        rightX = rightX or x
        if x ~= rightX then bad[#bad + 1] = "option money off its column" end
    end
    rightX = nil
    for _, row in ipairs(page.lines) do
        local x = Point(row.right, "TOPRIGHT") and Point(row.right, "TOPRIGHT")[4]
        rightX = rightX or x
        if x ~= rightX then bad[#bad + 1] = "line money off its column" end
    end
    for _, h in ipairs(page.headers) do
        if h:GetHeight() ~= L.HEADER_H then bad[#bad + 1] = "header at " .. h:GetHeight() end
        At(h.label, "LEFT", h, "LEFT", L.LABEL_X, 0, "header label off LABEL_X")
    end
    return bad, n
end

function G.Layout(ctx)
    local Rhythm, L = ctx.Rhythm, ns.UI.Layout
    local fx = Build({ atlases = "all", reputation = true })
    for _, state in ipairs(STATES) do
        state[2](fx)
        local bad, n = Problems(fx.win, L, Rhythm)
        ok(#bad == 0, "writs page, " .. state[1] .. "layout: " .. table.concat(bad, "; "))
        if state[1] == "picked: " then
            ok(n >= 4 and #fx.win.headers >= 2, "writs page: the picked list has groups and lines: " .. n)
            fx.win.rule:SetHeight(2)
            fx.win.headers[2]:SetPoint("TOPLEFT", fx.win.list.content, "TOPLEFT", 0, -1)
            fx.win.side:SetWidth(300)
            local found = table.concat((Problems(fx.win, L, Rhythm)), "; ")
            ok(found:find("rule not 1 px", 1, true) and found:find("rows:", 1, true) and found:find("side width 300", 1, true),
                "seeded: a thick rule, a header off the rhythm and a narrow pane are flagged: " .. found)
            fx.win.rule:SetHeight(1)
            fx.win.side:SetWidth(378)
            fx.Pick(1)
        end
    end
    fx.Done()
    local none = Build({ usable = false })
    local c = Point(none.win.empty, "CENTER")
    ok(none.win.empty:IsShown() and c and c[2] == none.win, "writs page: the empty state is centred on the page")
    none.Done()
end

return G
