local _, ns = ...

local KEY = "SoulstoneReminder"
local ICON_ITEM = 16896
local ICON_FALLBACK = "Interface\\Icons\\Spell_Shadow_SoulGem"
local PURPLE = { 0.58, 0.51, 0.79 }
local ICON_SIZE = 40
local ROW_HEIGHT = 18
local BANNER_WIDTH = 280
local BOUNCE_OFFSET = 8
local BOUNCE_SECONDS = 0.5

local B = {}
ns.SoulstoneBanner = B

local banner, bounceTime
local hooks = {}

local function Settings()
    return ns.GetSettings(KEY)
end

local function Testing()
    return hooks.testing ~= nil and hooks.testing() == true
end

local function SavePosition(frame)
    local point, _, relPoint, x, y = frame:GetPoint()
    if point then Settings().pos = { point = point, relPoint = relPoint, x = x, y = y } end
end

local function ApplyPosition()
    if not banner then return end
    local pos = Settings().pos
    banner:ClearAllPoints()
    if type(pos) == "table" and pos.point then
        banner:SetPoint(pos.point, _G.UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
    else
        banner:SetPoint("TOP", _G.UIParent, "TOP", 0, -140)
    end
end

local function ItemIcon()
    local get = ns.IS_FOREVER and _G.C_Item and _G.C_Item.GetItemIconByID
    return get and get(ICON_ITEM) or ICON_FALLBACK
end

local function PlaceIcon(frame, y)
    frame.icon:ClearAllPoints()
    frame.icon:SetPoint("TOP", frame, "TOP", 0, y)
end

local function StopBounce()
    if not banner then return end
    banner:SetScript("OnUpdate", nil)
    bounceTime = nil
    PlaceIcon(banner, 0)
end

-- Moves the icon (rows hang off it) instead of a looping Translation, which flickers at the turn.
local function OnBounce(frame, elapsed)
    bounceTime = (bounceTime or 0) + (elapsed or 0)
    local phase = (bounceTime % (2 * BOUNCE_SECONDS)) / (2 * BOUNCE_SECONDS)
    PlaceIcon(frame, BOUNCE_OFFSET * (1 - math.cos(2 * math.pi * phase)) / 2)
end

local function StartBounce(frame)
    if bounceTime then return end
    bounceTime = 0
    frame:SetScript("OnUpdate", OnBounce)
end

local function HideBanner()
    if not banner then return end
    StopBounce()
    banner:Hide()
end

local function Banner()
    if banner then return banner end
    local frame = _G.CreateFrame("Frame", nil, _G.UIParent)
    frame.isSoulstoneBanner = true
    frame:Hide()
    frame:SetSize(BANNER_WIDTH, ICON_SIZE)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        if Testing() then self:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if Testing() then SavePosition(self) end
    end)
    frame:SetScript("OnMouseUp", function(_, button)
        if button ~= "RightButton" then return end
        if hooks.rightClick then hooks.rightClick() end
        HideBanner()
    end)
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(ICON_SIZE, ICON_SIZE)
    icon:SetTexture(ItemIcon())
    frame.icon = icon
    PlaceIcon(frame, 0)
    frame.rows = {}
    banner = frame
    ApplyPosition()
    return frame
end

local function Row(frame, i)
    local row = frame.rows[i]
    if row then return row end
    local UI = ns.UI
    local size = i == 1 and 15 or 13
    if i == 1 then
        row = UI.Font(frame, 12, PURPLE[1], PURPLE[2], PURPLE[3])
    else
        row = UI.Font(frame, 12, 1, 1, 1)
    end
    row:SetFont(UI.FontPath and UI.FontPath() or "Fonts\\FRIZQT__.TTF", size, "OUTLINE")
    row:SetShadowOffset(1, -1)
    row:SetShadowColor(0, 0, 0, 1)
    row:SetJustifyH("CENTER")
    local anchor = i == 1 and frame.icon or frame.rows[i - 1]
    row:SetPoint("TOP", anchor, "BOTTOM", 0, -2)
    frame.rows[i] = row
    return row
end

local function ShowBanner(rows)
    local frame = Banner()
    for i, text in ipairs(rows) do
        local row = Row(frame, i)
        row:SetText(text)
        row:Show()
    end
    for i = #rows + 1, #frame.rows do frame.rows[i]:Hide() end
    frame:SetHeight(ICON_SIZE + #rows * (ROW_HEIGHT + 2))
    frame:Show()
    StartBounce(frame)
end

function B.Hooks(spec)
    hooks = spec or {}
end

B.Show, B.Hide, B.ApplyPosition = ShowBanner, HideBanner, ApplyPosition
