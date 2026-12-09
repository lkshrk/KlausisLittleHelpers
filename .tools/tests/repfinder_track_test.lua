local Build = setfenv(assert(loadfile(".tools/tests/repfinder_window_fixture.lua")), getfenv(1))()
local STRETCH = "UIMenuButtonStretchTemplate"

local function Point(f, name)
    for _, p in ipairs(f.points) do if p[1] == name then return p end end
end

local fx = Build({ tracker = "start" })
local R, ns, win, env, T = fx.R, fx.ns, fx.win, fx.env, fx.tracker
local UI, Lay = ns.UI, R.UI.Layout
local page = win.page
local argent, timbermaw = fx.model.byId[529], fx.model.byId[576]
local flush = function() env.RunTimers(1) end

local redraws, renders = 0, 0
local redraw, render = R.Redraw, R.Render
R.Redraw = function(...) redraws = redraws + 1; if redraw then return redraw(...) end end
R.Render = function(...) renders = renders + 1; if render then return render(...) end end

local b = page.trackButton
ok(b ~= nil, "the faction page owns the track button")

local function Tip()
    env.Fire(b, "OnEnter")
    local lines = {}
    for i, l in ipairs(env.tooltip.lines) do lines[i] = l end
    env.Fire(b, "OnLeave")
    return lines
end

local function Shape(detail, what)
    local lines = Tip()
    eq(#lines, 2, what .. ": two lines")
    eq(lines[1].left, "Track this faction", what)
    eq(lines[2].left, detail, what)
    local function Is(line, name)
        local r, g, bl = UI.Style.Color(name)
        return line.r == r and line.g == g and line.b == bl
    end
    ok(Is(lines[1], "gold"), what .. ": gold verb")
    ok(Is(lines[2], "grey"), what .. ": grey detail")
    return lines
end

eq(R.TrackState(529), "start", "no session: start one")
T.session = { faction = 576 }
eq(R.TrackState(529), "switch", "a session on another faction switches")
eq(R.TrackState(576), "tracking")
T.session.paused = true
eq(R.TrackState(576), "tracking", "paused still tracks")
T.session = {}
eq(R.TrackState(529), "switch", "a session with no faction yet switches (the click pins this one)")
T.session = nil
local realRunning = ns.IsRunning
ns.IsRunning = function(key) return key ~= "RepTracker" and realRunning(key) end
eq(R.TrackState(529), "none", "a Rep Tracker that is not running")
ns.IsRunning = realRunning
local realFailed = ns.EnableFailed
ns.EnableFailed = function(key) return key == "RepTracker" or realFailed(key) end
eq(R.TrackState(529), "none", "a Rep Tracker whose enable failed")
ns.EnableFailed = realFailed
ns.RepTracker = nil
eq(R.TrackState(529), "none", "no Rep Tracker at all")
page:Update(argent, {})
eq(b:IsShown(), false, "hidden for none")
ns.RepTracker = T.RT

page:Update(argent, {})
eq(b.template, STRETCH); eq(b:GetHeight(), 22); eq(b:GetWidth(), 128); eq(b.text, "Track this faction")
local label = b:GetFontString()
ok(not UI.IsCut(label, 128), "the label is not cut")
ok(UI.TextWidth(label) + 24 <= 128, "the label plus the stretch padding fits the width")
ok(b:IsShown() and b:IsEnabled(), "start: shown and active")
Shape("Starts a reputation session for Argent Dawn.", "start")
local quests = page.questsButton
local pt = Point(b, "RIGHT")
ok(pt and pt[2] == quests and pt[3] == "LEFT" and pt[4] == -Lay.NAV_GAP and pt[5] == 0, "right edge NAV_GAP left of Quests")

T.session = { faction = 576 }
page:Update(argent, {})
ok(b:IsEnabled(), "switch: active")
Shape("The running session switches to Argent Dawn.", "switch")
page:Update(timbermaw, {})
ok(not b:IsEnabled(), "tracking: inactive")
Shape("Already tracking Timbermaw Hold.", "tracking")

T.session = {}
page:Update(argent, {})
ok(b:IsEnabled(), "a session with no faction: active")
Shape("The running session switches to Argent Dawn.", "no faction yet")
env.Fire(b, "OnClick")
eq(#T.tracked, 1); eq(T.tracked[1], 529, "the click pins this faction on the running session")
eq(T.session.faction, 529); eq(T.session.manual, true, "a pinned faction is manual")
T.tracked = {}

T.session = nil
page:Update(argent, {})
env.Fire(b, "OnClick")
eq(#T.tracked, 1); eq(T.tracked[1], 529, "one RT.Track call with the faction id")
eq(T.started, 1, "a click without a session starts one")
ok(not b:IsEnabled(), "the button is inactive right after the click")
flush()
eq(#T.tracked, 1)

redraws, renders = 0, 0
T.RT.MODE.stop()
flush()
ok(b:IsEnabled() and b:IsShown(), "the watcher's stop re-enables the button through the hub refresh alone")
eq(redraws, 0, "no Rep Finder redraw"); eq(renders, 0, "no Rep Finder render")

T.RT.Track(576)
flush()
ok(b:IsEnabled(), "a session on another faction: switch")
T.RT.SetFaction(529)
flush()
ok(not b:IsEnabled(), "the watcher's faction menu relabels the page to tracking")
eq(redraws, 0, "no Rep Finder redraw"); eq(renders, 0, "no Rep Finder render")

local first, second = CreateFrame("Button", nil, page.nav), CreateFrame("Button", nil, page.nav)
local hideFirst = false
function first:Refresh() self:SetShown(not hideFirst) end
function second:Refresh() self:Show() end
local acts = R.UI.PageActions(page.nav, quests)
acts:Add("b", second, 2); acts:Add("a", first, 1)
acts:Refresh(argent)
eq(Point(first, "RIGHT")[2], quests); eq(Point(first, "RIGHT")[4], -Lay.NAV_GAP)
eq(Point(second, "RIGHT")[2], first); eq(Point(second, "RIGHT")[3], "LEFT"); eq(Point(second, "RIGHT")[4], -Lay.NAV_GAP)
hideFirst = true
acts:Refresh(argent)
eq(Point(second, "RIGHT")[2], quests, "a hidden slot takes no room")
fx.Done()
