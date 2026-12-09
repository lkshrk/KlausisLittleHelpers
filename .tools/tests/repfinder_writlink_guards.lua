-- Runs in the calling test's environment (setfenv): ok, eq and CreateFrame are that file's.
local STRETCH = "UIMenuButtonStretchTemplate"
local STATES = { "camp", "notrack" }
local RUNS = { { name = "all atlases", atlases = "all" }, { name = "skinned", skinned = true } }

local function Each(fn)
    for _, state in ipairs(STATES) do
        for _, run in ipairs(RUNS) do
            local opts = { writs = true, tracker = state == "camp" and "start" or nil }
            for k, v in pairs(run) do opts[k] = v end
            fn(state, run, opts)
        end
    end
end

local function Show(fx)
    fx.ns.IsRunning = function() return true end
    local fm = setmetatable({ faction = { id = 2586, name = "Camp", group = "writs", icon = "i", noQuests = true } }, { __index = fx.model.byId[529] })
    fx.win.page:Update(fm, {})
    return fx.win.page.writLink
end

local function Point(o, name)
    for _, p in ipairs(o.points or {}) do
        if p[1] == name then return p end
    end
end

local G = {}

function G.Design(c)
    local W = c.W
    Each(function(state, run, opts)
        local what = "plan writs button " .. state .. ", " .. run.name
        local fx = c.Build(opts)
        local b = Show(fx)
        local walked = false
        W.Each(fx.hub, function(o) if o == b then walked = true end end)
        ok(walked and b:IsShown(), what .. ": the walk reaches the shown button")
        eq(b.template, STRETCH, what); eq(b:GetHeight(), 22, what); eq(b:GetWidth(), 88, what)
        c.Walk(fx, c.lists, run, what .. ": ", fx.R.UI.Layout, c.Report)
        fx.Done()
    end)
    local fx = c.Build({ writs = true })
    local seed = CreateFrame("Frame", nil, UIParent)
    local tall = fx.R.UI.WritLink(seed)
    tall:SetHeight(24)
    local found = table.concat(c.Controls(seed, W.Allow({}), fx.R.UI.Layout), "; ")
    ok(found:find("stretch button at 88x24", 1, true), "seeded: a 24 px plan writs button is flagged: " .. found)
    fx.Done()
end

function G.Tooltips(c)
    Each(function(state, run, opts)
        local what = "plan writs button " .. state .. ", " .. run.name
        local fx = c.Build(opts)
        local b = Show(fx)
        local hit = false
        b:HookScript("OnEnter", function() hit = true end)
        local bad = c.Hover(fx.hub, fx.env.Fire, fx.ns.UI, c.plain, c.item, c.titleOnly)
        ok(hit, what .. ": hovered")
        ok(#bad == 0, what .. ": tooltip shapes: " .. table.concat(bad, "; "))
        fx.Done()
    end)
    local fx = c.Build({ writs = true })
    local UI = fx.ns.UI
    Show(fx):SetScript("OnEnter", function(self)
        UI.ShowLinesTooltip(self, { { left = "Plan writs", gold = true }, { left = "Plan the writs" } })
    end)
    local found = table.concat(c.Hover(fx.hub, fx.env.Fire, UI, c.plain, c.item, c.titleOnly), "; ")
    ok(found:find("action line 2 not grey", 1, true), "seeded: a white detail line on the plan writs button is flagged: " .. found)
    fx.Done()
end

function G.Layout(c)
    Each(function(state, run, opts)
        local what = "plan writs button " .. state .. ", " .. run.name
        local fx = c.Build(opts)
        local L = fx.R.UI.Layout
        local b = Show(fx)
        local page = fx.win.page
        eq(b:GetParent(), page.nav, what)
        local p = Point(b, "RIGHT")
        local want = page.trackButton:IsShown() and page.trackButton or page.questsButton
        eq(page.trackButton:IsShown(), state == "camp", what .. ": Track shown unless the state hides it")
        ok(p and p[2] == want and p[3] == "LEFT" and p[4] == -L.NAV_GAP and p[5] == 0, what .. ": NAV_GAP left of the previous action at the nav row's y")
        local bad = c.Edges(fx.win, L)
        ok(#bad == 0, what .. ": edges and gaps: " .. table.concat(bad, "; "))
        fx.Done()
    end)
    local fx = c.Build({ tracker = "start", writs = true })
    local page = fx.win.page
    Show(fx):ClearAllPoints()
    page.writLink:SetPoint("RIGHT", page.trackButton, "LEFT", -6, 0)
    local found = table.concat(c.Edges(fx.win, fx.R.UI.Layout), "; ")
    ok(found:find("nav gap -6", 1, true), "seeded: a plan writs button 6 px from Track is flagged: " .. found)
    fx.Done()
end

return G
