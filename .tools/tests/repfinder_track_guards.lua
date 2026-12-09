-- Runs in the calling test's environment (setfenv): ok, eq and CreateFrame are that file's.
local STRETCH = "UIMenuButtonStretchTemplate"
local STATES = { "start", "switch", "tracking" }
local RUNS = { { name = "all atlases", atlases = "all" }, { name = "skinned", skinned = true } }

local function Each(fn)
    for _, state in ipairs(STATES) do
        for _, run in ipairs(RUNS) do
            local opts = { tracker = state }
            for k, v in pairs(run) do opts[k] = v end
            fn(state, run, opts)
        end
    end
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
        local what = "track button " .. state .. ", " .. run.name
        local fx = c.Build(opts)
        local b = fx.win.page.trackButton
        local walked = false
        W.Each(fx.hub, function(o) if o == b then walked = true end end)
        ok(walked and b:IsShown(), what .. ": the walk reaches the shown button")
        eq(b.template, STRETCH, what); eq(b:GetHeight(), 22, what)
        eq(b:IsEnabled(), state ~= "tracking", what .. ": inactive only while tracking")
        c.Walk(fx, c.lists, run, what .. ": ", fx.R.UI.Layout, c.Report)
        fx.Done()
    end)
    local fx = c.Build({ tracker = "start" })
    local seed = CreateFrame("Frame", nil, UIParent)
    local tall = fx.R.UI.TrackButton(seed, {})
    tall:SetHeight(24)
    local found = table.concat(c.Controls(seed, W.Allow({}), fx.R.UI.Layout), "; ")
    ok(found:find("stretch button at 128x24", 1, true), "seeded: a 24 px track button is flagged: " .. found)
    fx.Done()
end

function G.Tooltips(c)
    Each(function(state, run, opts)
        local what = "track button " .. state .. ", " .. run.name
        local fx = c.Build(opts)
        local b = fx.win.page.trackButton
        local hit = false
        b:HookScript("OnEnter", function() hit = true end)
        local bad = c.Hover(fx.hub, fx.env.Fire, fx.ns.UI, c.plain, c.item, c.titleOnly)
        ok(hit, what .. ": hovered")
        ok(#bad == 0, what .. ": tooltip shapes: " .. table.concat(bad, "; "))
        fx.Done()
    end)
    local fx = c.Build({ tracker = "start" })
    local UI = fx.ns.UI
    fx.win.page.trackButton:SetScript("OnEnter", function(self)
        UI.ShowLinesTooltip(self, { { left = "Track this faction", gold = true }, { left = "Starts a session." } })
    end)
    local found = table.concat(c.Hover(fx.hub, fx.env.Fire, UI, c.plain, c.item, c.titleOnly), "; ")
    ok(found:find("action line 2 not grey", 1, true), "seeded: a white detail line on the track button is flagged: " .. found)
    fx.Done()
end

function G.Layout(c)
    Each(function(state, run, opts)
        local what = "track button " .. state .. ", " .. run.name
        local fx = c.Build(opts)
        local L = fx.R.UI.Layout
        local page = fx.win.page
        local b, quests = page.trackButton, page.questsButton
        local p = Point(b, "RIGHT")
        ok(p and p[2] == quests and p[3] == "LEFT" and p[4] == -L.NAV_GAP and p[5] == 0, what .. ": NAV_GAP left of Quests at the nav row's y")
        eq(b:GetParent(), page.nav, what)
        local bad = c.Edges(fx.win, L)
        ok(#bad == 0, what .. ": edges and gaps: " .. table.concat(bad, "; "))
        fx.Done()
    end)
    local fx = c.Build({ tracker = "start" })
    local page = fx.win.page
    page.trackButton:ClearAllPoints()
    page.trackButton:SetPoint("RIGHT", page.questsButton, "LEFT", -6, 0)
    local found = table.concat(c.Edges(fx.win, fx.R.UI.Layout), "; ")
    ok(found:find("nav gap -6", 1, true), "seeded: a track button 6 px from Quests is flagged: " .. found)
    fx.Done()
end

return G
