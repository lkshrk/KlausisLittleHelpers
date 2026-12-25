-- Runs in the calling test's environment (setfenv): ok, eq and the fixtures' globals are that file's.
local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
local Build = setfenv(assert(loadfile(".tools/tests/bossnotes_page_fixture.lua")), getfenv(1))()
local GRID = assert(loadfile(".tools/tests/hub_grid.lua"))()
local Checks = assert(loadfile(".tools/tests/layout_panel_checks.lua"))()
local Hidden = setfenv(assert(loadfile(".tools/tests/today_page_guards.lua")), getfenv(1))().Hidden

local STATES = { "typical", "empty", "single", "preview" }
local G = { STATES = STATES }

local function Lists(W)
    return {
        controls = W.Allow(HUB.Join(HUB.controls, {
            { "textArea", "the note's text box: a click beside the text focuses it" } })),
        highlights = W.Allow({}),
        alphas = W.Allow({ { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9): title bar" } }),
        blanks = W.Allow({}),
        meaning = W.Allow({}),
    }
end

function G.Design(ctx)
    local W, Walk, Report, Controls = ctx.W, ctx.Walk, ctx.Report, ctx.Controls
    local lists = Lists(W)
    local fx = Build({ atlases = "all" })
    local function Found() return table.concat(Controls(fx.page, Lists(W).controls, fx.ns.UI.Layout), "; ") end
    eq(Found(), "", "the unseeded page has no control finding")
    local text = fx.page.text
    local h = text:GetHeight()
    text:SetHeight(h - 10)
    ok(Found():find("textArea at", 1, true), "seeded: a text box that does not fill its panel is flagged: " .. Found())
    text:SetHeight(h)
    fx.Done()
    for _, run in ipairs({ { name = "all atlases", atlases = "all" }, { name = "no atlases", atlases = "none" }, { name = "skinned", skinned = true } }) do
        local f = Build(run)
        for _, state in ipairs(STATES) do
            f.SetState(state)
            local restore = Hidden(f.hub)
            Walk(f, lists, run, "", f.ns.UI.Layout, function(list, label) Report(list, "bossnotes, " .. run.name .. ", " .. state .. ": " .. label) end)
            restore()
        end
        f.Done()
    end
    for _, key in ipairs({ "controls", "highlights", "alphas", "blanks", "meaning" }) do
        Report(lists[key].Unused(), "stale Boss Notes " .. key .. " allowlist entries")
    end
end

function G.Tooltips(ctx)
    local W, Hover = ctx.W, ctx.Hover
    local plain = W.Allow(HUB.Join(HUB.plain, { { "summaryHit", "cut band text, shown in full" } }))
    local item, titleOnly = W.Allow({}), W.Allow({})
    for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true } }) do
        local fx = Build(run)
        local UI = fx.ns.UI
        for _, state in ipairs(STATES) do
            fx.SetState(state)
            local function Pass(label, want)
                local what = "bossnotes, " .. run.name .. ", " .. state .. ", " .. label
                local bad = Hover(fx.hub, fx.env.Fire, UI, plain, item, titleOnly)
                ok(#bad == 0, what .. ": tooltip shapes: " .. table.concat(bad, "; "))
                local _, seen = Hover(fx.page, fx.env.Fire, UI, plain, item, titleOnly)
                eq(seen, want, what .. ": tooltips shown")
            end
            local isCut, tools = UI.IsCut, 10 + (state == "preview" and 2 or 1)
            UI.IsCut = function() return false end
            Pass("text that fits", 2 + tools)
            UI.IsCut = function() return true end
            Pass("cut text", 3 + tools)
            UI.IsCut = isCut
        end
        fx.Done()
    end
    local seed = Build({})
    seed.page.text:SetScript("OnEnter", function(self) seed.ns.UI.ShowTooltip(self, "Bandalar") end)
    local bad = table.concat((Hover(seed.page, seed.env.Fire, seed.ns.UI, W.Allow({}), item, titleOnly)), "; ")
    ok(bad:find("plain tooltip on textArea", 1, true), "seeded: a plain text box tooltip is flagged: " .. bad)
    seed.Done()
    ok(#plain.Unused() == 0, "stale Boss Notes tooltip allowlist entries: " .. table.concat(plain.Unused(), ", "))
end

local function BandOf(fx, ctx)
    local page = fx.page
    page.cells, page.panels = {}, { page.note, { BodyWidth = function() return page.note:GetWidth() end } }
    local bad = Checks.BandProblems(page, ctx, fx.ns.UI.Layout, fx.ns.UI)
    page.cells, page.panels = nil, nil
    return bad
end

local function Seeds(fx, ctx)
    local UI, page = fx.ns.UI, fx.page
    local function Judge() return table.concat(GRID.Judge("bossnotes", page, UI, nil, ctx.W.Allow({})), "; ") end
    local slot = page.note.points[1]
    slot[5] = slot[5] - 1
    ok(Judge():find(" at", 1, true), "seeded: the note area 1 px down is flagged: " .. Judge())
    slot[5] = slot[5] + 1
    local h = page.text:GetHeight()
    page.text:SetHeight(h + 10)
    ok(Judge():find("last row ends", 1, true), "seeded: a text box taller than its place is flagged: " .. Judge())
    page.text:SetHeight(h)
    local band = page.band.points[1]
    band[4] = band[4] + 2
    ok(#BandOf(fx, ctx) > 0, "seeded: a band 2 px to the right is flagged")
    band[4] = band[4] - 2
    eq(Judge(), "", "the page passes after the seeds")
end

function G.Layout(ctx)
    local rhythm = ctx.W.Allow({})
    local seed = Build({})
    Seeds(seed, ctx)
    seed.Done()
    for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true } }) do
        local fx = Build(run)
        for _, state in ipairs(STATES) do
            fx.SetState(state)
            local UI, page = fx.ns.UI, fx.page
            local what = "bossnotes, " .. run.name .. ", " .. state
            eq(table.concat(GRID.Judge("bossnotes", page, UI, nil, rhythm), "; "), "", what .. ": the grid guard")
            eq(page.band.raid:GetWidth(), page.band.boss:GetWidth(), what .. ": the dropdowns are equally wide")
            eq(table.concat(BandOf(fx, ctx), "; "), "", what .. ": band")
            eq(page.text:GetWidth(), page.note:GetWidth(), what .. ": the text box takes the whole width")
            eq(page.text:GetHeight(), page.note:GetHeight(), what .. ": and the whole height")
            local x, y, w, h = GRID.Rect(page.text, page)
            local _, ay, _, ah = GRID.Rect(page.text.area, page)
            local gx, gy, gw, gh = GRID.Rect(page.insert, page)
            local px, py, pw, ph = GRID.Rect(page.preview, page)
            eq(gx - x, 8, what .. ": the icons start with the text"); eq(x + w - px - pw, 8, what .. ": and end as far from the edge")
            eq(y + h - gy - gh, 8, what .. ": the icons sit inside the box"); eq(py, gy, what .. ": all on one line"); eq(ph, gh)
            eq(gy - ay - ah, 8, what .. ": the text ends above them")
            ok(gx + gw < (GRID.Rect(page.reset, page)), what .. ": both groups keep apart")
        end
        fx.Done()
    end
    ok(#rhythm.Unused() == 0, "stale Boss Notes rhythm entries: " .. table.concat(rhythm.Unused(), ", "))
end

return G
