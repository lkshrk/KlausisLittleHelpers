local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local HEIGHT, LEFT_W, RIGHT_W = 26, 12, 28

local function Slices(h)
    h.left = h:CreateTexture(nil, "BACKGROUND")
    h.left:SetSize(LEFT_W, HEIGHT)
    h.left:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
    h.right = h:CreateTexture(nil, "BACKGROUND")
    h.right:SetSize(RIGHT_W, HEIGHT)
    h.right:SetPoint("TOPRIGHT", h, "TOPRIGHT", 0, 0)
    h.middle = h:CreateTexture(nil, "BACKGROUND")
    h.middle:SetPoint("TOPLEFT", h.left, "TOPRIGHT", 0, 0)
    h.middle:SetPoint("BOTTOMRIGHT", h.right, "BOTTOMLEFT", 0, 0)
    local T = UI.Textures
    return T.Apply(h.left, "zoneLeft") and T.Apply(h.middle, "zoneMiddle") and T.Apply(h.right, "zoneRight")
end

local function Plain(h)
    local P = UI.Palette
    h.blizzard = false
    h.left:Hide(); h.middle:Hide(); h.right:Hide()
    if not h.plain then
        h.plain = UI.Solid(h, "BACKGROUND", P.raise[1], P.raise[2], P.raise[3], 1)
        h.plain:SetAllPoints()
        h.edge = UI.Border(h, P.lineSoft[1], P.lineSoft[2], P.lineSoft[3], 1)
    end
end

local function Refresh(h)
    if h.blizzard then
        UI.Textures.Apply(h.right, h.collapsed and "zoneRight" or "zoneRightOpen")
        h.glyph:Hide()
    else
        h.glyph:SetText(h.collapsed and "+" or "-")
        h.glyph:Show()
    end
end

function R.UI.ZoneHeader(parent, onToggle)
    local S = R.UI.Style
    local h = CreateFrame("Button", nil, parent)
    h:SetHeight(HEIGHT)
    h.blizzard = Slices(h)
    if h.middle.SetHorizTile then h.middle:SetHorizTile(true) end
    h.label = S.Font(h, "GameFontNormal", "gold")
    h.label:SetPoint("LEFT", h, "LEFT", 10, 0)
    h.count = S.Font(h, "GameFontDisable", "grey")
    h.count:SetPoint("LEFT", h.label, "RIGHT", 6, 0)
    h.glyph = S.Font(h, "GameFontNormal", "gold")
    h.glyph:SetJustifyH("CENTER")
    h.glyph:SetPoint("RIGHT", h, "RIGHT", -8, 0)
    if not h.blizzard then Plain(h) end
    h.OnSkinned = function(self)
        Plain(self)
        if self.plain then self.plain:Hide(); self.edge:SetColor(0, 0, 0, 0) end
        Refresh(self)
    end
    UI.SkinPanel(h)

    function h:Set(key, text, count, collapsed)
        self.key = key
        self.collapsed = collapsed and true or false
        self.label:SetText(text or "")
        self.count:SetText(count and tostring(count) or "")
        Refresh(self)
    end

    h:SetScript("OnClick", function(self)
        if onToggle then onToggle(self.key, not self.collapsed) end
    end)
    Refresh(h)
    return h
end
