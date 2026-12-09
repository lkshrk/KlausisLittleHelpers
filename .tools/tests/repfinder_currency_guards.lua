-- Runs in the calling test's environment (setfenv): ok, eq and CreateFrame are that file's.
local RUNS = {
    { name = "all atlases", atlases = "all" }, { name = "no atlases", atlases = "none" }, { name = "skinned", skinned = true },
}

local function Each(c, fn)
    for _, run in ipairs(RUNS) do
        local opts = { currency = true, tracker = "start", planner = "ready" }
        for k, v in pairs(run) do opts[k] = v end
        local fx = c.Build(opts)
        local page = fx.win.page
        fx.win.overview:Show(); page:Hide()
        fx.win.overview:Update(fx.model, fx.R.Settings(), fx.R.OverviewOptions())
        local row
        for _, r in ipairs(fx.win.overview.rows) do if r.fm == fx.currency then row = r end end
        ok(row ~= nil, "currency " .. run.name .. ": the overview lists the currency")
        fn(fx, run, "currency overview, " .. run.name, row)
        fx.win.overview:Hide(); page:Show()
        page:Update(fx.currency, {})
        ok(page.rewards:IsShown() and #page.rewards.rows == 36, "currency " .. run.name .. ": the page shows its 36 rewards")
        fn(fx, run, "currency page, " .. run.name)
        fx.Done()
    end
end

local G = {}

function G.Design(c)
    Each(c, function(fx, run, what)
        c.Walk(fx, c.lists, run, what .. ": ", fx.R.UI.Layout, c.Report)
    end)
end

function G.Tooltips(c)
    Each(c, function(fx, _, what, row)
        local hit = false
        if row then row:HookScript("OnEnter", function() hit = true end) end
        local bad = c.Hover(fx.hub, fx.env.Fire, fx.ns.UI, c.plain, c.item, c.titleOnly)
        if row then ok(hit, what .. ": the currency row is hovered") end
        ok(#bad == 0, what .. ": tooltip shapes: " .. table.concat(bad, "; "))
    end)
    local fx = c.Build({ currency = true })
    local row
    for _, r in ipairs(fx.win.overview.rows) do if r.fm == fx.currency then row = r end end
    local UI = fx.ns.UI
    row:SetScript("OnEnter", function(self)
        UI.ShowLinesTooltip(self, { { left = "Tarnished Undermine Real" }, { left = "80 held" } })
    end)
    local found = table.concat(c.Hover(fx.hub, fx.env.Fire, UI, c.plain, c.item, c.titleOnly), "; ")
    ok(found ~= "", "seeded: a currency row tooltip without a gold title is flagged: " .. found)
    fx.Done()
end

function G.Layout(c)
    Each(c, function(fx, _, what)
        local bad = c.Edges(fx.win, fx.R.UI.Layout)
        ok(#bad == 0, what .. ": edges and gaps: " .. table.concat(bad, "; "))
    end)
end

return G
