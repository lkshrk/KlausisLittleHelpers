local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua"); addon("Core/UI/Palette.lua"); addon("Core/UI/Textures.lua")
local T, UI = ns.UI.Textures, ns.UI
local r, g, b = UI.Hex("#ff2020"); eq(r, 1); ok(math.abs(g - 0.125) < 0.01); ok(math.abs(b - 0.125) < 0.01)
eq(UI.Hex("ff2020"), nil, "needs the hash"); eq(UI.Hex(nil), nil)
eq(UI.SkinMedia("marker"), nil, "no skin, no EUI media")
eq(T.Resolve("info").file, "Interface\\FriendsFrame\\InformationIcon", "unskinned uses Blizzard")
eq(T.Resolve("gear").file, "Interface\\WorldMap\\GEAR_64GREY", "missing atlas falls back to the file")
env.atlases["GM-icon-settings"] = {}
eq(T.Resolve("gear").atlas, "GM-icon-settings"); eq(T.Resolve("gear").file, nil)
eq(T.Resolve("questAvailable").desaturate, false)
eq(T.Resolve("close"), nil, "close has no Blizzard texture"); eq(T.Resolve("nope"), nil)
for name, spec in pairs(T.NAMES) do
    ok(spec.eui == nil or not spec.eui:find("%.png$"), name .. " eui entry is extensionless; Resolve adds .png")
    ok(name == "close" or spec.file or spec.atlas, name .. " has a Blizzard fallback")
end
for _, name in ipairs({ "flightmaster", "flightmasterferry", "dungeon", "raid" }) do
    eq(T.Resolve(name), nil, name .. " has no fallback when its atlas is unavailable")
    env.atlases[name] = {}; eq(T.Resolve(name).atlas, name)
end
UI.SkinMedia = function(rel) return "EUIROOT\\" .. rel end
eq(T.Resolve("info").file, "EUIROOT\\icons\\eui-info.png", "skinned uses the EUI media file")
eq(T.Resolve("questAvailable").file, "Interface\\GossipFrame\\AvailableQuestIcon", "no EUI entry keeps Blizzard")
local tex = CreateFrame("Frame"):CreateTexture()
eq(T.Apply(tex, "info"), true); eq(tex.file, "EUIROOT\\icons\\eui-info.png"); eq(tex.desaturated, false)
eq(T.Apply(tex, "nope"), false); eq(tex.file, "EUIROOT\\icons\\eui-info.png", "unknown name leaves the texture")
UI.SkinMedia = function() return nil end
eq(T.Apply(tex, "gear"), true); eq(tex.atlas, "GM-icon-settings", "Apply takes the atlas path"); eq(tex.file, nil); eq(tex.desaturated, false)
for _, n in ipairs({ "renownCard", "renownCardPressed", "renownRing", "renownDivider", "renownBarFill", "renownBarBg", "renownBarFrame",
    "checkmark", "stepDone", "lockQuest", "zoneLeft", "zoneMiddle", "zoneRight", "zoneRightOpen", "circleMask" }) do
    ok(T.NAMES[n] and T.NAMES[n].atlas, n .. " names a Blizzard atlas")
end
eq(T.Apply(tex, "renownCard"), false, "a missing atlas without a file reports failure")
env.atlases["ui-journeys-renown-button"] = {}
eq(T.Apply(tex, "renownCard"), true); eq(tex.atlas, "ui-journeys-renown-button")
eq(T.Resolve("renownRing"), nil, "atlases resolve only when the client has them")
T.Apply(tex, "ring"); ok(tex.texCoord[1] > 0, "a cropped name crops")
T.Apply(tex, "info"); local c = tex.texCoord; eq(c[1], 0, "an uncropped file resets the crop"); eq(c[2], 1); eq(c[3], 0); eq(c[4], 1)
tex.texCoord = nil; T.Apply(tex, "gear"); eq(tex.texCoord, nil, "an atlas keeps its own coordinates")
env.Restore()
