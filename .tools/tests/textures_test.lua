local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua"); addon("Core/UI/Palette.lua"); addon("Core/UI/Textures.lua")
local T, UI = ns.UI.Textures, ns.UI
local r, g, b = UI.Hex("#ff2020"); eq(r, 1); ok(math.abs(g - 0.125) < 0.01); ok(math.abs(b - 0.125) < 0.01)
eq(UI.Hex("ff2020"), nil, "needs the hash"); eq(UI.Hex(nil), nil)
eq(UI.SkinMedia("marker"), nil, "no skin, no EUI media")
eq(T.Resolve("info").file, "Interface\\FriendsFrame\\InformationIcon", "unskinned uses Blizzard")
eq(T.Resolve("gear").file, "Interface\\WorldMap\\GEAR_64GREY", "missing atlas falls back to the file")
eq(T.Resolve("repLoss").file, "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew", "the loss icon falls back to the alert file")
local gx, gy = T.GlyphOffset("repLoss", 14); eq(gx, 0); eq(gy, 0, "no glyph offset for the alert file")
env.atlases["transmog-icon-warning-small"] = {}; eq(T.Resolve("repLoss").atlas, "transmog-icon-warning-small")
eq(T.Resolve("repLoss").glyph[2], 0.43, "the atlas carries its glyph centre")
gx, gy = T.GlyphOffset("repLoss", 14); eq(gx, 0); ok(math.abs(gy + 0.98) < 1e-6, "the warning atlas sits about 1 px lower at 14 px: " .. gy)
env.atlases["transmog-icon-warning-small"] = nil
local CHAIN = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\chain.png"
eq(T.Resolve("chain").file, CHAIN); eq(T.Resolve("chainOpen").file, CHAIN); eq(T.Resolve("chain").atlas, nil)
eq(T.Resolve("dropdownArrow").file, "Interface\\ChatFrame\\ChatFrameExpandArrow", "the dropdown arrow resolves unskinned")
eq(T.Resolve("dropdownArrow").rotation, T.NAMES.foldOpen.fileRotation, "turned down like the open fold")
eq(T.NAMES.dropdownArrow.native, 16, "ChatFrameExpandArrow is a 16 x 16 file on both clients")
for key, entry in pairs(T.NAMES) do
    for _, field in ipairs({ "file", "pushed", "disabled" }) do
        local file = entry[field]
        if type(file) == "string" and file:find("^Interface\\AddOns\\") then
            ok(file:find("%.png$") or file:find("%.tga$") or file:find("%.blp$"), key .. ": addon media needs its extension")
            local own = file:match("^Interface\\AddOns\\KlausisLittleHelpers\\(.+)$")
            if own then ok(io.open((own:gsub("\\", "/")), "rb"), key .. ": " .. own .. " exists") end
            ok(own, key .. "." .. field .. ": addon media is our own, never another addon's file")
        end
    end
end

local ICONS = { hubBooks = "hub-books", hubSettings = "hub-settings", hubActions = "hub-actions", hubToday = "hub-today", hubRoute = "hub-route", hubCrafting = "hub-crafting", hubReputation = "hub-reputation", hubWrits = "hub-writs",
    add = "add", refresh = "refresh", skip = "skip", reset = "reset", toggleOn = "toggle-on", toggleOff = "toggle-off", stopSquare = "stop-square",
    noteWindow = "note-window", player = "player", raidGroup = "raid-group" }
for name, file in pairs(ICONS) do
    eq(T.Resolve(name).file, "Interface\\AddOns\\KlausisLittleHelpers\\Media\\" .. file .. ".png", name .. " is our media")
    eq(T.NAMES[name].atlas, nil, name .. " has no atlas"); eq(T.NAMES[name].eui, nil, name .. " has no EUI media")
    local f = assert(io.open("Media/" .. file .. ".png", "rb"), name .. ": file exists")
    local head = f:read(24); f:close()
    local function u32(i) local a, b2, c, d = head:byte(i, i + 3); return ((a * 256 + b2) * 256 + c) * 256 + d end
    eq(head:sub(2, 4), "PNG", name .. " has the PNG signature")
    eq(u32(17), 32, name .. " is 32 px wide"); eq(u32(21), 32, name .. " is 32 px high")
end
ok(T.NAMES.hubBooks ~= T.NAMES.loreBook, "navigation uses monochrome book art")
local STRETCH_ART = {
    zoneLeft = "options_listexpand 3-slice", zoneMiddle = "options_listexpand 3-slice", zoneRight = "options_listexpand 3-slice",
    zoneRightOpen = "options_listexpand 3-slice", renownDivider = "Journeys divider, stretched", renownBarFill = "Journeys bar, stretched",
    renownBarBg = "Journeys bar, stretched", renownBarFrame = "Journeys bar, stretched", renownRing = "Journeys crest ring, sized with the crest",
    renownRadialFill = "Journeys swipe fill", circleMask = "an icon mask", itemQuality = "item border sized to its icon",
}
local PLAIN_FALLBACK = {
    close = "EUI only: Blizzard's close template otherwise", mapPin = "plain dot (ApplyOrDot, IconButton dot)",
    completedShown = "plain dot (ApplyOrDot)", completedHidden = "plain dot (ApplyOrDot)",
    star = "gold square", starEmpty = "gold square", upcoming = "gold square", stepTodo = "grey dot",
    stepCheck = "ApplyDone falls back to stepDone, then met", stepDone = "ApplyDone falls back to met",
    flightmaster = "the route row hides its icon", flightmasterferry = "the route row hides its icon",
}
local function Registry(names, stretch, plain)
    local bad = {}
    for key, entry in pairs(names) do
        if entry.atlas and not entry.atlasNative and not entry.atlasDims and not stretch[key] then bad[#bad + 1] = key .. " has no native size" end
        if not entry.file and not stretch[key] and not plain[key] then bad[#bad + 1] = key .. " has no fallback" end
    end
    for key in pairs(stretch) do
        local entry = names[key]
        if not entry or not entry.atlas or entry.atlasNative or entry.atlasDims then bad[#bad + 1] = "stale stretch entry " .. key end
    end
    for key in pairs(plain) do
        local entry = names[key]
        if not entry or entry.file then bad[#bad + 1] = "stale fallback entry " .. key end
    end
    table.sort(bad)
    return bad
end
local seeded = table.concat(Registry({ big = { atlas = "a" }, bare = { atlas = "b", atlasNative = 9 }, art = { atlas = "c" } },
    { art = "slice", gone = "slice" }, { old = "dot" }), "; ")
eq(seeded, "bare has no fallback; big has no fallback; big has no native size; stale fallback entry old; stale stretch entry gone",
    "seeded: a missing native size, a missing fallback and stale allowlist entries are flagged")
local registry = Registry(T.NAMES, STRETCH_ART, PLAIN_FALLBACK)
ok(#registry == 0, "every atlas declares its native size and every file-less icon a named fallback: " .. table.concat(registry, "; "))
eq(T.Resolve("mapPin"), nil, "no pin without the atlas or EUI")
eq(T.Resolve("dungeon").file, "Interface\\LFGFrame\\LFGIcon-Dungeon"); eq(T.Resolve("raid").file, "Interface\\LFGFrame\\LFGIcon-Raid", "route instance icons fall back to the LFG icons")
env.atlases["Waypoint-MapPin-Untracked"] = {}
eq(T.Resolve("mapPin").atlas, "Waypoint-MapPin-Untracked"); eq(T.NAMES.mapPin.atlasNative, 30)
eq(T.DrawSize("mapPin", 40), 30, "the pin is never drawn above its native 30 px"); eq(T.DrawSize("mapPin", 14), 14)
UI.SkinMedia = function(rel) return "EUIROOT\\" .. rel end
eq(T.Resolve("mapPin").file, "EUIROOT\\icons\\coordinates.png", "EUI's pin while skinned")
UI.SkinMedia = function() return nil end
env.atlases["Waypoint-MapPin-Untracked"] = nil
eq(T.DrawSize("chain", 16), 16); eq(T.DrawSize("chain", 30), 30, "no native cap on our own file")
UI.SkinMedia = function(rel) return "EUIROOT\\" .. rel end
eq(T.Resolve("chain").file, CHAIN, "our own chain while skinned too"); eq(T.Resolve("chainOpen").file, CHAIN)
eq(T.NAMES.chain.eui, nil); eq(T.NAMES.chainOpen.eui, nil); eq(T.NAMES.chain.atlas, nil); eq(T.NAMES.chainOpen.atlas, nil)
UI.SkinMedia = function() return nil end
env.atlases["GM-icon-settings"] = {}
eq(T.Resolve("gear").atlas, "GM-icon-settings"); eq(T.Resolve("gear").file, nil)
eq(T.Resolve("questAvailable").desaturate, false)
eq(T.Resolve("close"), nil, "close has no Blizzard texture"); eq(T.Resolve("nope"), nil)
for name, spec in pairs(T.NAMES) do
    ok(spec.eui == nil or not spec.eui:find("%.png$"), name .. " eui entry is extensionless; Resolve adds .png")
    ok(name == "close" or spec.file or spec.atlas, name .. " has a Blizzard fallback")
end
for _, name in ipairs({ "flightmaster", "flightmasterferry" }) do
    eq(T.Resolve(name), nil, name .. " has no fallback when its atlas is unavailable")
    env.atlases[name] = {}; eq(T.Resolve(name).atlas, name)
end
UI.SkinMedia = function(rel) return "EUIROOT\\" .. rel end
eq(T.Resolve("info").file, "EUIROOT\\icons\\eui-info.png", "skinned uses the EUI media file")
eq(T.Resolve("star").file, "EUIROOT\\icons\\eui-star-filled.png", "EUI's filled star while skinned")
eq(T.Resolve("starEmpty").file, "EUIROOT\\icons\\eui-star.png", "EUI's outline star while skinned")
eq(T.Resolve("dropdownArrow").file, "EUIROOT\\icons\\eui-arrow-down3.png", "EUI's down arrow while skinned")
eq(T.Resolve("questAvailable").file, "Interface\\GossipFrame\\AvailableQuestIcon", "no EUI entry keeps Blizzard")
local tex = CreateFrame("Frame"):CreateTexture()
eq(T.Apply(tex, "info"), true); eq(tex.file, "EUIROOT\\icons\\eui-info.png"); eq(tex.desaturated, false)
eq(T.Apply(tex, "nope"), false); eq(tex.file, "EUIROOT\\icons\\eui-info.png", "unknown name leaves the texture")
UI.SkinMedia = function() return nil end
eq(T.Apply(tex, "gear"), true); eq(tex.atlas, "GM-icon-settings", "Apply takes the atlas path"); eq(tex.file, nil); eq(tex.desaturated, false)
for _, n in ipairs({ "renownRing", "renownDivider", "renownBarFill", "renownBarBg", "renownBarFrame",
    "checkmark", "stepDone", "lockQuest", "zoneLeft", "zoneMiddle", "zoneRight", "zoneRightOpen", "circleMask", "star", "starEmpty", "upcoming" }) do
    ok(T.NAMES[n] and T.NAMES[n].atlas, n .. " names a Blizzard atlas")
end
eq(T.Apply(tex, "star"), false, "a missing atlas without a file reports failure")
eq(T.NAMES.checkmark.atlasNative, 30); eq(T.Resolve("checkmark").file, "Interface\\RaidFrame\\ReadyCheck-Ready", "the checkmark falls back to the ready check")
eq(T.Resolve("questInProgress").file, "Interface\\GossipFrame\\ActiveQuestIcon", "in progress falls back to a grey ?")
eq(T.Resolve("questInProgress").desaturate, true); eq(T.Resolve("questActive").desaturate, false, "the turn-in ? stays gold")
local pw, ph = T.DrawDims("questInProgress", 14); eq(pw, 14); eq(ph, 14, "the square fallback file")
env.atlases["SideInProgressquesticon"] = {}
eq(T.Resolve("questInProgress").atlas, "SideInProgressquesticon"); eq(T.Resolve("questInProgress").desaturate, false)
pw, ph = T.DrawDims("questInProgress", 14); eq(pw, 12); eq(ph, 14, "the 16x18 atlas keeps its shape")
pw, ph = T.DrawDims("questInProgress", 30); eq(pw, 16); eq(ph, 18, "never above its native 16x18")
pw, ph = T.DrawDims("lockQuest", 14); eq(pw, 14); eq(ph, 14)
env.atlases["SideInProgressquesticon"] = nil
local rn = T.Resolve("questRepeatableNow"); eq(rn.file, "Interface\\GossipFrame\\AvailableQuestIcon", "the repeatable ! falls back to the available !")
eq(rn.tint, ns.UI.Palette.repeatable, "tinted in the palette's repeatable blue"); ok(rn.tint[3] > rn.tint[1]); eq(rn.glyph[1], T.NAMES.questAvailable.glyph[1]); eq(rn.glyph[2], T.NAMES.questAvailable.glyph[2])
eq(rn.desaturate, true, "desaturated first, so the blue tint is not mixed with the gold glyph")
env.atlases["repeatableavailablequesticon"] = {}
eq(T.Resolve("questRepeatableNow").atlas, "repeatableavailablequesticon", "the game's repeatable offer icon"); eq(T.Resolve("questRepeatableNow").tint, nil)
eq(T.NAMES.questRepeatableNow.atlasNative, 24); eq(T.DrawSize("questRepeatableNow", 14), 14, "drawn at the 14 px status size")
local tinted = CreateFrame("Frame"):CreateTexture()
env.atlases["repeatableavailablequesticon"] = nil; T.Apply(tinted, "questRepeatableNow"); ok(tinted.vertexColor[3] > tinted.vertexColor[1])
T.Apply(tinted, "questAvailable"); eq(tinted.vertexColor[1], 1, "the next name resets the tint"); eq(tinted.vertexColor[3], 1)
local plainTex = CreateFrame("Frame"):CreateTexture(); plainTex:SetVertexColor(1, 0, 0); T.Apply(plainTex, "questAvailable")
eq(plainTex.vertexColor[2], 0, "a caller's own colour is kept")
eq(T.NAMES.lockQuest.atlasNative, 18); eq(T.NAMES.stepCheck.atlasNative, 19); eq(T.NAMES.upcoming.atlasNative, 22)
env.atlases["questlog-questtypeicon-lock"] = {}; eq(T.DrawSize("lockQuest", 30), 18, "the lock never above its native 18")
env.atlases["questlog-questtypeicon-lock"] = nil; eq(T.Resolve("lockQuest").file, "Interface\\LFGFrame\\UI-LFG-ICON-LOCK")
env.atlases["auctionhouse-icon-favorite"] = {}
eq(T.Apply(tex, "star"), true); eq(tex.atlas, "auctionhouse-icon-favorite")
eq(T.Resolve("renownRing"), nil, "atlases resolve only when the client has them")
T.Apply(tex, "ring"); ok(tex.texCoord[1] > 0, "a cropped name crops")
T.Apply(tex, "info"); local c = tex.texCoord; eq(c[1], 0, "an uncropped file resets the crop"); eq(c[2], 1); eq(c[3], 0); eq(c[4], 1)
tex.texCoord = nil; T.Apply(tex, "gear"); eq(tex.texCoord, nil, "an atlas keeps its own coordinates")
eq(T.Apply(tex, "chain"), true, "a file entry applies"); eq(tex.file, CHAIN); eq(tex.atlas, nil)
local asset, isAtlas = T.Asset("barFlat"); eq(asset, "Interface\\TargetingFrame\\UI-StatusBar", "the plain bar file"); eq(isAtlas, false)
eq(T.Asset("itemUnknown"), 134400, "the question-mark item icon")
eq(T.Asset("hubFishing"), 136245, "the Fishing trade icon"); eq(T.Asset("hubFarming"), 136248, "the Mining trade icon")
for _, unit in ipairs({ "Gold", "Silver", "Copper" }) do eq(T.Asset("money" .. unit), "Interface\\MoneyFrame\\UI-" .. unit .. "Icon") end
eq(T.NAMES.pagePrev.file, "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up"); eq(T.NAMES.pagePrev.pushed, "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Down")
eq(T.NAMES.pageNext.disabled, "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Disabled"); eq(T.NAMES.pagePrev.eui, "icons\\eui-arrow-left"); eq(T.NAMES.pageNext.eui, "icons\\eui-arrow-right")
eq(T.Resolve("pagePrev").pushed, T.NAMES.pagePrev.pushed, "the button states come through Resolve"); eq(T.Resolve("pagePrev").disabled, T.NAMES.pagePrev.disabled); eq(T.Asset("buttonHighlight"), "Interface\\Buttons\\UI-Common-MouseHilight")
eq(T.Asset("renownRadialFill"), nil, "an atlas the client lacks has no asset"); eq(T.AtlasInfo("renownRadialFill"), nil)
env.atlases["ui-journeys-renown-radial-fill"] = { file = 99 }
asset, isAtlas = T.Asset("renownRadialFill"); eq(asset, "ui-journeys-renown-radial-fill"); eq(isAtlas, true); eq(T.AtlasInfo("renownRadialFill").file, 99)
env.atlases["ui-journeys-renown-radial-fill"] = nil
eq(T.Asset("nope"), nil)
local function Hits(src)
    local hits, low = {}, src:lower()
    if low:find("interface[\\/]") then hits[#hits + 1] = "path" end
    if src:find('Set%a*Atlas%("') then hits[#hits + 1] = "atlas" end
    if src:find("SkinMedia%(") then hits[#hits + 1] = "media" end
    if ("\n" .. src):find("[^%w#%.]%d%d%d%d%d%d") then hits[#hits + 1] = "fileid" end
    return table.concat(hits, ",")
end
eq(Hits('t:SetTexture("Interface\\Icons\\X")'), "path"); eq(Hits('t:SetTexture("interface/icons/x")'), "path", "any case, either slash")
eq(Hits('t:SetAtlas("foo")'), "atlas"); eq(Hits('b:SetNormalAtlas("foo")'), "atlas", "any Set...Atlas call"); eq(Hits('b:SetHighlightAtlas("foo")'), "atlas")
eq(Hits('t:SetAtlas(name)'), "", "an atlas from a variable is fine"); eq(Hits('UI.SkinMedia("icons\\x")'), "media"); eq(Hits("t:SetTexture(134400)"), "fileid")
eq(Hits('local c = UI.Hex("#687282"); local x = 0.1234567'), "", "hex colours and decimals are no file ids")
local function InScope(path)
    local rep = (path:find("^Features/RepFinder/") or path:find("^Features/Books/") or path:find("^Features/WritCrate/UI/%a+%.lua$") or path:find("^Features/CraftDemand/UI/%a+%.lua$") or path == "Features/TurnInRoute/RoutePage.lua" or path == "Features/TurnInRoute/RouteStopRow.lua" or path == "Features/TurnInRoute/RouteSourcesPanel.lua" or path == "Features/TurnInRoute/RouteStopItems.lua" or path == "Features/TurnInRoute/RouteCurrentStop.lua" or path == "Features/TurnInRoute/RouteStopColumns.lua" or path == "Features/TurnInRoute/RouteStart.lua" or path == "Features/TurnInRoute/RouteStopsPanel.lua") and not path:find("^Features/[^/]+/Data/")
    local core = (path:find("^Core/Hub/") or path:find("^Core/UI/[^/]+%.lua$") and path ~= "Core/UI/Textures.lua") or path == "Core/UI.lua"
    return rep or core
end
local files = {}
for line in assert(loadfile(".tools/tests/toc.lua"))().Lines() do
    local path = line:gsub("\r$", ""):gsub("%s+%[AllowLoadGameType [%a, ]+%]$", ""):gsub("\\", "/")
    if InScope(path) then files[#files + 1] = path end
end
ok(InScope("Core/Hub/Seed.lua"), "seeded: a Core/Hub file is in scope")
ok(InScope("Features/WritCrate/UI/Controls.lua") and InScope("Features/WritCrate/UI/AHButton.lua"), "the Writ page files and the AH button are in scope")
ok(Hits('t:SetTexture("Interface\\\\Icons\\\\x")') ~= "", "seeded: a Hub file with a texture path is flagged")
ok(#files > 30, "the scan covers the Rep Finder, book window and Core/UI files")
local bookFiles = 0
for _, p in ipairs(files) do if p:find("^Features/Books/") then bookFiles = bookFiles + 1 end end
local routeFiles = 0
for _, p in ipairs(files) do if p:find("^Features/TurnInRoute/") then routeFiles = routeFiles + 1 end end
eq(routeFiles, 8, "the scan covers the Route page, its row, the Add panel and the Next stop panel")
local hubFiles = {}
for _, p in ipairs(files) do if p:find("^Core/Hub/") then hubFiles[#hubFiles + 1] = p end end
eq(table.concat(hubFiles, ","), "Core/Hub/Contract.lua,Core/Hub/Hub.lua,Core/Hub/Rail.lua,Core/Hub/Window.lua,Core/Hub/Settings.lua,Core/Hub/Today.lua,Core/Hub/TodayReady.lua,Core/Hub/TodayRunning.lua,Core/Hub/Helpers.lua,Core/Hub/Features.lua,Core/Hub/FeatureHints.lua", "the scan covers the hub files")
eq(bookFiles, 7, "the scan covers the book feature outside its Data folder")
-- UI.SetArrowTexture's chain (skinned atlas, two dropdown atlases, then a file) has no single Textures name.
local ALLOW = { ["Core/UI.lua"] = { 'local ARROW_FILE = "Interface\\\\ChatFrame\\\\UI-ChatIcon-ScrollDown-Up"',
    "local atlasInfo = _G.C_Texture and _G.C_Texture.GetAtlasInfo" } }
local function Allowed(path, src)
    for _, line in ipairs(ALLOW[path] or {}) do
        local i, j = src:find(line, 1, true)
        ok(i ~= nil, path .. ": the allowlisted line still exists")
        if i then src = src:sub(1, i - 1) .. src:sub(j + 1) end
    end
    return src
end
local core = false
for _, p in ipairs(files) do core = core or p == "Core/UI.lua" end
ok(core, "Core/UI.lua is scanned")
eq(Hits(assert(io.open("Core/UI.lua")):read("*a")), "path", "without the allowlist Core/UI.lua would fire")
for _, path in ipairs(files) do
    local src = Allowed(path, assert(io.open(path)):read("*a"))
    eq(Hits(src), "", path .. " names textures only through UI.Textures")
    ok(not src:find("GetAtlasInfo", 1, true), path .. " reads atlases through UI.Textures")
end
eq(T.DOT, 6, "one plain dot size for icons without art")
local dotted = UIParent:CreateTexture(nil, "ARTWORK")
eq(T.ApplyOrDot(dotted, "mapPin", 14), false, "no pin art in this client"); eq(dotted.width, T.DOT); eq(dotted.height, T.DOT)
eq(dotted.colorTexture[1], 1); eq(dotted.colorTexture[4], 1, "a plain white dot")
env.atlases["Waypoint-MapPin-Untracked"] = {}
eq(T.ApplyOrDot(dotted, "mapPin", 14), true); eq(dotted.atlas, "Waypoint-MapPin-Untracked"); eq(dotted.width, 14); eq(dotted.height, 14)
env.atlases["Waypoint-MapPin-Untracked"] = nil
T.Apply(dotted, "questRepeatableNow"); T.Apply(dotted, "foldOpen")
ok(dotted.klhTinted ~= nil or dotted.klhRotated ~= nil, "seeded: a tinted or rotated file fallback")
T.Apply(dotted, "questRepeatableNow"); eq(dotted.klhTinted, true, "seeded tint")
dotted:SetDesaturated(true)
eq(T.ApplyOrDot(dotted, "mapPin", 14), false)
eq(dotted.vertexColor[1], 1); eq(dotted.vertexColor[2], 1, "the dot drops an earlier tint"); eq(dotted.vertexColor[3], 1); eq(dotted.desaturated, false, "and desaturation")
T.Apply(dotted, "foldOpen"); ok(dotted.rotation ~= 0, "seeded rotation")
T.ApplyOrDot(dotted, "mapPin", 14); eq(dotted.rotation, 0, "and rotation")
env.Restore()
eq(T.NAMES.completedShown.atlasDims[1], 24); eq(T.NAMES.completedShown.atlasDims[2], 25, "the eye at its atlas size")
eq(T.NAMES.completedHidden.atlasDims[1], 36); eq(T.NAMES.completedHidden.atlasDims[2], 30, "the crossed-out eye at its atlas size")
eq(T.NAMES.loreBook.atlasDims[1], 36); eq(T.NAMES.loreBook.atlasDims[2], 31, "the lore book at its atlas size")
