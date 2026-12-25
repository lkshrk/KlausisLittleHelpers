local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local errors = {}
_G.geterrorhandler = function() return function(e) errors[#errors + 1] = tostring(e) end end
_G.UISpecialFrames = {}
ns.LABEL = "Klausi's Little Helpers"
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ZoneHeader", "EmptyState", "Window", "Menu" }) do addon("Core/UI/" .. f .. ".lua") end
local HF = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))()
local fx = HF.Install()
local Hub = ns.Hub

local function Recorder(id, group)
    local rec = { builds = {}, shows = {}, refreshes = {}, hides = 0, onShows = 0, buildHides = 0 }
    rec.section = {
        id = id, group = group, order = 10, title = id:upper(),
        build = function(host, width, height)
            rec.builds[#rec.builds + 1] = { host = host, width = width, height = height }
            if rec.failBuild then error("build " .. id .. " failed") end
            local page = CreateFrame("Frame", nil, host)
            page:SetAllPoints(host)
            page:SetSize(width, height)
            page:HookScript("OnHide", function() rec.hides = rec.hides + 1 end)
            page:HookScript("OnShow", function() rec.onShows = rec.onShows + 1 end)
            if rec.failHide then page:HookScript("OnHide", function() error("page OnHide failed") end) end
            rec.page = page
            rec.buildHides = rec.hides
            return page
        end,
        show = function(page, target)
            rec.shows[#rec.shows + 1] = { page = page, target = target }
            if rec.failShow then error("show " .. id .. " failed") end
        end,
    }
    return rec
end

local a = Recorder("a", "start")
local b = Recorder("b", "quests")
fx.Register(a.section, "OwnerA")
fx.Register(b.section, "OwnerB")

eq(fx.Frame(), nil, "no window before the first Open")
eq(Hub.Current(), nil); eq(Hub.IsShown(), false)
eq(fx.Open("nope"), false, "an unknown section does not open")
eq(fx.Frame(), nil, "visibility is checked before the window is built")
local c = Recorder("c", "tools")
c.failBuild = true
fx.Register(c.section, "OwnerC")
eq(fx.Open("c"), false, "a failing first build does not open")
eq(fx.Frame(), nil, "and leaves Frame() nil"); eq(Hub.Current(), nil); eq(#errors, 1)

eq(fx.Open("a"), true)
local win = fx.Frame()
ok(win ~= nil, "Open builds the window")
eq(win:GetName(), "KLHHubWindow")
eq(win:GetWidth(), 950); eq(win:GetHeight(), 496); eq(win:GetScale(), 1)
eq(win.titleBar.height, 26); eq(win.title.text, ns.LABEL)
eq(win:IsShown(), true); eq(Hub.IsShown(), true); eq(Hub.Current(), "a")
local host = win.pageHost
eq(host:GetWidth(), 800); eq(host:GetHeight(), 470)
local p, rel, rp, x, y = host:GetPoint(1)
eq(p, "TOPLEFT"); eq(rel, win.body); eq(rp, "TOPLEFT"); eq(x, 150); eq(y, 0)
eq(win.rail:GetWidth(), 150); eq(win.rail:GetHeight(), 470)
local rp1, _, _, rx = win.rail:GetPoint(1)
eq(rp1, "TOPLEFT"); eq(rx, 0)
local hp, hrel, _, hx, hy = win.rail:GetParent():GetPoint(1)
eq(hp, "TOPLEFT"); eq(hrel, win.body); eq(hx, 0); eq(hy, 0)
eq(#_G.UISpecialFrames, 0, "Escape stays the window's own")
eq(#a.builds, 1); eq(a.builds[1].host, host); eq(a.builds[1].width, 800); eq(a.builds[1].height, 470)
eq(#a.shows, 1); eq(a.shows[1].page, a.page); eq(a.shows[1].target, nil)
eq(ns.CharData("hub").section, "a", "the last page is saved")
eq(a.page:IsShown(), true)
eq(a.onShows, 1, "the very first open fires the page's OnShow once")
eq(a.hides, 0)


eq(fx.Open("b", { faction = 1 }), true)
eq(a.page:IsShown(), false, "switching hides the previous page")
eq(b.page:IsShown(), true); eq(b.shows[1].target.faction, 1, "the target reaches show")
eq(Hub.Current(), "b"); eq(ns.CharData("hub").section, "b")
eq(b.onShows, 1, "a page built while the hub shows fires OnShow once")
eq(b.hides, 0, "and no OnHide"); eq(b.buildHides, 0, "no OnHide during the build")
eq(a.hides, 1, "the previous page's OnHide runs once")
eq(fx.Open("a"), true)
eq(#a.builds, 1, "a page is built once"); eq(#a.shows, 2, "reopening runs show again")

Hub.Toggle("b")
eq(Hub.Current(), "b", "Toggle on another section switches"); eq(Hub.IsShown(), true)
Hub.Toggle("b")
eq(Hub.IsShown(), false, "Toggle on the current section hides"); eq(Hub.Current(), nil)
Hub.Toggle()
eq(Hub.Current(), "b", "Toggle with no id reopens the page used last")
Hub.Toggle()
eq(Hub.IsShown(), false, "and closes it again")
local bShows = b.onShows
win:Hide(); fx.Open("b")
eq(b.onShows, bShows + 1, "a reopen fires OnShow once")

local bShowCalls, bHides = #b.shows, b.hides
bShows = b.onShows
UIParent:Hide()
eq(b.page:IsShown(), false, "an ancestor hide hides the page")
eq(b.hides, bHides + 1)
UIParent:Show()
env.RunTimers()
eq(b.page:IsShown(), true, "the page comes back with the hub")
eq(b.onShows, bShows + 1, "its OnShow runs once"); eq(#b.shows, bShowCalls + 1, "show runs once")
eq(b.shows[#b.shows].target, nil); eq(b.hides, bHides + 1, "and OnHide ran once")
eq(Hub.Current(), "b")
Hub.Toggle("b")
eq(Hub.IsShown(), false, "Toggle still hides after an ancestor hide")
fx.Open("b")

a.hides, b.hides = 0, 0
win:Hide()
eq(b.page:IsShown(), false, "hiding the hub hides the current page")
eq(b.hides, 1, "the page's OnHide runs once")
eq(a.hides, 0)

env.RunTimers()
fx.Open("a")
local escapes = 0
a.section.onEscape = function(page) escapes = escapes + 1; ok(page == a.page); return true end
env.Fire(win, "OnKeyDown", "ESCAPE")
eq(escapes, 1); eq(Hub.IsShown(), true, "a handled Escape keeps the hub open")
env.RunTimers()
fx.Open("b")
env.Fire(win, "OnKeyDown", "ESCAPE")
eq(Hub.IsShown(), false, "Escape without onEscape hides the hub")
fx.Open("a")
a.section.onEscape = function() error("escape failed") end
local before = #errors
env.Fire(win, "OnKeyDown", "ESCAPE")
eq(Hub.IsShown(), false, "a failing onEscape counts as not handled")
eq(#errors, before + 1, "and reaches the error handler")
a.section.onEscape = nil
env.RunTimers()

ns.CharData("hub").section = "gone"
eq(fx.Open(), true)
eq(Hub.Current(), "a", "a stale last page opens the first page")
win:Hide()
local groupB = b.section.group
b.section.group, ns.CharData("hub").section = "settings", "b"
eq(fx.Open(), true)
eq(Hub.Current(), "a", "a saved settings page opens the first page")
b.section.group = groupB
ns.CharData("hub").section, c.failBuild = "c", true
win:Hide()
eq(fx.Open(), true, "a last page that fails to build falls back to the first page")
eq(Hub.Current(), "a")
fx.Open("a")
fx.SetRunning("OwnerB", false)
local printedBefore = #fx.calls.printed
eq(fx.Open("b"), false, "a section whose owner is off does not open")
eq(#fx.calls.printed, printedBefore + 1, "and says so once")
eq(fx.calls.printed[#fx.calls.printed], b.section.title .. " is not available.")
eq(Hub.HasSection("b"), false, "HasSection is false for a section whose owner is off")
eq(Hub.HasSection("a"), true, "and true for a listed one"); eq(Hub.HasSection("nope"), false, "and false for an unknown id")
eq(fx.Open("nope"), false); eq(#fx.calls.printed, printedBefore + 1, "an unknown section stays silent")
eq(Hub.Current(), "a"); eq(a.page:IsShown(), true)
fx.SetRunning("OwnerB", true)

before = #errors
local aHides, aOnShows, aShows = a.hides, a.onShows, #a.shows
eq(fx.Open("c"), false, "a failing build does not open")
eq(#errors, before + 1, "the build error reaches the error handler")
eq(Hub.Current(), "a"); eq(a.page:IsShown(), true); eq(ns.CharData("hub").section, "a")
eq(a.hides, aHides + 1, "the old page's OnHide ran once more"); eq(a.onShows, aOnShows + 1, "and its OnShow once more")
eq(#a.shows, aShows + 1, "its show ran again"); eq(a.shows[#a.shows].target, nil)
c.failBuild = false
local d = Recorder("d", "tools")
d.failShow = true
fx.Register(d.section, "OwnerD")
before = #errors
eq(fx.Open("d"), true, "a failing show still opens")
eq(#errors, before + 1)
eq(d.page:IsShown(), true); eq(a.page:IsShown(), false); eq(Hub.Current(), "d")
fx.Open("a")

env.RunTimers()
local refreshed = {}
a.section.refresh = function(page) refreshed[#refreshed + 1] = page end
a.section.count = function() return "7" end
b.section.count = function() error("count failed") end
local shows = #a.shows
local timers = #env.timers
Hub.Refresh(); Hub.Refresh()
eq(#env.timers, timers + 1, "Refresh coalesces to one timer")
before = #errors
env.RunTimers()
eq(#refreshed, 1); eq(refreshed[1], a.page, "refresh gets the current page")
eq(#a.shows, shows, "Refresh never runs show")
eq(#errors, before + 1, "a failing count reaches the error handler")
local function Line(id)
    for _, line in ipairs(win.rail.lines) do if line:IsShown() and line.id == id then return line end end
end
eq(Line("a").count.text, "7"); eq(Line("a").count:IsShown(), true)
eq(Line("b").count:IsShown(), false, "a failing count shows no count")
Hub.Refresh(); Hub.Drawn("a"); env.RunTimers()
eq(#refreshed, 1, "a section that drew itself after the request is not refreshed again")
Hub.Refresh(); Hub.Drawn("a"); Hub.Refresh(); env.RunTimers()
eq(#refreshed, 2, "a request after that draw refreshes it")
Hub.Refresh(); Hub.Drawn("b"); env.RunTimers()
eq(#refreshed, 3, "Drawn of another section does not skip the current one")
Hub.Refresh(); env.RunTimers()
eq(#refreshed, 4, "the mark lasts one refresh")
win:Hide()
timers = #env.timers
Hub.Refresh()
eq(#env.timers, timers, "Refresh while hidden queues nothing")
a.section.refresh, a.section.count, b.section.count = nil, nil, nil

fx.Open("a")
env.Fire(Line("b"), "OnClick")
eq(Hub.Current(), "b", "a rail click selects its section")

fx.Open("a")
fx.SetRunning("OwnerA", false)
Hub.Refresh(); env.RunTimers()
eq(Hub.Current(), "b", "a refresh after the current owner went off moves to the first visible section")
eq(a.page:IsShown(), false)
for _, key in ipairs({ "OwnerB", "OwnerC", "OwnerD" }) do fx.SetRunning(key, false) end
Hub.Refresh(); env.RunTimers()
eq(Hub.Current(), "helpers", "with only the core section left the hub stays on it")
for _, key in ipairs({ "OwnerA", "OwnerB", "OwnerC", "OwnerD" }) do fx.SetRunning(key, true) end

eq(Hub.OwnerOf("helpers"), nil); eq(Hub.OwnerOf("nope"), nil); eq(Hub.OwnerOf(nil), nil)
eq(Hub.OwnerOf("a"), "OwnerA", "a section knows the key it registered with")
local rep, two = Recorder("repProbe", "quests"), Recorder("twoB", "quests")
Hub.AddFeature({ key = "RepFinder", hub = { section = rep.section } })
Hub.AddFeature({ key = "TwoSections", hub = { section = Recorder("twoA", "quests").section } })
fx.Register(two.section, "TwoSections")
eq(Hub.OwnerOf("repProbe"), "RepFinder")
eq(Hub.OwnerOf("twoA"), "TwoSections"); eq(Hub.OwnerOf("twoB"), "TwoSections", "a feature with two sections owns both")
local errCount = #errors
fx.SetRunning("RepFinder", false)
eq(fx.Open("repProbe"), false, "a section whose owner is off cannot open")
fx.SetRunning("RepFinder", true)
fx.Open("repProbe")
fx.SetRunning("RepFinder", false); Hub.Refresh(); env.RunTimers()
eq(Hub.Current(), "a", "the hub falls back to the first page left when the owner stops")
fx.SetRunning("RepFinder", true)
eq(Hub.OwnerOf("repProbe"), "RepFinder", "the owner survives a disable and enable")
fx.Open("repProbe")
eq(#errors, errCount, "no error reached the handler")

local e = Recorder("e", "tools")
e.failHide = true
fx.Register(e.section, "OwnerE")
fx.Open("e")
local hid = pcall(win.Hide, win)
ok(not hid, "the page's own OnHide error surfaces")
eq(e.page:IsShown(), false, "a failing page OnHide still leaves the page hidden")
eq(Hub.IsShown(), false)
eq(fx.Open("e"), true); eq(e.page:IsShown(), true)
pcall(win.Hide, win)
e.failHide = false

fx.Probe()
fx.Open("a")
local runLine = win.rail.runLines[1]
ok(runLine and runLine:IsShown(), "a running entry draws a running line")
fx.SetRunning("Probe", false)
fx.Open("a")
eq(runLine:IsShown(), false, "a feature that is off has no running line")
fx.SetRunning("Probe", true)
fx.SetFailed("Probe", true)
fx.Open("a")
eq(runLine:IsShown(), false, "a feature whose enable failed has no running line")
fx.SetFailed("Probe", false)
fx.SetRunning("Probe", true)
fx.SetFailed("OwnerA", true)
fx.Open("helpers")
local seen = false
for _, sec in ipairs(Hub.Sections()) do if sec.id == "a" then seen = true end end
eq(seen, false, "a feature whose enable failed has no section")
fx.SetFailed("OwnerA", false)

fx.SetRunning("Probe", false)
Hub.AddFeature({ key = "RunPlain", title = "RunPlain", hub = { helper = false, running = function() return { text = "No section" } end } })
Hub.AddFeature({ key = "RunRep", title = "RunRep", hub = { helper = false, running = function() return { text = "To b", section = "b", target = { faction = 7 } } end } })
fx.Open("a")
local ran = {}
for _, line in ipairs(win.rail.runLines) do if line:IsShown() then ran[#ran + 1] = line end end
eq(#ran, 2, "two running entries")
env.Fire(ran[1], "OnClick")
eq(Hub.Current(), "helpers", "a running entry with no section opens Tracking")
env.Fire(ran[2], "OnClick")
eq(Hub.Current(), "b", "a running entry opens its section")
eq(b.shows[#b.shows].target.faction, 7, "with its target")
do
    local title
    for _, sec in ipairs(Hub.Sections()) do if sec.id == "b" then title = sec.title end end
    Hub.AddFeature({ key = "RunSame", title = "RunSame", hub = { helper = false, running = function() return { text = title, section = "b" } end } })
    fx.Open("a")
    eq(#Hub.Running(), 3, "the entry still runs, for Tracking")
    local shown = 0
    for _, line in ipairs(win.rail.runLines) do if line:IsShown() then shown = shown + 1 end end
    eq(shown, 2, "the rail leaves out a running entry that only repeats its own section line")
end
fx.SetRunning("Probe", true)

ns.GetSettings("Hub").windowPoint = { "TOPLEFT", "TOPLEFT", 40, -60 }
Hub.RestorePosition()
local wp, wrel, wrp, wx, wy = win:GetPoint(1)
eq(wp, "TOPLEFT"); eq(wrel, UIParent); eq(wrp, "TOPLEFT"); eq(wx, 40); eq(wy, -60)

local callbacks = {}
local fakeDB = { RegisterCallback = function(_, event, fn) callbacks[event] = fn end }
_G.LibStub = function(name)
    if name == "AceDBOptions-3.0" then return { GetOptionsTable = function() return {} end } end
end
ns.GetDB = function() return fakeDB end
ns.features, ns.featureOrder = {}, {}
ns.NotifyOptionsChanged = function() end
addon("Core/Options.lua")
ns.RegisterOptions()
local restores = 0
local realRestore = Hub.RestorePosition
Hub.RestorePosition = function() restores = restores + 1; realRestore() end
callbacks.OnProfileChanged()
eq(restores, 1, "a profile swap restores the hub position")
Hub.RestorePosition = realRestore

do
    fx.SetRunning("OwnerA", true); fx.Open("a")
    local featureOptions, options = {}, {}
    ns.OpenFeatureOptions = function(key) featureOptions[#featureOptions + 1] = key end
    ns.OpenOptions = function(...) options[#options + 1] = { ... } end
    ok(win.settings:IsShown(), "the title-bar gear shows")
    env.Fire(win.settings, "OnEnter")
    ok(GameTooltip:IsOwned(win.settings), "the gear shows its tooltip")
    env.Fire(win.settings, "OnHide")
    eq(GameTooltip:IsShown() and true or false, false, "hiding the gear hides its tooltip")
    env.Fire(win.settings, "OnClick")
    eq(featureOptions[#featureOptions], "OwnerA", "it opens the settings of the page's feature")
    fx.Open("helpers"); env.Fire(win.settings, "OnClick")
    eq(options[#options][1], "tracking", "the Tracking page names its shared settings page")
end

env.Restore()
