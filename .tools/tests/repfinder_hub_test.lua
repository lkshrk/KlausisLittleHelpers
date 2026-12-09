local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
local env, h, HF, R = S.env, S.h, S.HF, S.R
local Hub = ns.Hub

ns.Data.RepQuestFixes = {}
S.spec.enable({})
ok(Hub.HasSection("reputation"), "the Rep Finder registers its hub section")
eq(R.HubSection.id, "reputation"); eq(R.HubSection.group, "track"); eq(R.HubSection.order, 10); eq(R.HubSection.title, "Reputation")
eq(R.HubSection.count, R.HubCount)

local starts, builds = 0, 0
local realStart, realBuild = R.StartIndex, R.BuildModel
R.StartIndex = function(...) starts = starts + 1; return realStart(...) end
R.BuildModel = function(...) builds = builds + 1; return realBuild(...) end
eq(R.HubCount(), nil, "no rail count before the first open")
HF.SetRunning("RepFinder", false)
R.Toggle()
eq(Hub.Frame(), nil, "a Rep Finder that is off opens nothing")
HF.SetRunning("RepFinder", true)
HF.Open(HF.Other())
local hub = Hub.Frame()
eq(Hub.Current(), "other"); eq(R.window, nil, "a rail draw builds no Rep Finder page")
eq(starts, 0, "a rail draw starts no index"); eq(builds, 0, "and builds no model"); eq(R.HubCount(), nil)

local realCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, ...)
    local f = realCreate(kind, name, parent, ...)
    if parent == hub.pageHost then
        local hook = f.HookScript
        f.hookOnly = {}
        -- The client may keep a HookScript-only handler out of GetScript; model that, so a hooked OnHide never runs.
        f.HookScript = function(self, script, fn)
            if script == "OnHide" then f.hookOnly[#f.hookOnly + 1] = fn; return end
            return hook(self, script, fn)
        end
    end
    return f
end
R.Toggle()
_G.CreateFrame = realCreate
local win = R.window
eq(#win.hookOnly, 0, "the page sets its OnHide with SetScript, so the hub's wrapper finds it")
eq(hub.shown, true, "the hub stays shown"); eq(Hub.Current(), "reputation", "and switches to Reputation")
eq(win:GetName(), nil, "the page is unnamed"); eq(win.parent, hub.pageHost, "and lives in the page host")
eq(win.width, 800, "the Dungeon Journal's width"); eq(win.height, 470, "and its body height"); eq(win.body, win)
eq(win.RestorePosition, nil, "the hub owns the position")
eq(hub.settings, nil, "no title gear"); eq(win.settings, nil, "no gear on the page")
eq(R.building, true, "opening Reputation starts the index"); eq(win.model.indexing, true, "the model built meanwhile says the index is building")
eq(win.model.loading, nil, "and keeps the page's own loading state")
local factions = ns.UI.Panel(hub.pageHost, { slot = { 6, 6, 2, 4 }, title = "Factions", scroll = true })
Hub.Open("today"); eq(Hub.Current(), "today")
R.UI.FillHubFactions(factions)
eq(factions.empty.heading:GetText(), "Loading factions...", "the Factions panel says the index is building")
eq(R.HubCell().detail, "Loading quests", "the cell says so too"); eq(R.HubCell().detail2, nil)
eq(S.spec.hub.helper.state(), "Loading quests", "and the helper state")
local indexRefreshes, realRefresh = 0, Hub.Refresh
Hub.Refresh = function(...) indexRefreshes = indexRefreshes + 1; return realRefresh(...) end
builds = 0
h.Flush()
Hub.Refresh = realRefresh
eq(R.building, false, "the index is built")
eq(builds, 1, "the index done with Today current builds the model once in the background")
eq(indexRefreshes, 1, "and refreshes the hub once")
R.UI.FillHubFactions(factions)
eq(factions.empty:IsShown(), false, "the factions appear"); ok(#factions.rows > 0)
factions:Hide()
Hub.Open("reputation")
h.Flush()
ok(win.model and win.model.byId[576], "the index build renders the model")
eq(win.model.indexing, nil, "a real model is no longer indexing")

local queued = #env.timers
R.Render(); eq(#env.timers, queued + 1, "a render queues one hub refresh"); h.Flush()
local available = win.model.available
win.model.available = 3; eq(R.HubCount(), "3", "the rail counts quests to pick up")
win.model.available = 0; eq(R.HubCount(), nil, "and shows nothing without any")
win.model.available = available

local opened, closed = 0, 0
local realOpened, realClosed = R.SelectionOpened, R.SelectionClosed
R.SelectionOpened = function() opened = opened + 1; return realOpened() end
R.SelectionClosed = function() closed = closed + 1; return realClosed() end
local function Expiries()
    local n = 0
    for _, t in ipairs(env.timers) do if t.delay == 300 then n = n + 1 end end
    return n
end
local trail = { "sentinel" }
local function Look()
    R.SetSearch("timber"); R.OpenFaction(576); R.view.trail = trail; R.Redraw()
    opened, closed, builds = 0, 0, 0
end
local function Kept(what)
    eq(R.view.search, "timber", what .. " keeps the search"); eq(R.view.faction, 576, what .. " keeps the faction")
    eq(R.view.trail, trail, what .. " keeps the trail"); eq(opened, 0, what .. " is no reopen"); eq(closed, 0, what .. " is no close")
    eq(Expiries(), 0, what .. " schedules no expiry"); eq(win:IsShown(), true, what .. " shows the page again")
end

Look()
Hub.Open("reputation")
eq(builds, 0, "selecting the shown section again redraws without a rebuild"); Kept("selecting the shown section again")

local spied = R.BuildModel
R.BuildModel = function() error("Questie/Database/QuestieDB.lua:9: boom", 0) end
R.Render(); S.caught = nil
R.BuildModel = spied
ok(win.model.notice, "a failed build shows a notice"); builds = 0
Hub.Open("reputation")
eq(builds, 1, "selecting the shown section on a notice retries the build"); eq(win.model.loading, false)
R.BuildModel = function() return { factions = {}, byId = {}, available = 0, questsUnavailable = "Loading" } end
R.Render(); R.BuildModel = spied; builds = 0
Hub.Open("reputation")
eq(builds, 1, "and so it does on the loading model"); R.Render(); h.Flush()

Look()
UIParent:Hide()
eq(win:IsShown(), false, "an ancestor hide hides the page")
local hiddenTimers = #env.timers
env.FireEvent("UPDATE_FACTION"); eq(#env.timers, hiddenTimers, "no refresh while the page is hidden")
UIParent:Show(); h.Flush()
eq(builds, 1, "the reshow after an ancestor hide renders once"); Kept("an ancestor hide")

Look()
local caught = S.caught
HF.Register({ id = "broken", group = "tools", order = 60, title = "Broken", build = function() error("broken build") end, show = function() end })
eq(Hub.Open("broken"), false, "a failing build does not open")
ok(S.caught ~= caught, "and reports its error"); S.caught = nil
h.Flush()
eq(Hub.Current(), "reputation"); eq(builds, 1, "the page comes back with one render"); Kept("another section's failed build")

R.OpenFaction(2747); R.view.expanded = { [119] = true }; R.Redraw()
local draws, realDraw = 0, win.Render
win.Render = function(...) draws = draws + 1; return realDraw(...) end
builds = 0
Hub.Open("reputation", { faction = 576 })
win.Render = realDraw
eq(R.view.faction, 576, "a deep link opens the faction"); eq(win.page.shown, true); eq(win.page.fm.faction.id, 576)
eq(next(R.view.expanded), nil, "and resets the expanded chains"); eq(R.view.search, "timber", "and keeps the search")
eq(draws, 1, "one draw"); eq(builds, 0, "from the cached model")

Look()
R.Toggle()
eq(hub.shown, false); eq(win:IsShown(), false, "hiding the hub hides the page")
eq(closed, 1, "closing the hub closes the selection"); eq(Expiries(), 1, "and schedules one expiry")
h.Flush()
eq(R.view.faction, nil, "the expiry discards the view")
builds = 0
R.Toggle(); eq(opened, 1, "the reopen starts a new selection"); eq(R.view.search, nil, "without the search")
eq(builds, 1, "and renders after the hide")

Look()
HF.Open("other")
eq(closed, 1, "switching to another section closes the selection"); eq(Expiries(), 1)
HF.Open("reputation")
eq(opened, 1, "switching back reopens"); eq(R.view.search, nil, "without the search")
h.Flush()

Look()
HF.Register({ id = "fresh", group = "tools", order = 70, title = "Fresh", build = function(host, w, ht)
    local page = CreateFrame("Frame", nil, host)
    page:SetAllPoints(host); page:SetSize(w, ht)
    return page
end, show = function() end })
HF.Open("fresh")
h.Flush()
eq(closed, 1, "switching to a section built on the way closes the selection")
HF.Open("reputation")
eq(opened, 1); eq(R.view.search, nil, "switching back starts without the search")

do
    HF.Open("reputation"); h.Flush()
    local spec = S.spec.hub
    win.model.available = 4
    eq(R.HubCount(), "4"); eq(spec.helper.state(), "4 to pick up"); ok(spec.today())
    local startsBefore, ensures = starts, 0
    local realEnsure = ns.RepQuests and ns.RepQuests.Ensure
    if ns.RepQuests then ns.RepQuests.Ensure = function(...) ensures = ensures + 1; return realEnsure(...) end end

    HF.Open("other"); h.Flush()
    builds = 0
    local function Burst() env.FireEvent("BAG_UPDATE_DELAYED"); env.FireEvent("UPDATE_FACTION"); env.FireEvent("BAG_UPDATE_DELAYED") end
    local hubRefresh, refreshes = Hub.Refresh, 0
    Hub.Refresh = function(...) refreshes = refreshes + 1; return hubRefresh(...) end
    Burst()
    eq(R.HubCount(), "4", "while the rebuild is queued the hub reads the last model")
    refreshes = 0
    h.Flush()
    Hub.Refresh = hubRefresh
    eq(builds, 1, "a burst of events with the hub shown on another page rebuilds the model once")
    eq(refreshes, 1, "and the rebuild landing refreshes the hub once")
    eq(R.outdated, false, "which is current again")
    eq(starts, startsBefore, "without starting the index"); eq(ensures, 0)
    win.model.available = 4

    R.outdated = nil
    local index = R.index
    R.index = nil
    builds = 0
    Burst(); h.Flush()
    eq(builds, 0, "without an index nothing is rebuilt")
    eq(R.outdated, true, "the model is outdated")
    eq(R.HubCount(), "4", "the rail count keeps the last model while outdated")
    eq(spec.helper.state(), "4 to pick up", "so does the Helpers state"); ok(spec.today(), "and Today")
    ok(R.HubFactions(12), "and the Factions list"); eq(R.HubCell().value, "4 quests", "and the To pick up cell")
    eq(starts, startsBefore, "no index start from a hub function"); eq(ensures, 0)
    R.index = index

    Hub.Toggle(); eq(hub.shown, false)
    builds = 0
    Burst(); h.Flush()
    eq(builds, 0, "a hidden hub rebuilds nothing")
    R.Toggle(); h.Flush()
    eq(win.model ~= nil and R.outdated, false, "reopening the page renders and clears the flag")
    if ns.RepQuests then ns.RepQuests.Ensure = realEnsure end
end

do
    HF.Open("other"); h.Flush()
    builds = 0
    for _ = 1, 9 do
        env.FireEvent("BAG_UPDATE_DELAYED")
        env.RunTimers(0.5)
    end
    eq(builds, 0, "a stream of events for 4.5 seconds rebuilds nothing in the background yet")
    env.RunTimers(1)
    eq(builds, 1, "and one rebuild follows once the stream's window ends")
    env.RunTimers(20)
    eq(builds, 1, "with no more after the stream ends")
    env.FireEvent("UPDATE_FACTION"); env.RunTimers(4)
    eq(builds, 1, "a later event waits for its own 5 second window")
    env.RunTimers(1.5)
    eq(builds, 2)

    HF.Open("reputation"); h.Flush()
    builds = 0
    env.FireEvent("BAG_UPDATE_DELAYED"); env.RunTimers(0.4)
    eq(builds, 0, "the shown page still waits its half second")
    env.RunTimers(0.2)
    eq(builds, 1, "and refreshes then")
end

R.SelectionOpened, R.SelectionClosed = realOpened, realClosed
R.StartIndex, R.BuildModel = realStart, realBuild
S.Restore()
