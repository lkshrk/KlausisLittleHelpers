-- Runs in the calling test's environment (setfenv): ok, eq and the fixtures' globals are that file's.
local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
local Build = setfenv(assert(loadfile(".tools/tests/crafting_page_fixture.lua")), getfenv(1))()
local List = assert(loadfile(".tools/tests/crafting_list.lua"))()
local GRID = assert(loadfile(".tools/tests/hub_grid.lua"))()
local Checks = assert(loadfile(".tools/tests/layout_panel_checks.lua"))()

local STATES = { "typical", "outdated", "passing", "mine", "single", "unlearned", "one", "none", "folded", "full", "long", "scanning", "setup", "notsm" }
local ROWS = { typical = 16, outdated = 16, passing = 7, mine = 12, single = 8, unlearned = 4, one = 2, none = 0, folded = 3, full = 44, long = 16, scanning = 14,
    setup = 0, notsm = 0 }
local ACTIONS = { setup = 3, notsm = 0 }
local HOVER_FLOOR = { notsm = 0 }
local G = { STATES = STATES }

local Hidden = setfenv(assert(loadfile(".tools/tests/today_page_guards.lua")), getfenv(1))().Hidden

local function Lists(W)
    return {
        controls = W.Allow(HUB.Join(HUB.controls, { { "tableRow", "Recipe table row, one 26 px line" }, { "zoneHeader", "Recipe section header" },
            { "columnHeader", "Sortable column head, as high as the panel header" },
            { "clearButton", "SearchBoxTemplate's own clear button, in the Recipe column's search box" } })),
        highlights = W.Allow({}),
        alphas = W.Allow({ { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9): title bar" } }),
        blanks = W.Allow({ { "SearchBoxTemplate", "the search box template draws its own Left/Middle/Right and magnifier art" } }),
        meaning = W.Allow({ { "done:tableRow.doneIcon", "the recipe is learned" } }),
    }
end

local function Run(run, state)
    return Build({ atlases = run.atlases, skinned = run.skinned, realWidths = run.realWidths, state = state })
end

function G.Design(ctx)
    local W, Walk, Report, Controls = ctx.W, ctx.Walk, ctx.Report, ctx.Controls
    local lists = Lists(W)
    local fx = Run({ atlases = "all" }, "typical")
    local L = fx.ns.UI.Layout
    local row = List.Frames(fx.page.panel)[2]
    row:SetHeight(30)
    local found = table.concat(Controls(fx.page, W.Allow({ { "tableRow", "seed" }, { "zoneHeader", "seed" } }), L), "; ")
    ok(found:find("tableRow at " .. row:GetWidth() .. "x30", 1, true), "seeded: a 30 px recipe row is flagged: " .. found)
    row:SetHeight(26)
    fx.Done()
    for _, run in ipairs({ { name = "all atlases", atlases = "all" }, { name = "no atlases", atlases = "none" }, { name = "skinned", skinned = true } }) do
        local f = Run(run, "typical")
        for _, state in ipairs(STATES) do
            f.SetState(state)
            local what = "crafting, " .. run.name .. ", " .. state .. ": "
            local function Check(list, label) Report(list, what .. label) end
            local restore = Hidden(f.hub)
            Walk(f, lists, run, "", f.ns.UI.Layout, Check)
            restore()
        end
        f.Done()
    end
    for _, key in ipairs({ "controls", "highlights", "alphas", "blanks", "meaning" }) do
        Report(lists[key].Unused(), "stale Crafting " .. key .. " allowlist entries")
    end
end

local QUIET_UNCUT = { summaryHit = true }
local QUIET = { titleHit = true, box = true }

local function Hoverable(page, W, cut)
    local n = 0
    W.Each(page, function(o)
        if not (o.scripts and o.scripts.OnEnter and W.Visible(o, page)) or QUIET[W.Label(o)] then return end
        local quiet = QUIET_UNCUT[W.Kind(o) or W.Label(o)] and not (page.model and page.model.at)
        if cut or not quiet then n = n + 1 end
    end)
    return n
end

function G.Tooltips(ctx)
    local W, Hover = ctx.W, ctx.Hover
    local plain = W.Allow(HUB.Join(HUB.plain, {
        { "summaryHit", "cut band text, shown in full" },
    }))
    local item = W.Allow({
        { "tableRow", "a recipe row shows the game's tooltip of the item it makes, which carries the Demand lines" },
        { "iconButton", "a row's Learned slot holds the item that teaches the recipe: the item's own tooltip, with its sources and the Ctrl+click hint as added lines; a plain click does nothing, only a Ctrl+click marks a source on the map" },
    })
    local titleOnly = W.Allow({})
    for _, run in ipairs({ { name = "plain" }, { name = "skinned", skinned = true } }) do
        local fx = Run(run, "typical")
        local UI = fx.ns.UI
        for _, state in ipairs(STATES) do
            fx.SetState(state)
            local what = "crafting, " .. run.name .. ", " .. state
            local function Pass(label, least)
                local bad = Hover(fx.hub, fx.env.Fire, UI, plain, item, titleOnly)
                local _, seen = Hover(fx.page, fx.env.Fire, UI, W.Allow({}), W.Allow({}), W.Allow({}))
                ok(least >= (HOVER_FLOOR[state] or 3), what .. ": " .. label .. " bar keeps the three band dropdowns: " .. least)
                ok(seen >= least, what .. ": " .. label .. " tooltips were shown: " .. seen .. ", want at least " .. least)
                ok(#bad == 0, what .. ": " .. label .. " tooltip shapes: " .. table.concat(bad, "; "))
            end
            Pass("rows and tools", Hoverable(fx.page, W, false))
            local isCut = UI.IsCut
            UI.IsCut = function() return true end
            Pass("cut text", Hoverable(fx.page, W, true))
            UI.IsCut = isCut
        end
        fx.Done()
    end
    local seed = Run({}, "typical")
    local row = List.Frames(seed.page.panel)[3]
    local enter = row.scripts.OnEnter
    row:SetScript("OnEnter", function() end)
    local _, quiet = Hover(seed.page, seed.env.Fire, seed.ns.UI, W.Allow({}), W.Allow({}), W.Allow({}))
    local want = Hoverable(seed.page, W, false)
    ok(quiet < want, "seeded: a silent recipe row drops the count under the derived bar: " .. quiet .. " of " .. want)
    row:SetScript("OnEnter", enter)
    seed.page.panel.list.box:SetScrollPercentage(1)
    local seedBad = table.concat((Hover(seed.page, seed.env.Fire, seed.ns.UI, W.Allow({}), W.Allow({}), W.Allow({}))), "; ")
    ok(seedBad:find("item tooltip on tableRow", 1, true), "seeded: without its entry the row's item tooltip is flagged: " .. seedBad)
    ok(seedBad:find("teachTool item tooltip on iconButton", 1, true), "seeded: without its entry the teaching item tool is flagged: " .. seedBad)
    local realLines = seed.D.Remaining.Lines
    seed.D.Remaining.Lines = function(name) return { { left = name .. " cooldown", gold = true } } end
    local clockBad = table.concat((Hover(seed.page, seed.env.Fire, seed.ns.UI, plain, item, titleOnly)), "; ")
    ok(clockBad:find("data tooltip has no white line on cellHit", 1, true), "seeded: a cooldown clock tooltip of a title alone is flagged: " .. clockBad)
    seed.D.Remaining.Lines = realLines
    seed.Done()
    ok(#plain.Unused() == 0, "stale Crafting tooltip allowlist entries: " .. table.concat(plain.Unused(), ", "))
    ok(#item.Unused() == 0, "stale Crafting item tooltip entries: " .. table.concat(item.Unused(), ", "))
end

local function BandOf(fx, ctx)
    local UI = fx.ns.UI
    local page = fx.page
    local panels = page.panels
    page.cells, page.panels = {}, { panels[1], panels[1] }
    local bad = Checks.BandProblems(page, ctx, UI.Layout, UI)
    page.cells, page.panels = nil, panels
    return bad
end

local function Plain(text) return ((text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function TipText(env)
    local parts = {}
    for _, l in ipairs(env.tooltip.lines or {}) do
        parts[#parts + 1] = tostring(l.left or "")
        if l.right then parts[#parts + 1] = tostring(l.right) end
    end
    return table.concat(parts, "\n")
end

local function Cuts(fx, W, allow)
    local UI, page, bad = fx.ns.UI, fx.page, {}
    W.Each(page, function(o)
        if o.kind ~= "FontString" or not W.Visible(o, page) or (o:GetText() or "") == "" or not UI.IsCut(o) then return end
        local text = Plain(o:GetText())
        local owner = o.parent
        while owner and owner ~= page and not (owner.scripts and owner.scripts.OnEnter) do owner = owner.parent end
        local label = W.Label(o)
        if o == page.band.summary or o == page.band.title then owner = page.band.summaryHit end
        local shown = false
        if owner and owner ~= page then
            fx.env.Fire(owner, "OnEnter")
            shown = TipText(fx.env):find(text, 1, true) ~= nil
            fx.env.Fire(owner, "OnLeave")
        end
        if not shown and not allow.Match(label) then bad[#bad + 1] = label .. " cut without its full text on hover: " .. text end
    end)
    return bad
end

local HEADS = { Recipe = "name", Profession = "profession", ["Sale rate"] = "rate", ["Sold/day"] = "sold", Profit = "profit", ["Gold/day"] = "gold" }

local function Heads(panel)
    local out = {}
    for _, fs in ipairs(panel.columnLabels) do
        if fs.columnHead:IsShown() then out[#out + 1] = fs.columnHead end
    end
    return out
end

local function Columns(fx)
    local panel, bad = fx.page.panel, {}
    local UI = fx.ns.UI
    local inset, heads = UI.Grid.INSET, Heads(panel)
    local want = fx.page.model.single and 4 or 5
    local search = fx.page.search
    if fx.page.model.state == "notsm" then
        if search:IsShown() then bad[#bad + 1] = "search head shown without TradeSkillMaster" end
        if #heads > 0 then bad[#bad + 1] = #heads .. " column heads without TradeSkillMaster, want none" end
        return bad
    end
    local sp = search.points[1]
    local right
    for _, row in ipairs(List.Frames(panel)) do
        if row.ShowColumn then
            local _, col = row:Cell(fx.page.model.single and "learned" or "profession")
            right = inset + col.x
            break
        end
    end
    if not search:IsShown() or search.parent ~= panel.header or #search.points ~= 1 or sp[1] ~= "LEFT" or sp[2] ~= panel.header or sp[3] ~= "LEFT" then
        bad[#bad + 1] = "search head not anchored LEFT on the header"
    elseif sp[4] ~= inset or (sp[5] or 0) ~= 0 then
        bad[#bad + 1] = "search head at " .. tostring(sp[4]) .. ", row icons at " .. inset
    elseif search:GetHeight() ~= 22 or search:GetWidth() > 200 then
        bad[#bad + 1] = "search head " .. search:GetWidth() .. "x" .. search:GetHeight()
    elseif right and inset + search:GetWidth() > right - UI.Grid.GUTTER then
        bad[#bad + 1] = "search head runs into the next column at " .. right
    end
    if #heads ~= want then bad[#bad + 1] = #heads .. " column heads, want " .. want end
    local sorted = 0
    for _, head in ipairs(heads) do
        local key = HEADS[head.label:GetText()]
        local at, lp, ap = head.points[1], head.label.points[1], head.arrow.points[1]
        local side = (key == "name" or key == "profession") and "LEFT" or "RIGHT"
        if not key then
            bad[#bad + 1] = "unknown head " .. tostring(head.label:GetText())
        elseif at[1] ~= side or at[2] ~= panel.header or at[3] ~= "LEFT" then
            bad[#bad + 1] = key .. " head anchored " .. tostring(at[1])
        elseif lp[1] ~= side or lp[2] ~= head or lp[3] ~= side or lp[4] ~= 0 or head.label:GetWidth() ~= UI.TextWidth(head.label) then
            bad[#bad + 1] = key .. " label not on its head's " .. side .. " edge at its text width"
        elseif ap[1] ~= side or ap[2] ~= head.label or ap[3] == side then
            bad[#bad + 1] = key .. " arrow not outside its label"
        elseif key == "name" and at[4] ~= UI.Layout.LABEL_X then
            bad[#bad + 1] = "name head at " .. at[4]
        end
        if head.arrow:IsShown() then sorted = sorted + 1 end
        for _, row in ipairs(key and key ~= "name" and List.Frames(panel) or {}) do
            if row.ShowColumn then
                local _, col = row:Cell(key)
                local x = inset + col.x + (side == "RIGHT" and col.w or 0)
                if at[4] ~= x then bad[#bad + 1] = key .. " label at " .. tostring(at[4]) .. ", column edge at " .. x end
                break
            end
        end
    end
    if sorted ~= 1 then bad[#bad + 1] = sorted .. " sort arrows" end
    return bad
end

local function ListProblems(panel, L)
    local list, bad, i, prevBottom = panel.list, {}, 0, nil
    local width = list:ContentWidth()
    list:ForEachFrame(function(child)
        i = i + 1
        local f = child.row or child.header
        local hp, fp = child:GetParent().points[1], f.points[1]
        local top = -hp[5] - fp[5]
        if fp[1] ~= "TOPLEFT" or fp[2] ~= child or fp[4] ~= 0 then bad[#bad + 1] = "row " .. i .. " not on the left edge of its slot" end
        if prevBottom then
            local want = prevBottom + (child.header and L.GROUP_GAP or L.ROW_GAP)
            if top ~= want then bad[#bad + 1] = ("row %d at y %s, want %s"):format(i, top, want) end
        elseif list.box:GetScrollPercentage() == 0 and top ~= 0 then
            bad[#bad + 1] = "first row at y " .. top
        end
        if f:GetWidth() ~= width then bad[#bad + 1] = ("row %d %s wide, want %s"):format(i, f:GetWidth(), width) end
        prevBottom = top + f:GetHeight()
    end)
    if i > math.floor(list.box:GetHeight() / (L.HEADER_H + L.ROW_GAP)) + 2 then bad[#bad + 1] = i .. " row frames for a " .. list.box:GetHeight() .. " px list" end
    return bad
end

local function LayoutSeeds(fx, ctx)
    local UI, W = fx.ns.UI, ctx.W
    local panel = fx.page.panel
    local sp = panel.points[1]
    sp[5] = sp[5] - 1
    local found = table.concat(GRID.Judge("crafting", fx.page, UI, nil, W.Allow({})), "; ")
    ok(found:find("recipes", 1, true) ~= nil, "seeded: the Recipes panel 1 px down is flagged: " .. found)
    sp[5] = sp[5] + 1
    local rp = List.Frames(panel)[4].points[1]
    rp[5] = rp[5] - 3
    found = table.concat(ListProblems(panel, UI.Layout), "; ")
    ok(found:find("row 4", 1, true) ~= nil, "seeded: a recipe row 3 px down is flagged: " .. found)
    rp[5] = rp[5] + 3
    eq(#ListProblems(panel, UI.Layout), 0, "restored: the list rhythm")
    local narrow = List.Frames(panel)[2]
    local w = narrow:GetWidth()
    narrow:SetWidth(w - 1)
    found = table.concat(ListProblems(panel, UI.Layout), "; ")
    ok(found:find("row 2 " .. (w - 1) .. " wide, want " .. w, 1, true) ~= nil, "seeded: a recipe row 1 px narrower is flagged: " .. found)
    narrow:SetWidth(w)
    local box = panel.list.box
    local h = box:GetHeight()
    box:SetHeight(h / 2)
    found = table.concat(ListProblems(panel, UI.Layout), "; ")
    ok(found:find("row frames for a " .. (h / 2) .. " px list", 1, true) ~= nil, "seeded: more frames than a half-height list holds are flagged: " .. found)
    box:SetHeight(h)
    eq(#ListProblems(panel, UI.Layout), 0, "restored: width and frame count")
    eq(#BandOf(fx, ctx), 0, "the band passes before the seed")
    local pp = ctx.Point(fx.page.band.refresh, "RIGHT")
    pp[4] = -4
    local bad = table.concat(BandOf(fx, ctx), "; ")
    ok(bad:find("band action gap -4", 1, true) ~= nil, "seeded: the Refresh icon 4 px in from the band edge is flagged: " .. bad)
    pp[4] = 0
    eq(#BandOf(fx, ctx), 0, "restored: the Refresh icon on the band edge")
    eq(#Columns(fx), 0, "the column labels pass before the seed")
    local sold = panel.columnLabels[4].columnHead
    local lp = sold.points[1]
    lp[4] = lp[4] - 5
    found = table.concat(Columns(fx), "; ")
    ok(found:find("sold label at", 1, true) ~= nil, "seeded: a column head 5 px off its column is flagged: " .. found)
    lp[4] = lp[4] + 5
    sold.arrow:Show()
    found = table.concat(Columns(fx), "; ")
    ok(found:find("2 sort arrows", 1, true) ~= nil, "seeded: a second sort arrow is flagged: " .. found)
    sold.arrow:Hide()
    sold:SetHeight(30)
    found = table.concat(GRID.Judge("crafting", fx.page, UI, nil, W.Allow({})), "; ")
    ok(found:find("columnHeader(Button)", 1, true) ~= nil and found:find("outside", 1, true) ~= nil, "seeded: a column head taller than the panel header is flagged: " .. found)
    sold:SetHeight(UI.Layout.HEADER_H)
    local fp = fx.page.search.points[1]
    fp[4] = fp[4] + 4
    found = table.concat(Columns(fx), "; ")
    ok(found:find("search head at 10", 1, true) ~= nil, "seeded: the search head 4 px off the row icons is flagged: " .. found)
    fp[4] = fp[4] - 4
    fx.page.search:SetWidth(320)
    found = table.concat(Columns(fx), "; ")
    ok(found:find("search head 320x22", 1, true) ~= nil, "seeded: a search head over its cap is flagged: " .. found)
    fx.page.search:SetWidth(200)
    eq(#Columns(fx), 0, "restored: the column heads")
    local band = fx.page.band
    band.profile.bandDropdown, band.learned.bandDropdown = nil, nil
    found = table.concat(GRID.Judge("crafting", fx.page, UI, nil, W.Allow({})), "; ")
    ok(found:find("2 labelled buttons without bandTab or bandDropdown", 1, true) ~= nil, "seeded: two dropdowns without their mark are flagged: " .. found)
    band.profile.bandDropdown, band.learned.bandDropdown = true, true
end

function G.Layout(ctx)
    local W = ctx.W
    local rhythm = W.Allow({})
    local cutAllow = W.Allow({ { "detail", "the empty state's explanation wraps onto whole lines under its heading" } })
    local runs = { { name = "plain" }, { name = "skinned", skinned = true }, { name = "real widths", realWidths = true },
        { name = "skinned real widths", skinned = true, realWidths = true } }
    local seed = Run({ realWidths = true }, "typical")
    LayoutSeeds(seed, ctx)
    seed.Done()
    local function Judge(fx, run, state, how)
        local UI = fx.ns.UI
        local what = "crafting, " .. run.name .. ", " .. state .. how
        local panel = fx.page.panel
        local f = GRID.Judge("crafting", fx.page, UI, nil, rhythm)
        ok(#f == 0, what .. ": the grid guard: " .. table.concat(f, "; "))
        eq(panel.list:Count(), ROWS[state], what .. ": headers and rows listed")
        local list = ListProblems(panel, UI.Layout)
        ok(#list == 0, what .. ": recipe list: " .. table.concat(list, "; "))
        eq(panel.empty:IsShown(), ROWS[state] == 0, what .. ": the empty state shows only without rows")
        local bad = Checks.PanelProblems(panel, ctx, UI.Layout, UI)
        ok(#bad == 0, what .. ", recipes: " .. table.concat(bad, "; "))
        local band = BandOf(fx, ctx)
        ok(#band == 0, what .. ": band: " .. table.concat(band, "; "))
        eq(#fx.page.band:Actions(), ACTIONS[state] or 4, what .. ": the three dropdowns, and Refresh once there is something to read again")
        local columns = Columns(fx)
        ok(#columns == 0, what .. ": column labels over their columns: " .. table.concat(columns, "; "))
        if ROWS[state] == 0 then
            local c = ctx.Point(panel.empty, "CENTER")
            ok(c and c[2] == panel.body, what .. ": the empty state is centred on the panel body")
        end
        if run.realWidths then
            local cut = Cuts(fx, W, cutAllow)
            ok(#cut == 0, what .. ": cut text shows in full on hover: " .. table.concat(cut, "; "))
        end
    end
    for _, run in ipairs(runs) do
        for i, state in ipairs(STATES) do
            local fx = Run(run, state)
            Judge(fx, run, state, " (first draw)")
            local after = STATES[i % #STATES + 1]
            fx.SetState(after)
            Judge(fx, run, after, " (after " .. state .. ")")
            fx.Done()
        end
    end
    ok(#rhythm.Unused() == 0, "stale Crafting rhythm entries: " .. table.concat(rhythm.Unused(), ", "))
    ok(#cutAllow.Unused() == 0, "stale Crafting cut exemptions: " .. table.concat(cutAllow.Unused(), ", "))
end

return G
