-- Runs in the calling test's environment (setfenv): ok, eq and CreateFrame are that file's.
local STRETCH = "UIMenuButtonStretchTemplate"
local STATES = { "add", "remove", "questie", "empty", "unlocated", "hidden", "notrack" }
local RUNS = { { name = "all atlases", atlases = "all" }, { name = "skinned", skinned = true } }

local function Each(fn)
    for _, state in ipairs(STATES) do
        for _, run in ipairs(RUNS) do
            local opts = { tracker = state ~= "notrack" and "start" or nil, planner = state == "questie" and "missing" or "ready", chosen = state == "remove" }
            for k, v in pairs(run) do opts[k] = v end
            fn(state, run, opts)
        end
    end
end

local function Show(fx, state)
    local page = fx.win.page
    if state == "empty" or state == "hidden" or state == "unlocated" then
        local other = fx.model.byId[529]
        other.faction.noQuests = state == "hidden" or nil
        if state == "unlocated" then
            other.groups.zones = { { name = "Z", quests = { { id = 900, name = "Lost", level = 20, canStart = true, giver = { name = "Nowhere", zone = "Other" } } } } }
            other.recs = {}
        end
        page:Update(other, {})
    end
    return page.giversButton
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
        local what = "givers button " .. state .. ", " .. run.name
        local fx = c.Build(opts)
        local b = Show(fx, state)
        local walked = false
        W.Each(fx.hub, function(o) if o == b then walked = true end end)
        if state == "hidden" then
            ok(not b:IsShown(), what .. ": hidden")
        else
            ok(walked and b:IsShown(), what .. ": the walk reaches the shown button")
            eq(b.template, STRETCH, what); eq(b:GetHeight(), 22, what); eq(b:GetWidth(), 176, what)
            eq(b:IsEnabled(), state == "add" or state == "remove" or state == "notrack", what .. ": inactive only with a reason")
        end
        c.Walk(fx, c.lists, run, what .. ": ", fx.R.UI.Layout, c.Report)
        fx.Done()
    end)
    local fx = c.Build({ planner = "ready" })
    local seed = CreateFrame("Frame", nil, UIParent)
    local tall = fx.R.UI.GiversButton(seed, {})
    tall:SetHeight(24)
    local found = table.concat(c.Controls(seed, W.Allow({}), fx.R.UI.Layout), "; ")
    ok(found:find("stretch button at 176x24", 1, true), "seeded: a 24 px givers button is flagged: " .. found)
    fx.Done()
end

function G.Tooltips(c)
    Each(function(state, run, opts)
        local what = "givers button " .. state .. ", " .. run.name
        local fx = c.Build(opts)
        local b = Show(fx, state)
        local hit = false
        b:HookScript("OnEnter", function() hit = true end)
        local bad = c.Hover(fx.hub, fx.env.Fire, fx.ns.UI, c.plain, c.item, c.titleOnly)
        if state ~= "hidden" then ok(hit, what .. ": hovered") end
        ok(#bad == 0, what .. ": tooltip shapes: " .. table.concat(bad, "; "))
        fx.Done()
    end)
    local fx = c.Build({ planner = "ready" })
    local UI = fx.ns.UI
    fx.win.page.giversButton:SetScript("OnEnter", function(self)
        UI.ShowLinesTooltip(self, { { left = "Add givers to route", gold = true }, { left = "1 giver to route" } })
    end)
    local found = table.concat(c.Hover(fx.hub, fx.env.Fire, UI, c.plain, c.item, c.titleOnly), "; ")
    ok(found:find("action line 2 not grey", 1, true), "seeded: a white detail line on the givers button is flagged: " .. found)
    fx.Done()
end

function G.Layout(c)
    Each(function(state, run, opts)
        local what = "givers button " .. state .. ", " .. run.name
        local fx = c.Build(opts)
        local L = fx.R.UI.Layout
        local b = Show(fx, state)
        local page = fx.win.page
        eq(b:GetParent(), page.nav, what)
        if state ~= "hidden" then
            local p = Point(b, "RIGHT")
            local want = page.trackButton:IsShown() and page.trackButton or page.questsButton
            eq(page.trackButton:IsShown(), state ~= "notrack", what .. ": Track shown unless the state hides it")
            ok(p and p[2] == want and p[3] == "LEFT" and p[4] == -L.NAV_GAP and p[5] == 0, what .. ": NAV_GAP left of the previous action at the nav row's y")
        end
        local bad = c.Edges(fx.win, L)
        ok(#bad == 0, what .. ": edges and gaps: " .. table.concat(bad, "; "))
        fx.Done()
    end)
    local fx = c.Build({ planner = "ready", tracker = "start" })
    local page = fx.win.page
    page.giversButton:ClearAllPoints()
    page.giversButton:SetPoint("RIGHT", page.trackButton, "LEFT", -6, 0)
    local found = table.concat(c.Edges(fx.win, fx.R.UI.Layout), "; ")
    ok(found:find("nav gap -6", 1, true), "seeded: a givers button 6 px from Track is flagged: " .. found)
    fx.Done()
end

return G
