local _, ns = ...
local UI = ns.UI

local Textures = {}
UI.Textures = Textures

Textures.NAMES = {
    flightmaster = { atlas = "flightmaster", atlasNative = 32 },
    flightmasterferry = { atlas = "flightmasterferry", atlasNative = 32 },
    dungeon = { atlas = "dungeon", atlasNative = 32, file = "Interface\\LFGFrame\\LFGIcon-Dungeon" },
    raid = { atlas = "raid", atlasNative = 32, file = "Interface\\LFGFrame\\LFGIcon-Raid" },
    close = { eui = "icons\\eui-close" },
    info = { eui = "icons\\eui-info", file = "Interface\\FriendsFrame\\InformationIcon" },
    gear = { eui = "icons\\cogs", atlas = "GM-icon-settings", atlasNative = 40, file = "Interface\\WorldMap\\GEAR_64GREY" },
    questAvailable = { file = "Interface\\GossipFrame\\AvailableQuestIcon", glyph = { 8.5 / 16, 7.5 / 16 }, native = 16 },
    questActive = { file = "Interface\\GossipFrame\\ActiveQuestIcon", glyph = { 9 / 16, 8 / 16 }, native = 16 },
    questInProgress = { atlas = "SideInProgressquesticon", atlasDims = { 16, 18 }, file = "Interface\\GossipFrame\\ActiveQuestIcon",
        fileDesaturate = true, glyph = { 9 / 16, 8 / 16 }, native = 16 },
    questRepeatable = { file = "Interface\\GossipFrame\\DailyActiveQuestIcon", native = 16 },
    questRepeatableNow = { atlas = "repeatableavailablequesticon", atlasNative = 24, file = "Interface\\GossipFrame\\AvailableQuestIcon",
        fileDesaturate = true, fileTint = UI.Palette.repeatable, glyph = { 8.5 / 16, 7.5 / 16 }, native = 16 },
    questItem = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\quest-item.png" },
    writCheap = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\chevron-down.png" },
    writHigh = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\chevron-up.png" },
    writDontBuy = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\chevron-double-up.png" },
    loreBook = { atlas = "Campaign-QuestLog-LoreBook", atlasDims = { 36, 31 }, file = "Interface\\Icons\\INV_Misc_Book_09",
        coords = { 0.08, 0.92, 0.08, 0.92 } },
    met = { atlas = "UI-LFG-ReadyMark", atlasNative = 40, file = "Interface\\RaidFrame\\ReadyCheck-Ready" },
    ring = { file = "Interface\\Minimap\\MiniMap-TrackingBorder", coords = { 2.25 / 64, 37.25 / 64, 1.5 / 64, 36.5 / 64 } },
    renownRing = { atlas = "ui-journeys-renown-radial-bar" },
    renownDivider = { atlas = "ui-journeys-renown-divider" },
    renownBarFill = { atlas = "ui-journeys-renown-progressbar-fill" },
    renownBarBg = { atlas = "ui-journeys-renown-progressbar-bg" },
    renownBarFrame = { atlas = "ui-journeys-renown-progressbar-frame" },
    checkmark = { atlas = "checkmark-minimal", atlasNative = 30, file = "Interface\\RaidFrame\\ReadyCheck-Ready" },
    stepDone = { atlas = "achievementcompare-GreenCheckmark", atlasDims = { 9, 11 } },
    stepCheck = { atlas = "ui-questtracker-tracker-check", atlasNative = 19 },
    stepTodo = { atlas = "ui-questtracker-objective-nub", atlasNative = 19 },
    lockQuest = { atlas = "questlog-questtypeicon-lock", atlasNative = 18, file = "Interface\\LFGFrame\\UI-LFG-ICON-LOCK" },
    foldClosed = { eui = "icons\\eui-arrow-right", file = "Interface\\ChatFrame\\ChatFrameExpandArrow" },
    sortAsc = { eui = "icons\\eui-arrow-up3", file = "Interface\\ChatFrame\\ChatFrameExpandArrow", fileRotation = math.pi / 2 },
    sortDesc = { eui = "icons\\eui-arrow-down3", file = "Interface\\ChatFrame\\ChatFrameExpandArrow", fileRotation = -math.pi / 2 },
    foldOpen = { eui = "icons\\eui-arrow-down3", file = "Interface\\ChatFrame\\ChatFrameExpandArrow", fileRotation = -math.pi / 2 },
    dropdownArrow = { eui = "icons\\eui-arrow-down3", file = "Interface\\ChatFrame\\ChatFrameExpandArrow", fileRotation = -math.pi / 2, native = 16 },
    zoneLeft = { atlas = "options_listexpand_left" },
    zoneMiddle = { atlas = "_options_listexpand_middle" },
    zoneRight = { atlas = "options_listexpand_right" },
    zoneRightOpen = { atlas = "options_listexpand_right_expanded" },
    chain = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\chain.png" },
    chainOpen = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\chain.png" },
    play = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\play.png" },
    pause = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\pause.png" },
    stop = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\stop.png" },
    stopSquare = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\stop-square.png" },
    switch = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\switch.png" },
    hubBooks = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-books.png" },
    hubSettings = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-settings.png" },
    hubActions = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-actions.png" },
    hubRoute = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-route.png" },
    hubReputation = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-reputation.png" },
    hubTracking = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-tracking.png" },
    hubWrits = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-writs.png" },
    hubCrafting = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-crafting.png" },
    hubIcons = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-icons.png" },
    hubBossNotes = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-boss-notes.png" },
    hubFeatures = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-features.png" },
    hubMail = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-mail.png" },
    hubSoulstone = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-soulstone.png" },
    hubLayers = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-layers.png" },
    hubTrade = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-trade.png" },
    hubGuide = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-guide.png" },
    hubXP = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-xp.png" },
    stepPrev = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\step-prev.png" },
    stepNext = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\step-next.png" },
    noteEdit = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\note-edit.png" },
    noteWindow = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\note-window.png" },
    player = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\player.png" },
    raidGroup = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\raid-group.png" },
    resizeGrip = { file = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up", native = 16 },
    add = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\add.png" },
    refresh = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\refresh.png" },
    skip = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\skip.png" },
    reset = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\reset.png" },
    toggleOn = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\toggle-on.png" },
    toggleOff = { file = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\toggle-off.png" },
    itemQuality = { atlas = "auctionhouse-itemicon-border-white", file = "Interface\\Common\\WhiteIconFrame" },
    itemNameFrame = { file = "Interface\\QuestFrame\\UI-QuestItemNameFrame" },
    repLoss = { atlas = "transmog-icon-warning-small", atlasNative = 21, atlasGlyph = { 0.5, 0.43 }, file = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew" },
    mapPin = { eui = "icons\\coordinates", atlas = "Waypoint-MapPin-Untracked", atlasNative = 30 },
    completedShown = { eui = "icons\\eui-visible", atlas = "socialqueuing-icon-eye", atlasDims = { 24, 25 } },
    completedHidden = { eui = "icons\\eui-invisible", atlas = "transmog-icon-hidden", atlasDims = { 36, 30 } },
    star = { eui = "icons\\eui-star-filled", atlas = "auctionhouse-icon-favorite", atlasNative = 40 },
    starEmpty = { eui = "icons\\eui-star", atlas = "auctionhouse-icon-favorite-off", atlasNative = 40 },
    upcoming = { atlas = "worldquest-icon-clock", atlasNative = 22 },
    circleMask = { atlas = "CircleMaskScalable", file = "Interface\\CharacterFrame\\TempPortraitAlphaMask" },
    renownRadialFill = { atlas = "ui-journeys-renown-radial-fill" },
    barFlat = { file = "Interface\\TargetingFrame\\UI-StatusBar" },
    pagePrev = { eui = "icons\\eui-arrow-left", file = "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up", pushed = "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Down",
        disabled = "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Disabled" },
    pageNext = { eui = "icons\\eui-arrow-right", file = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", pushed = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Down",
        disabled = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Disabled" },
    buttonHighlight = { file = "Interface\\Buttons\\UI-Common-MouseHilight" },
    moneyGold = { file = "Interface\\MoneyFrame\\UI-GoldIcon" },
    moneySilver = { file = "Interface\\MoneyFrame\\UI-SilverIcon" },
    moneyCopper = { file = "Interface\\MoneyFrame\\UI-CopperIcon" },
    itemUnknown = { file = 134400 },
    raidMarker1 = { file = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1" },
    raidMarker2 = { file = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_2" },
    raidMarker3 = { file = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_3" },
    raidMarker4 = { file = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_4" },
    raidMarker5 = { file = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_5" },
    raidMarker6 = { file = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_6" },
    raidMarker7 = { file = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_7" },
    raidMarker8 = { file = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" },
    hubFishing = { file = 136245, coords = { 0.08, 0.92, 0.08, 0.92 } },
    hubFarming = { file = 136248, coords = { 0.08, 0.92, 0.08, 0.92 } },
}

local function HasAtlas(atlas)
    local api = _G.C_Texture
    return api and api.GetAtlasInfo and api.GetAtlasInfo(atlas) and true or false
end

function Textures.Resolve(name, plain)
    local spec = Textures.NAMES[name]
    if not spec then return nil end
    local desaturate = spec.desaturate == true
    local media = not plain and spec.eui and UI.SkinMedia and UI.SkinMedia(spec.eui .. ".png")
    if media then return { file = media, desaturate = desaturate } end
    if spec.atlas and HasAtlas(spec.atlas) then
        return { atlas = spec.atlas, desaturate = desaturate, native = spec.atlasNative, dims = spec.atlasDims, glyph = spec.atlasGlyph }
    end
    if spec.file then
        return { file = spec.file, desaturate = desaturate or spec.fileDesaturate == true, coords = spec.coords, glyph = spec.glyph,
            native = spec.native, rotation = spec.fileRotation, tint = spec.fileTint, pushed = spec.pushed, disabled = spec.disabled }
    end
    return nil
end

function Textures.Asset(name)
    local r = Textures.Resolve(name)
    if not r then return nil end
    return r.atlas or r.file, r.atlas ~= nil
end

function Textures.AtlasInfo(name)
    local spec = Textures.NAMES[name]
    return spec and spec.atlas and HasAtlas(spec.atlas) and _G.C_Texture.GetAtlasInfo(spec.atlas) or nil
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
    if r.tint or texture.klhTinted then
        local c = r.tint or { 1, 1, 1 }
        texture:SetVertexColor(c[1], c[2], c[3])
        texture.klhTinted = r.tint ~= nil
    end
    if (r.rotation or texture.klhRotated) and texture.SetRotation then
        texture:SetRotation(r.rotation or 0)
        texture.klhRotated = r.rotation ~= nil
    end
    return true
end

function Textures.DrawSize(name, size)
    local r = Textures.Resolve(name)
    local native = r and r.native
    return native and math.min(size, native) or size
end

function Textures.DrawDims(name, size)
    local r = Textures.Resolve(name)
    local dims = r and r.dims
    if not dims then
        local px = Textures.DrawSize(name, size)
        return px, px
    end
    local h = math.min(size, dims[2])
    return math.floor(dims[1] * h / dims[2] + 0.5), h
end

Textures.DOT = 6

function Textures.Dot(texture)
    texture:SetColorTexture(1, 1, 1, 1)
    texture:SetVertexColor(1, 1, 1)
    texture.klhTinted = nil
    if texture.SetDesaturated then texture:SetDesaturated(false) end
    if texture.klhRotated and texture.SetRotation then
        texture:SetRotation(0)
        texture.klhRotated = nil
    end
    texture:SetSize(Textures.DOT, Textures.DOT)
end

function Textures.ApplyOrDot(texture, name, size)
    if Textures.Apply(texture, name) then
        texture:SetSize(Textures.DrawDims(name, size))
        return true
    end
    Textures.Dot(texture)
    return false
end

function Textures.ApplyDone(texture, size)
    if Textures.Apply(texture, "stepCheck") then
        local px = Textures.DrawSize("stepCheck", size)
        return px, px, "stepCheck"
    end
    if Textures.Apply(texture, "stepDone") then return 9, 11, "stepDone" end
    Textures.Apply(texture, "met")
    return size, size, "met"
end

function Textures.GlyphOffset(name, size)
    local r = Textures.Resolve(name)
    local glyph = r and r.glyph
    if not glyph then return 0, 0 end
    return (0.5 - glyph[1]) * size, (glyph[2] - 0.5) * size
end
