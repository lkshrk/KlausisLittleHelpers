local _, ns = ...
local UI = ns.UI

local HEIGHT, LEFT_W, RIGHT_W = UI.Layout.HEADER_H, 12, 28
local FOLD, FOLD_RIGHT = 12, -8
local STATUS, STATUS_GAP = UI.Layout.STATUS_ICON, 6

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

local function Flat(h)
    h.blizzard = false
    h.left:Hide(); h.middle:Hide(); h.right:Hide()
    UI.PaintRule(h.rule)
    h.rule:Show()
end

local function Refresh(h)
    if h.blizzard then
        UI.Textures.Apply(h.right, h.locked and "zoneLeft" or h.collapsed and "zoneRight" or "zoneRightOpen")
        h.right:SetWidth(h.locked and LEFT_W or RIGHT_W)
        h.right:SetTexCoord(h.locked and 1 or 0, h.locked and 0 or 1, 0, 1)
        h.fold:Hide()
    else
        local name = h.collapsed and "foldClosed" or "foldOpen"
        h.fold.iconName = name
        h.fold:SetShown(not h.locked and UI.Textures.Apply(h.fold, name))
    end
end

function UI.ZoneHeader(parent, onToggle)
    local h = CreateFrame("Button", nil, parent)
    h:SetHeight(HEIGHT)
    h.zoneHeader = true
    h.blizzard = Slices(h)
    if h.middle.SetHorizTile then h.middle:SetHorizTile(true) end
    h.label = UI.Style.Text(h, "body", "gold")
    h.label:SetPoint("LEFT", h, "LEFT", UI.Layout.LABEL_X, 0)
    h.count = UI.Style.Text(h, "body", "grey")
    h.count:SetPoint("LEFT", h.label, "RIGHT", 6, 0)
    h.status = h:CreateTexture(nil, "ARTWORK")
    h.status:SetPoint("LEFT", h.count, "RIGHT", STATUS_GAP, 0)
    h.status:Hide()
    h.fold = h:CreateTexture(nil, "ARTWORK")
    h.fold:SetSize(FOLD, FOLD)
    h.fold:SetPoint("RIGHT", h, "RIGHT", FOLD_RIGHT, 0)
    h.rule = h:CreateTexture(nil, "ARTWORK")
    h.rule:SetHeight(1)
    h.rule:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 0)
    h.rule:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, 0)
    h.rule:Hide()
    UI.HoverWash(h)
    function h:OnLooksChanged()
        if UI.Skinned() or not self.blizzard then Flat(self) end
        Refresh(self)
    end
    h:OnLooksChanged()
    UI.OnLooksChanged(h)

    function h:Set(key, text, count, collapsed)
        self.key = key
        self.collapsed = collapsed and true or false
        self.label:SetText(text or "")
        self.count:SetText(count and (type(count) == "number" and UI.FormatNumber(count) or tostring(count)) or "")
        Refresh(self)
    end

    function h:SetStatus(name)
        local icon = self.status
        icon.iconName = name
        icon:SetShown(name ~= nil)
        if not name then return end
        local w, hh
        if name == "done" then
            w, hh = UI.Textures.ApplyDone(icon, STATUS)
        else
            UI.Textures.Apply(icon, name)
            w = UI.Textures.DrawSize(name, STATUS)
            hh = w
        end
        icon:SetSize(w, hh)
    end

    function h:SetLocked(on)
        self.locked = on and true or false
        self:SetEnabled(not self.locked)
        Refresh(self)
    end

    h:SetScript("OnClick", function(self)
        if self.locked then return end
        if onToggle then onToggle(self.key, not self.collapsed) end
    end)
    Refresh(h)
    return h
end
