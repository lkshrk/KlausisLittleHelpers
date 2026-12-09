local Build = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()
local STRETCH = "UIMenuButtonStretchTemplate"

local function Point(f, name)
    for _, p in ipairs(f.points) do if p[1] == name then return p end end
end

local function Camp(fx, id, group)
    local fm = setmetatable({ faction = { id = id, name = "Camp " .. id, group = group or "writs", icon = "i", noQuests = group == nil or group == "writs" or nil } }, { __index = fx.model.byId[529] })
    return fm
end

local running = true
local fx = Build({ tracker = "start", writs = true })
local R, ns, win, env = fx.R, fx.ns, fx.win, fx.env
local UI, Lay = ns.UI, R.UI.Layout
ns.IsRunning = function(key) if key == "WritCratePlanner" then return running end return true end
local opened = {}
ns.Hub.Open = function(id, target) opened[#opened + 1] = { id, target }; return true end
local page = win.page
local b = page.writLink
ok(b ~= nil, "the faction page owns the Plan writs button")

page:Update(Camp(fx, 2586), {})
ok(b:IsShown(), "shown on a writ faction with the planner running")
eq(b.template, STRETCH); eq(b:GetHeight(), 22); eq(b:GetWidth(), 88); eq(b.text, "Plan writs")
ok(not UI.IsCut(b:GetFontString(), 88) and UI.TextWidth(b:GetFontString()) + 24 <= 88, "the label is not cut")
local p = Point(b, "RIGHT")
ok(page.trackButton:IsShown() and p and p[2] == page.trackButton and p[3] == "LEFT" and p[4] == -Lay.NAV_GAP, "NAV_GAP left of the Track button")
env.tooltip.lines = {}
env.Fire(b, "OnEnter")
local lines = env.tooltip.lines
eq(#lines, 2); eq(lines[1].left, "Plan writs")
eq(lines[2].left, "Writ & Crate Planner: the cheapest writs and crates for this reputation.")
local r, g, bl = UI.Style.Color("gold")
ok(lines[1].r == r and lines[1].g == g and lines[1].b == bl, "gold verb")
r, g, bl = UI.Style.Color("grey")
ok(lines[2].r == r and lines[2].g == g and lines[2].b == bl, "grey detail")
env.Fire(b, "OnLeave")
env.Fire(b, "OnClick")
eq(#opened, 1); eq(opened[1][1], "writs", "a click opens the Writs page")
ok(opened[1][2] == nil, "with no target")
ok(Point(page.giversButton, "RIGHT") == nil or not page.giversButton:IsShown(), "no givers button on a noQuests faction")

page:Update(Camp(fx, 2587), {})
ok(b:IsShown(), "shown on the other camp faction")
running = false
page:Update(Camp(fx, 2587), {})
ok(not b:IsShown(), "hidden without the planner")
running = true
local realHas = ns.Hub.HasSection
ns.Hub.HasSection = function() return false end
page:Update(Camp(fx, 2586), {})
ok(not b:IsShown(), "hidden while the Writs section is not available")
ns.Hub.HasSection = realHas
page:Update(fx.model.byId[576], {})
ok(not b:IsShown(), "hidden on a classic faction")
page:Update(Camp(fx, 600, "classic"), {})
ok(not b:IsShown(), "hidden on another classic faction")
fx.Done()

local nt = Build({ writs = true })
nt.ns.IsRunning = function() return true end
local ntPage = nt.win.page
ntPage:Update(Camp(nt, 2586), {})
local nb = ntPage.writLink
ok(not ntPage.trackButton:IsShown() and nb:IsShown(), "Track hidden, Plan writs shown")
local np = Point(nb, "RIGHT")
ok(np and np[2] == ntPage.questsButton and np[3] == "LEFT" and np[4] == -nt.R.UI.Layout.NAV_GAP, "Track hidden: NAV_GAP left of Quests")
nt.Done()

local cur = Build({ currency = true, tracker = "start", writs = true })
cur.ns.IsRunning = function() return true end
local curPage = cur.win.page
curPage:Update(cur.currency, {})
ok(not curPage.writLink:IsShown(), "hidden on the currency page")
ok(not curPage.questsButton:IsShown(), "the currency page has no Quests button")
curPage:Update(Camp(cur, 2586), {})
ok(curPage.writLink:IsShown(), "and returns on a camp page")
cur.Done()

