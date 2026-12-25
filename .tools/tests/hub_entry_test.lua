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
for _, f in ipairs({ "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ZoneHeader", "EmptyState", "Window" }) do addon("Core/UI/" .. f .. ".lua") end
local HF = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))()
HF.Install()
ns.Print = function() end
addon("Core/Hub/Features.lua")

ns.RunCommand("")
eq(ns.Hub.Current(), "features", "the first /klh opens the Features page")
eq(fakeDB.global.hubIntroShown, true)
ns.Hub.Open("today")
ns.RunCommand("")
ns.RunCommand("")
ok(ns.Hub.IsShown(), "bare /klh shows the hub on retail")
eq(ns.Hub.Current(), "today")
ns.RunCommand("")
ok(not ns.Hub.IsShown(), "a second /klh hides it")
