local Build = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()
local STRETCH = "UIMenuButtonStretchTemplate"
local REASON_Q = "Needs the Turn-in Route, which needs Questie."

local function Point(f, name)
    for _, p in ipairs(f.points) do if p[1] == name then return p end end
end

local fx = Build({ planner = "ready", tracker = "start" })
local R, ns, win, env, P = fx.R, fx.ns, fx.win, fx.env, fx.planner
local UI, Lay = ns.UI, R.UI.Layout
local page = win.page
local flush = function() env.RunTimers(1) end
local timbermaw, argent = fx.model.byId[576], fx.model.byId[529]
local b = page.giversButton
ok(b ~= nil, "the faction page owns the givers button")

local function Tip()
    env.Fire(b, "OnEnter")
    local lines = {}
    for i, l in ipairs(env.tooltip.lines) do lines[i] = l end
    env.Fire(b, "OnLeave")
    return lines
end

local function Is(line, name)
    local r, g, bl = UI.Style.Color(name)
    return line.r == r and line.g == g and line.b == bl
end

page:Update(timbermaw, {})
eq(b.template, STRETCH); eq(b:GetHeight(), 22); eq(b:GetWidth(), 176); eq(b.text, "Add givers to route")
ok(b:IsShown() and b:IsEnabled(), "add: shown and active")
local lines = Tip()
eq(#lines, 2); eq(lines[1].left, "Add givers to route"); eq(lines[2].left, "1 giver to route")
ok(Is(lines[1], "gold") and Is(lines[2], "grey"), "gold verb, grey detail")

do
    local off = true
    ns.RouteMix = { Enabled = function() return not off end }
    page:Update(timbermaw, {})
    eq(b:IsEnabled(), false, "switched off: the button is inactive")
    eq(Tip()[2].left, "Rep givers are switched off on the Route page.", "with its reason in grey")
    env.Fire(b, "OnClick")
    eq(b.text, "Add givers to route", "a click chooses no faction")
    ns.RouteMix = nil
    page:Update(timbermaw, {})
    ok(b:IsEnabled(), "switched on again: active")
end

local track = page.trackButton
local pt = Point(b, "RIGHT")
ok(pt and pt[2] == track and pt[3] == "LEFT" and pt[4] == -Lay.NAV_GAP, "slot 2: NAV_GAP left of the Track button")

local function Right(f)
    local p = Point(f, "RIGHT") or Point(f, "TOPRIGHT")
    if p[2] == page then return Lay.WIDTH + p[4] end
    return Right(p[2]) + p[4] - p[2]:GetWidth()
end
local function Left(f) return Right(f) - f:GetWidth() end
local navRight = Lay.PAD + page.nav:GetWidth()
ok(Left(b) > navRight, "the givers button's left edge clears the arrows and Factions at 800 px: " .. Left(b) .. " vs " .. navRight)
ok(Right(b) + Lay.NAV_GAP <= Left(track) and Right(track) + Lay.NAV_GAP <= Left(page.questsButton), "the action buttons do not overlap each other or Quests")

for _, label in ipairs({ "Add givers to route", "Remove givers from route" }) do
    b:SetText(label)
    ok(not UI.IsCut(b:GetFontString(), 176), label .. ": not cut")
    ok(UI.TextWidth(b:GetFontString()) + 24 <= 176, label .. ": fits with the stretch padding")
end

page:Update(timbermaw, {})
env.Fire(b, "OnClick")
eq(b.text, "Remove givers from route", "the label flips at once, before any timer")
flush()
eq(P.added[1], "repgivers", "the click adds the faction's givers")
eq(R.RouteFactions()[1], 576)
eq(b.text, "Remove givers from route", "the label flips through the hub refresh")
ok(b:IsEnabled(), "remove: active")
lines = Tip()
eq(lines[1].left, "Remove givers from route"); ok(Is(lines[1], "gold"))
env.Fire(b, "OnClick")
flush()
eq(#R.RouteFactions(), 0, "the click removes the faction")
eq(b.text, "Add givers to route", "the label flips back")

R.AddFactionToRoute(576)
page:Update(timbermaw, {})
eq(b.text, "Remove givers from route", "chosen with nothing new to add still reads remove")
do
    ns.RouteMix = { Enabled = function() return false end }
    page:Update(timbermaw, {})
    ok(b:IsEnabled(), "chosen while the source is off: Remove stays active")
    lines = Tip()
    eq(#lines, 3, "and the tooltip gains a line"); eq(lines[3].left, "Rep givers are switched off on the Route page."); ok(Is(lines[3], "grey"))
    ns.RouteMix = nil
end
R.RemoveFactionFromRoute(576)
page:Update(timbermaw, {})

page:Update(argent, {})
ok(b:IsShown() and not b:IsEnabled(), "no giver stop: inactive")
lines = Tip()
eq(#lines, 2); eq(lines[2].left, "No quests to pick up now."); ok(Is(lines[2], "grey"))
env.Fire(b, "OnClick")
eq(#P.added, 2, "an inactive click adds nothing")

page:Update(timbermaw, {})
local realCombat = InCombatLockdown
_G.InCombatLockdown = function() return true end
lines = Tip()
eq(lines[#lines].left, "Runs after combat."); ok(Is(lines[#lines], "grey"))
_G.InCombatLockdown = realCombat

ns.RoutePlanner = nil
page:Update(timbermaw, {})
ok(not b:IsEnabled(), "no planner: inactive")
eq(Tip()[2].left, REASON_Q)
P.ready = false
ns.RoutePlanner = { Ready = function() return false end }
page:Update(timbermaw, {})
ok(not b:IsEnabled(), "planner not ready: inactive")
eq(Tip()[2].left, REASON_Q)
env.Fire(b, "OnClick")
eq(#R.RouteFactions(), 0, "an inactive click chooses nothing")

argent.faction.noQuests = true
page:Update(argent, {})
ok(not b:IsShown(), "hidden for a noQuests faction")
argent.faction.noQuests = nil

page:Update(timbermaw, {})
local acts = page.trackButton
ok(b:IsShown() and acts:IsShown(), "both slots shown together")
ns.RoutePlanner = { Ready = function() return true end, AddSources = function() end, StopDoneMany = function() end }
page:Update(timbermaw, {})
_G.InCombatLockdown = function() return true end
env.Fire(b, "OnClick")
eq(b.text, "Remove givers from route", "an add queued for after combat flips the label at once")
ok(R.RouteFactions()[1] == 576, "the choice is set at once")
_G.InCombatLockdown = realCombat
R.RemoveFactionFromRoute(576)

R.AddFactionToRoute(576)
ns.RoutePlanner = nil
page:Update(timbermaw, {})
eq(b.text, "Remove givers from route", "chosen with the planner missing still reads remove")
ok(b:IsEnabled(), "remove stays active without a planner")
eq(Tip()[2].left, "Takes this faction's givers off the route.")
ns.RoutePlanner = { Ready = function() return true end, AddSources = function() end, StopDoneMany = function() end }
ns.CharData("repFinder").routeFactions = {}
ns.Hub.Refresh(); flush()
eq(b.text, "Add givers to route", "the planner unchoosing the faction brings the label back after the refresh")

local unlocatedFm = { faction = { id = 529, name = "Argent Dawn" }, standing = argent.standing, recs = {}, groups = { zones = { { name = "Z", quests = {
    { id = 900, name = "Lost", level = 20, canStart = true, giver = { name = "Nowhere", zone = "Other" } } } } }, repeatable = {}, later = {} } }
page:Update(unlocatedFm, {})
ok(not b:IsEnabled(), "only unlocated givers: inactive")
eq(Tip()[2].left, "No map location known.", "the reason names the missing location")

_G.Questie = { started = true }
local plans = 0
local realStops = R.GiverStops
R.GiverStops = function(...) if debug.getinfo(2, "f").func == R.GiverPlan then plans = plans + 1 end return realStops(...) end
page:Update(timbermaw, {}); page:Update(timbermaw, {}); ns.Hub.Refresh(); flush()
eq(plans, 1, "the giver stops are computed once per model")
local rebuilt = setmetatable({}, { __index = timbermaw })
page:Update(rebuilt, {})
eq(plans, 2, "a rebuilt model computes them again")
_G.Questie = nil
plans = 0
local fresh = setmetatable({}, { __index = timbermaw })
page:Update(fresh, {}); page:Update(fresh, {})
eq(plans, 4, "nothing is kept while Questie is not ready: the button and the mark control each compute")
R.GiverStops = realStops
fx.Done()

local nt = Build({ planner = "ready" })
local ntPage = nt.win.page
ntPage:Update(nt.model.byId[576], {})
local nb = ntPage.giversButton
ok(not ntPage.trackButton:IsShown() and nb:IsShown(), "Track hidden, givers shown")
local np = Point(nb, "RIGHT")
ok(np and np[2] == ntPage.questsButton and np[3] == "LEFT" and np[4] == -nt.R.UI.Layout.NAV_GAP, "Track hidden: NAV_GAP left of Quests")
nt.Done()
