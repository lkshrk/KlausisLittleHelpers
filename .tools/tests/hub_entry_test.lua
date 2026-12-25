local F = assert(loadfile(".tools/tests/frames.lua"))()
F.Install()
_G.geterrorhandler = function() return function(e) error(e, 0) end end
_G.UISpecialFrames = {}
_G.GetBuildInfo = function() return "1", "2", "3", 120001 end
local fakeDB = { char = {}, global = {}, profile = { features = {} } }
_G.LibStub = function(name) if name == "AceDB-3.0" then return { New = function() return fakeDB end } end end
addon("Core/Core.lua")
eq(ns.IS_FOREVER, false)
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ZoneHeader", "EmptyState", "Window", "Menu" }) do addon("Core/UI/" .. f .. ".lua") end
local HF = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))()
HF.Install()
ns.Print = function() end
addon("Core/Hub/Features.lua")

ns.RunCommand("")
eq(ns.Hub.Current(), "features", "the first /klh opens the Features page")
eq(fakeDB.global.hubIntroShown, true)
ns.Hub.Open("helpers")
ns.RunCommand("")
ns.RunCommand("")
ok(ns.Hub.IsShown(), "bare /klh shows the hub on retail")
eq(ns.Hub.Current(), "helpers", "it reopens the page used last")
ns.RunCommand("")
ok(not ns.Hub.IsShown(), "a second /klh hides it")

ns.RunCommand("")
fakeDB.global.hubIntroShown = nil
ns.RunCommand("")
ok(not ns.Hub.IsShown(), "an open window closes even before the first bare /klh"); eq(fakeDB.global.hubIntroShown, true)
fakeDB.global.features = nil
ns.featureOrder = { "SoulstoneReminder", "QuestieRXPSync", "LayerPrompt", "MailKeep" }
local seen = ns.HubFeatures.Store().seen
eq(seen.MailKeep, true); ok(not (seen.SoulstoneReminder or seen.QuestieRXPSync or seen.LayerPrompt), "what 0.8.0 had on Forever only is new on retail")
