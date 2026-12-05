local _, ns = ...
local UI = ns.UI

local Textures = {}
UI.Textures = Textures

Textures.NAMES = {
    flightmaster = { atlas = "flightmaster" },
    flightmasterferry = { atlas = "flightmasterferry" },
    dungeon = { atlas = "dungeon" },
    raid = { atlas = "raid" },
    close = { eui = "icons\\eui-close" },
    info = { eui = "icons\\eui-info", file = "Interface\\FriendsFrame\\InformationIcon" },
    gear = { eui = "icons\\cogs", atlas = "GM-icon-settings", file = "Interface\\WorldMap\\GEAR_64GREY" },
    questAvailable = { file = "Interface\\GossipFrame\\AvailableQuestIcon", glyph = { 8.5 / 16, 7.5 / 16 }, native = 16 },
    questActive = { file = "Interface\\GossipFrame\\ActiveQuestIcon", glyph = { 9 / 16, 8 / 16 }, native = 16 },
    questRepeatable = { file = "Interface\\GossipFrame\\DailyActiveQuestIcon", native = 16 },
    questItem = { file = "Interface\\AddOns\\Questie\\Icons\\available_mobdrop.png" },
    met = { atlas = "UI-LFG-ReadyMark", file = "Interface\\RaidFrame\\ReadyCheck-Ready" },
    unmet = { atlas = "UI-LFG-DeclineMark", file = "Interface\\RaidFrame\\ReadyCheck-NotReady" },
    ring = { file = "Interface\\Minimap\\MiniMap-TrackingBorder", coords = { 2.25 / 64, 37.25 / 64, 1.5 / 64, 36.5 / 64 } },
    renownCard = { atlas = "ui-journeys-renown-button" },
    renownCardPressed = { atlas = "ui-journeys-renown-button-pressed" },
    renownRing = { atlas = "ui-journeys-renown-radial-bar" },
    renownDivider = { atlas = "ui-journeys-renown-divider" },
    renownBarFill = { atlas = "ui-journeys-renown-progressbar-fill" },
    renownBarBg = { atlas = "ui-journeys-renown-progressbar-bg" },
    renownBarFrame = { atlas = "ui-journeys-renown-progressbar-frame" },
    checkmark = { atlas = "checkmark-minimal" },
    stepDone = { atlas = "achievementcompare-GreenCheckmark" },
    lockQuest = { atlas = "questlog-questtypeicon-lock", file = "Interface\\LFGFrame\\UI-LFG-ICON-LOCK" },
    zoneLeft = { atlas = "options_listexpand_left" },
    zoneMiddle = { atlas = "_options_listexpand_middle" },
    zoneRight = { atlas = "options_listexpand_right" },
    zoneRightOpen = { atlas = "options_listexpand_right_expanded" },
    circleMask = { atlas = "CircleMaskScalable", file = "Interface\\CharacterFrame\\TempPortraitAlphaMask" },
}

local function HasAtlas(atlas)
    local api = _G.C_Texture
    return api and api.GetAtlasInfo and api.GetAtlasInfo(atlas) and true or false
end

function Textures.Resolve(name)
    local spec = Textures.NAMES[name]
    if not spec then return nil end
    local desaturate = spec.desaturate == true
    local media = spec.eui and UI.SkinMedia and UI.SkinMedia(spec.eui .. ".png")
    if media then return { file = media, desaturate = desaturate } end
    if spec.atlas and HasAtlas(spec.atlas) then return { atlas = spec.atlas, desaturate = desaturate } end
    if spec.file then return { file = spec.file, desaturate = desaturate, coords = spec.coords, glyph = spec.glyph, native = spec.native } end
    return nil
end

Textures.ICON_INSET = 0.08

function Textures.CropIcon(texture, left, right, top, bottom)
    local inset = Textures.ICON_INSET
    local span = 1 - 2 * inset
    texture:SetTexCoord(inset + span * (left or 0), inset + span * (right or 1), inset + span * (top or 0), inset + span * (bottom or 1))
end

function Textures.Apply(texture, name)
    local r = Textures.Resolve(name)
    if not r then return false end
    if r.atlas then
        texture:SetAtlas(r.atlas)
    else
        texture:SetTexture(r.file)
        local c = r.coords or { 0, 1, 0, 1 }
        texture:SetTexCoord(c[1], c[2], c[3], c[4])
    end
    if texture.SetDesaturated then texture:SetDesaturated(r.desaturate) end
    return true
end

function Textures.DrawSize(name, size)
    local r = Textures.Resolve(name)
    local native = r and r.native
    return native and math.min(size, native) or size
end

function Textures.GlyphOffset(name, size)
    local r = Textures.Resolve(name)
    local glyph = r and r.glyph
    if not glyph then return 0, 0 end
    return (0.5 - glyph[1]) * size, (glyph[2] - 0.5) * size
end
