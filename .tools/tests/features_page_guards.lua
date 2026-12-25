-- Runs in the calling test's environment (setfenv): ok, eq and the fixtures' globals are that file's.
local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
local Build = setfenv(assert(loadfile(".tools/tests/features_page_fixture.lua")), getfenv(1))()
local GRID = assert(loadfile(".tools/tests/hub_grid.lua"))()
local Checks = assert(loadfile(".tools/tests/layout_panel_checks.lua"))()
local Hidden = setfenv(assert(loadfile(".tools/tests/today_page_guards.lua")), getfenv(1))().Hidden

local G = {}
local STATES = { "typical", "full", "done", "missing" }

function G.Design(ctx)
    local W = ctx.W
    local lists = {
        controls = W.Allow(HUB.Join(HUB.controls, { { "twoLineRow", "Features rows, 36 px" } })),
        highlights = W.Allow({}), blanks = W.Allow({}), meaning = W.Allow({}),
        alphas = W.Allow({ { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9): title bar" } }),
    }
    for _, run in ipairs({ { name = "all", atlases = "all" }, { name = "none", atlases = "none" }, { name = "skinned", skinned = true } }) do
        for i, state in ipairs(STATES) do
            local fx = Build({ atlases = run.atlases, skinned = run.skinned, state = state, isNew = "Boss" })
            local L = fx.ns.UI.Layout
            local row = fx.page.byName.ready.rows[1]
            if run.name == "all" and i == 1 then
                row:SetHeight(30)
                local found = table.concat(ctx.Controls(fx.page, W.Allow({ { "twoLineRow", "seed" } }), L), "; ")
                ok(found:find("x30", 1, true), "seeded: a 30 px Features row is flagged: " .. found)
                row:SetHeight(36)
            end
            local restore = Hidden(fx.hub)
            ctx.Walk(fx, lists, run, "", L, function(list, label)
                ctx.Report(list, "features, " .. run.name .. ", " .. state .. ": " .. label)
            end)
            restore()
            fx.Done()
        end
    end
    for name, list in pairs(lists) do ctx.Report(list.Unused(), "stale Features " .. name .. " allowlist entries") end
end

function G.Tooltips(ctx)
    local W = ctx.W
    for _, state in ipairs(STATES) do
        local fx = Build({ state = state })
        local bad, seen = ctx.Hover(fx.page, fx.env.Fire, fx.ns.UI, W.Allow(HUB.plain), W.Allow({}), W.Allow({}))
        ok(seen >= 6, "features, " .. state .. ": tooltips were shown: " .. seen)
        ok(#bad == 0, "features, " .. state .. ": tooltip shapes: " .. table.concat(bad, "; "))
        fx.Done()
    end
end

function G.Layout(ctx)
    local W = ctx.W
    for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true }, { name = "real widths", realWidths = true } }) do
        for i, state in ipairs(STATES) do
            local fx = Build({ skinned = run.skinned, realWidths = run.realWidths, state = state, isNew = "Boss" })
            local UI, page = fx.ns.UI, fx.page
            local what = "features, " .. run.name .. ", " .. state
            local function Judge() return table.concat(GRID.Judge("features", page, UI, nil, W.Allow({})), "; ") end
            if run.name == "plain" and i == 1 then
                local p = page.byName.ready.rows[3].points[1]
                p[5] = p[5] - 2
                ok(Judge():find("ready", 1, true), "seeded: a Features row 2 px down is flagged: " .. Judge())
                p[5] = p[5] + 2
            end
            eq(Judge(), "", what .. ": the grid guard")
            for _, panel in ipairs(page.panels) do
                local bad = Checks.PanelProblems(panel, ctx, UI.Layout, UI)
                ok(#bad == 0, what .. ", " .. panel.gridName .. ": " .. table.concat(bad, "; "))
                for _, row in ipairs(panel.rows) do
                    ok(not UI.IsCut(row.detail) and not UI.IsCut(row.title), what .. ": row text fits: " .. tostring(row.title:GetText()))
                end
            end
            fx.Done()
        end
    end
end

return G
