-- Runs in the calling test's environment (setfenv): ok, eq and the fixtures' globals are that file's.
local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
local Build = setfenv(assert(loadfile(".tools/tests/today_page_fixture.lua")), getfenv(1))()
local GRID = assert(loadfile(".tools/tests/hub_grid.lua"))()
local Checks = assert(loadfile(".tools/tests/layout_panel_checks.lua"))()

local STATES = { "sparse", "typical", "full" }
local VARIANTS = { { name = "" }, { name = "no factions, ", reputation = false }, { name = "no progress, ", progress = false } }
local G = { STATES = STATES, VARIANTS = VARIANTS }

local function Lists(W)
    return {
        controls = W.Allow(HUB.Join(HUB.controls, {
            { "twoLineRow", "Today Ready now and Running rows, 36 px" },
        })),
        highlights = W.Allow({}),
        alphas = W.Allow({ { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9): title bar" } }),
        blanks = W.Allow({}),
        meaning = W.Allow({}),
    }
end

local function Variant(v, run)
    local opts = { reputation = v.reputation, progress = v.progress }
    for k, x in pairs(run or {}) do if k ~= "name" then opts[k] = x end end
    return opts
end

local function Hidden(hub)
    local saved = {}
    for _, page in ipairs(hub.pageHost.children) do
        if page.shown == false then
            saved[#saved + 1] = { page, page.children }
            page.children = {}
        end
    end
    return function()
        for _, s in ipairs(saved) do s[1].children = s[2] end
    end
end

G.Hidden = Hidden

local function DesignSeeds(fx, ctx)
    local W, Controls = ctx.W, ctx.Controls
    local L = fx.ns.UI.Layout
    local ready = fx.page.byName.ready
    local row = ready.rows[1]
    row:SetHeight(30)
    local found = table.concat(Controls(fx.page, W.Allow({ { "twoLineRow", "seed" } }), L), "; ")
    ok(found:find("twoLineRow at " .. row:GetWidth() .. "x30", 1, true), "seeded: a 30 px Ready now row is flagged: " .. found)
    row:SetHeight(36)

end

function G.Design(ctx)
    local W, Walk, Report = ctx.W, ctx.Walk, ctx.Report
    local lists = Lists(W)
    local seeded = false
    for _, run in ipairs({ { name = "all atlases", atlases = "all" }, { name = "no atlases", atlases = "none" }, { name = "skinned", skinned = true } }) do
        for _, v in ipairs(VARIANTS) do
            local fx = Build(Variant(v, run))
            local L = fx.ns.UI.Layout
            if not seeded then
                seeded = true
                DesignSeeds(fx, ctx)
            end
            for _, state in ipairs(STATES) do
                fx.SetState(state)
                local what = "today, " .. run.name .. ", " .. v.name .. state .. ": "
                local function Check(list, label) Report(list, what .. label) end
                local restore = Hidden(fx.hub)
                Walk(fx, lists, run, "", L, Check)
                restore()
            end
            fx.Done()
        end
    end
    for _, key in ipairs({ "controls", "highlights", "alphas", "blanks", "meaning" }) do
        Report(lists[key].Unused(), "stale Today " .. key .. " allowlist entries")
    end
end

local QUIET_UNCUT = { summaryHit = true, titleHit = true }

local function Hoverable(page, W, cut)
    local n = 0
    W.Each(page, function(o)
        if not (o.scripts and o.scripts.OnEnter and W.Visible(o, page)) then return end
        local kind = W.Kind(o) or W.Label(o)
        local quiet = QUIET_UNCUT[kind] or (kind == "twoLineRow" and not o.link)
        if cut or not quiet then n = n + 1 end
    end)
    return n
end

function G.Tooltips(ctx)
    local W, Hover = ctx.W, ctx.Hover
    local plain = W.Allow(HUB.Join(HUB.plain, {
        { "titleHit", "cut header text, shown in full" },
        { "summaryHit", "cut header text, shown in full" },
    }))
    local item, titleOnly = W.Allow({}), W.Allow({})
    for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true } }) do
        for _, v in ipairs(VARIANTS) do
            local fx = Build(Variant(v, run))
            local UI = fx.ns.UI
            for _, state in ipairs(STATES) do
                fx.SetState(state)
                local what = "today, " .. run.name .. ", " .. v.name .. state
                local function Pass(label, least)
                    if state ~= "sparse" and v.name == "" then ok(least >= 2, what .. ": " .. label .. " bar keeps at least 10: " .. least) end
                    local bad = Hover(fx.hub, fx.env.Fire, UI, plain, item, titleOnly)
                    local _, seen = Hover(fx.page, fx.env.Fire, UI, W.Allow({}), W.Allow({}), W.Allow({}))
                    ok(seen >= least, what .. ": " .. label .. " tooltips were shown: " .. seen .. ", want at least " .. least)
                    ok(#bad == 0, what .. ": " .. label .. " tooltip shapes: " .. table.concat(bad, "; "))
                end
                Pass("rows, cells and tools", Hoverable(fx.page, W, false))
                local isCut = UI.IsCut
                UI.IsCut = function() return true end
                Pass("cut text", Hoverable(fx.page, W, true))
                UI.IsCut = isCut
            end
            fx.Done()
        end
    end
    local seed = Build({ state = "typical" })
    local cell = seed.page.byName.running.rows[1]
    local enter = cell.scripts.OnEnter
    cell:SetScript("OnEnter", function() end)
    local isCut = seed.ns.UI.IsCut
    seed.ns.UI.IsCut = function() return true end
    local _, quiet = Hover(seed.page, seed.env.Fire, seed.ns.UI, W.Allow({}), W.Allow({}), W.Allow({}))
    local want = Hoverable(seed.page, W, true)
    seed.ns.UI.IsCut = isCut
    ok(quiet < want, "seeded: a silent cell drops the count under the derived bar: " .. quiet .. " of " .. want)
    cell:SetScript("OnEnter", enter)
    seed.Done()
    local cut = Build({ state = "typical", cut = true })
    local bad, seen = Hover(cut.hub, cut.env.Fire, cut.ns.UI, plain, item, titleOnly)
    ok(seen >= 2 and #bad == 0, "today, long texts: " .. seen .. " tooltips: " .. table.concat(bad, "; "))
    cut.Done()
    ok(#plain.Unused() == 0, "stale Today tooltip allowlist entries: " .. table.concat(plain.Unused(), ", "))
end

local function Bottoms(page)
    local low = {}
    for _, panel in ipairs(page.panels) do
        local x, y, _, h = GRID.Rect(panel, page)
        if x then low[x] = math.max(low[x] or 0, y + h) end
    end
    local list = {}
    for x, b in pairs(low) do list[#list + 1] = x .. ":" .. b end
    table.sort(list)
    return low, list
end

local function CellCuts(page, UI)
    local bad = {}
    for i, cell in ipairs(page.cellPool or {}) do
        if cell:IsShown() then
            for _, k in ipairs({ "label", "value", "line1", "line2" }) do
                if UI.IsCut(cell[k]) then bad[#bad + 1] = "cell " .. i .. " " .. k .. ": " .. tostring(cell[k]:GetText()) end
            end
        end
    end
    return bad
end

local MAX_BLANK = 80
local BLANK_EXEMPT = {}

local function Blanks(page)
    local out, list = {}, {}
    for _, panel in ipairs(page.panels) do
        if panel.body:IsShown() then
            local _, by, _, bh = GRID.Rect(panel.body, page)
            local low
            for _, c in ipairs(panel:Body().children) do
                if c:IsShown() then
                    local _, y, _, h = GRID.Rect(c, page)
                    if y and (not low or y + h > low) then low = y + h end
                end
            end
            local blank = by and math.max(0, by + bh - (low or by)) or 0
            out[panel.gridName] = blank
            list[#list + 1] = panel.gridName .. " " .. blank
        end
    end
    return out, table.concat(list, ", ")
end

local function TooBlank(page, excused)
    local bad = {}
    local blanks = Blanks(page)
    for name, blank in pairs(blanks) do
        if blank > MAX_BLANK and not (excused and excused(name)) then bad[#bad + 1] = name .. " leaves " .. blank .. " px blank" end
    end
    table.sort(bad)
    return bad
end

local function BandOf(fx, ctx)
    local page, UI = fx.page, fx.ns.UI
    page.cells = {}
    local bad = Checks.BandProblems(page, ctx, UI.Layout, UI)
    page.cells = nil
    return bad
end

local function BlankCheck(page, state, variant, allow)
    return TooBlank(page, function(name)
        return allow.Match(state .. ": " .. name) or (variant ~= "" and allow.Match(variant:gsub(", $", "") .. ": " .. name))
    end)
end

local function LayoutSeeds(fx, rhythm, ctx)
    local UI = fx.ns.UI
    local row = fx.page.byName.ready.rows[2]
    local p = row.points[1]
    local y = p[5]
    p[5] = y - 2
    local found = table.concat(GRID.Judge("today", fx.page, UI, nil, rhythm), "; ")
    ok(found ~= "" and found:find("ready", 1, true), "seeded: a Ready now row 2 px down is flagged: " .. found)
    p[5] = y
    local rows = fx.page.byName.ready.rows
    for i = 2, #rows do rows[i]:Hide() end
    ok(#TooBlank(fx.page) > 0, "seeded: a mostly blank ready panel is flagged")
    for i = 2, #rows do rows[i]:Show() end
    eq(#BandOf(fx, ctx), 0, "the band passes before the seed")
    local rp = ctx.Point(fx.page.reset, "RIGHT")
    rp[4] = -4
    local band = table.concat(BandOf(fx, ctx), "; ")
    ok(band:find("band action gap -4", 1, true) ~= nil, "seeded: a reset time 4 px in from the band edge is flagged: " .. band)
    rp[4] = 0
end

function G.Layout(ctx)
    local W = ctx.W
    local rhythm = W.Allow({})
    local blankAllow = W.Allow(BLANK_EXEMPT)
    local runs = { { name = "plain" }, { name = "skinned", skinned = true }, { name = "real widths", realWidths = true },
        { name = "skinned real widths", skinned = true, realWidths = true } }
    local seeded = false
    for _, run in ipairs(runs) do
        for _, v in ipairs(VARIANTS) do
            local fx = Build(Variant(v, run))
            local UI = fx.ns.UI
            local L = UI.Layout
            for _, state in ipairs(STATES) do
                fx.SetState(state)
                local what = "today, " .. run.name .. ", " .. v.name .. state
                if not seeded and state == "typical" then
                    seeded = true
                    LayoutSeeds(fx, W.Allow({}), ctx)
                end
                local f = GRID.Judge("today", fx.page, UI, nil, rhythm)
                ok(#f == 0, what .. ": the grid guard: " .. table.concat(f, "; "))
                local panels = 0
                for _, panel in ipairs(fx.page.panels) do
                    ok(panel:IsShown(), what .. ": " .. panel.gridName .. " is shown")
                    panels = panels + 1
                    local bad = Checks.PanelProblems(panel, ctx, L, UI)
                    ok(#bad == 0, what .. ", " .. panel.gridName .. ": " .. table.concat(bad, "; "))
                end
                ok(panels >= 2, what .. ": panels checked: " .. panels)
                local blank = BlankCheck(fx.page, state, v.name, blankAllow)
                ok(#blank == 0, what .. ": no panel over " .. MAX_BLANK .. " px blank: " .. table.concat(blank, "; "))
                if v.name == "" then
                    ok(fx.page.reset:IsShown(), what .. ": the band shows the reset time")
                    local band = BandOf(fx, ctx)
                    ok(#band == 0, what .. ": band: " .. table.concat(band, "; "))
                end
                if run.realWidths then
                    local cut = CellCuts(fx.page, UI)
                    ok(#cut == 0, what .. ": stat cell lines fit: " .. table.concat(cut, "; "))
                end
                local low, list = Bottoms(fx.page)
                local first
                for _, b in pairs(low) do
                    first = first or b
                    ok(b == first, what .. ": every panel bottom on one line: " .. table.concat(list, ", "))
                end
            end
            fx.Done()
        end
    end
    ok(#rhythm.Unused() == 0, "stale Today rhythm entries: " .. table.concat(rhythm.Unused(), ", "))
    ok(#blankAllow.Unused() == 0, "stale Today blank exemptions: " .. table.concat(blankAllow.Unused(), ", "))
end

return G
