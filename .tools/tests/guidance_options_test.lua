local TT = dofile(".tools/tests/tomtom_stub.lua")

local saved = {}
for _, k in ipairs({ "TomTom", "C_AddOns", "ShortestPathForever", "C_Map", "C_SuperTrack", "UiMapPoint", "CreateFrame",
    "GetBuildInfo", "geterrorhandler", "LibStub", "KLH", "StaticPopup_Show" }) do
    saved[k] = { rawget(_G, k) }
end

_G.GetBuildInfo = function() return "1.60.1", "71037", "", 16001 end
_G.geterrorhandler = function() return function(e) error(e, 0) end end
local callbacks = {}
local fakeDB = { char = {}, global = {}, profile = { features = {} },
    RegisterCallback = function(_, event, fn) callbacks[event] = fn end }
_G.LibStub = function(name)
    if name == "AceDB-3.0" then return { New = function() return fakeDB end } end
    if name == "AceDBOptions-3.0" then return { GetOptionsTable = function() return {} end } end
end
_G.StaticPopup_Show = function() end
local frames = {}
_G.CreateFrame = function()
    local f = { RegisterEvent = function() end, UnregisterEvent = function() end,
        SetScript = function(self, name, fn) self[name] = fn end }
    frames[#frames + 1] = f
    return f
end
_G.C_AddOns = { IsAddOnLoaded = function() return false end, GetAddOnMetadata = function() return "v4.5.0-release" end }
_G.C_Map = { SetUserWaypoint = function() end, GetUserWaypoint = function() end, HasUserWaypoint = function() end,
    ClearUserWaypoint = function() end, CanSetUserWaypointOnMap = function() return true end }
_G.UiMapPoint = { CreateFromCoordinates = function() return {} end }
_G.C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end, IsSuperTrackingUserWaypoint = function() return false end }
_G.TomTom, _G.ShortestPathForever = nil, nil

ns.UI = { Defer = function(_, fn) fn() end }
addon("Core/Core.lua")
addon("Core/Options.lua")
addon("Core/Waypoints.lua")
addon("Core/Guidance/TomTom.lua")
addon("Core/Guidance/ShortestPath.lua")
addon("Core/Guidance/Game.lua")
addon("Core/Guidance/EllesmereUI.lua")
addon("Features/Guidance/Guidance.lua")
local Wp = ns.Waypoints
local spec = ns.features.Guidance

local loader = frames[1]
loader.OnEvent(loader, "ADDON_LOADED", "KlausisLittleHelpers")
local notified = 0
ns.NotifyOptionsChanged = function() notified = notified + 1 end
local profile
local function Profile(values)
    fakeDB.profile.features.Guidance = values
    profile = ns.GetSettings("Guidance")
end

ok(spec ~= nil, "registers on Forever")
eq(spec.key, "Guidance"); eq(spec.title, "Waypoints"); eq(spec.page, "general"); eq(spec.pageOrder, 1); ok(spec.alwaysOn, "always on")
eq(spec.defaults.provider, "auto")
do
    local using = ns.Waypoints.Provider()
    eq(spec.current(), using and using.label, "feature pages name the provider in use")
    local marks = spec.options().routeMarks
    eq(marks.type, "select"); eq(marks.name, "Route Waypoints"); eq(marks.arg.feature, "TurnInRoute"); eq(marks.arg.key, "waypoints")
    ok(spec.options().provider.order < marks.order, "the tool choice comes first")
end
eq(spec.optional[1], "TomTom"); eq(spec.optional[2], "ShortestPathForever"); eq(spec.optional[3], "EllesmereUIQoL")
eq(spec.help, "What shows KLH's waypoints and arrow for the Route, Reputation and Library Books, and how a route treats the waypoints already set.")
eq(ns.FEATURE_CLIENTS.Guidance, "forever", "Core.lua lists it for Forever only")
eq(ns.ClientAllows("Guidance", false), false, "retail hides it")

local function Fresh(values)
    Profile(values or {})
    return spec.options(profile).provider
end
local opt = Fresh()
eq(opt.type, "select")
eq(opt.get(), "auto", "the default is automatic")

local function Values() return opt.values() end
local v = Values()
local n = 0
for _ in pairs(v) do n = n + 1 end
eq(n, 5, "automatic and four providers")
eq(v.auto, "Automatic")
eq(v.tomtom, "TomTom (not installed)")
eq(v.shortestpath, "Shortest Path (not installed)")
eq(v.ellesmereui, "EllesmereUI arrow (not installed)")
eq(v.game, "Game waypoint", "the game provider is available")
local order = opt.sorting()
eq(order[1], "auto"); eq(order[2], "tomtom"); eq(order[5], "game")

local changes = 0
local realChanged = Wp.ProviderChanged
Wp.ProviderChanged = function() changes = changes + 1; return realChanged() end
local seen = {}
Wp.OnProviderChanged("test", function(old, new) seen[#seen + 1] = { old = old and old.key, new = new and new.key } end)
loader.OnEvent(loader, "PLAYER_LOGIN")
eq(changes, 1, "logging in runs enable, which seeds the first resolution"); eq(#seen, 0, "seeding notifies nobody")

opt.set(nil, "tomtom")
eq(profile.provider, "auto", "an unavailable provider is refused")
eq(changes, 1, "a refused choice announces nothing")
opt.set(nil, "game")
eq(profile.provider, "game"); eq(changes, 2, "a choice announces once")
eq(Wp.Provider().key, "game")
opt.set(nil, "game")
eq(changes, 2, "choosing the selected provider announces nothing")

_G.C_AddOns.IsAddOnLoaded = function() return true end
_G.TomTom = TT({ AddWaypoint = function() return {} end })
opt = spec.options(profile).provider
eq(Values().tomtom, "TomTom", "an installed provider has its plain label")
_G.C_AddOns.GetAddOnMetadata = function() return "v4.3.12" end
v = Values()
eq(v.tomtom, "TomTom (not available)", "an old TomTom is present but unusable")
ok(opt.desc():find("Update TomTom to 4.4.0 or newer.", 1, true), "desc carries the provider's own reason")
opt.set(nil, "tomtom")
eq(profile.provider, "game", "an old TomTom is refused too")
_G.C_AddOns.GetAddOnMetadata = function() return nil end
v = Values()
eq(v.tomtom, "TomTom (not available)", "TomTom without a readable version is not 'not installed'")
ok(not opt.desc():find("Install TomTom", 1, true), "and its reason does not say install")
_G.C_AddOns.GetAddOnMetadata = function() return "v4.5.0-release" end

changes = 0
opt.set(nil, "tomtom")
eq(profile.provider, "tomtom"); eq(changes, 1)
eq(#seen, 1, "owners hear the change"); eq(seen[1].old, "game"); eq(seen[1].new, "tomtom")
eq(notified > 0, true, "the page is asked to rebuild so the description follows")
opt.set(nil, "tomtom")
eq(changes, 1, "choosing it again announces nothing"); eq(#seen, 1)

_G.ShortestPathForever = { API = { version = 1 } }
v = Values()
eq(v.shortestpath, "Shortest Path (not available)", "an old Shortest Path API is present but unusable")
_G.ShortestPathForever = nil
eq(Values().shortestpath, "Shortest Path (not installed)")

_G.TomTom = nil
_G.C_AddOns.IsAddOnLoaded = function() return false end
opt = spec.options(profile).provider
eq(Values().tomtom, "TomTom (not installed)", "no TomTom table reads not installed")
local desc = opt.desc()
ok(desc:find("TomTom is not available; using Game waypoint.", 1, true), "fallback text names the resolved provider")
ok(desc:find("Install TomTom.", 1, true), "desc lists the missing reason")
eq(opt.get(), "tomtom", "the saved choice stays shown")
Profile({ provider = "game" })
ok(not spec.options(profile).provider.desc():find("is not available; using", 1, true), "no fallback line while it holds")

_G.C_AddOns.IsAddOnLoaded = function(name) return name == "EllesmereUIQoL" end
eq(Values().ellesmereui, "EllesmereUI arrow", "the arrow provider is plain once its addon loads")
_G.C_AddOns.IsAddOnLoaded = function() return false end

changes = 0
Profile({ provider = "game" })
callbacks.OnProfileChanged()
eq(changes, 1, "a profile switch through the options wiring announces the change")
eq(Wp.Provider().key, "game", "the new profile resolves game")
Profile({})
callbacks.OnProfileReset()
eq(changes, 2); eq(spec.options(profile).provider.get(), "auto", "a reset returns to automatic")

Wp.ProviderChanged = realChanged
local getSettings = ns.GetSettings
ns.GetSettings = nil
eq((Wp.Chosen()), "auto", "without the feature the choice is automatic")
eq(Wp.Provider().key, "game", "and the only available provider is the game waypoint")
ns.GetSettings = getSettings

for k, val in pairs(saved) do _G[k] = val[1] end
