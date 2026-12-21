local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local WIDTH, HEIGHT, ICON = 147, 41, 39
local NAME_FRAME_X, NAME_FRAME_W = -10, 118
local NAME_X, NAME_W, NAME_H = 15, 90, 36
local COUNT_X, COUNT_Y = -2, 2
local UNKNOWN_LINES = { { "Amount shown once the quest is in your log or you talk to its quest giver.", "grey" } }

local function Info(id)
    local api = _G.C_Item
    if not (id and api and api.GetItemInfo) then return nil end
    local name, link, quality, _, _, _, _, _, _, icon = api.GetItemInfo(id)
    return name, link, quality, icon
end

local function CountText(item)
    local have = UI.FormatNumber(item.have or 0)
    if item.need then return have .. "/" .. UI.FormatNumber(item.need), have .. "/" .. UI.FormatNumber(item.need) end
    local grey = UI.HexCode(UI.Style.Color("grey"))
    return have .. "/|cff" .. grey .. "?|r", have .. "/?"
end

local function BorderFrame(parent, inset, r, g, b)
    local f = CreateFrame("Frame", nil, parent)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset)
    f:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset)
    f.border = UI.Border(f, r, g, b, 1)
    f:Hide()
    return f
end

local function Build(entry)
    local S = R.UI.Style
    entry.nameFrame = CreateFrame("Frame", nil, entry)
    entry.nameFrame:SetSize(NAME_FRAME_W, HEIGHT)
    entry.nameFrame.art = entry.nameFrame:CreateTexture(nil, "BACKGROUND")
    entry.nameFrame.art:SetSize(128, 64)
    entry.nameFrame.art:SetPoint("LEFT", entry.nameFrame, "LEFT", 0, 0)
    entry.nameFrame.hasArt = UI.Textures.Apply(entry.nameFrame.art, "itemNameFrame")
    local P = UI.Palette
    entry.nameFrame.fill = UI.PanelFill(entry.nameFrame, "BACKGROUND", { P.raise[1], P.raise[2], P.raise[3], UI.TILE_ALPHA })
    entry.nameFrame.fill:SetAllPoints()

    entry.slot = CreateFrame("Frame", nil, entry)
    entry.slot:SetSize(ICON, ICON)
    entry.slot:SetPoint("TOPLEFT", entry, "TOPLEFT", 0, 0)
    entry.slot:SetFrameLevel(entry:GetFrameLevel() + 2)
    entry.nameFrame:SetPoint("LEFT", entry.slot, "RIGHT", NAME_FRAME_X, 0)
    entry.placeholder = UI.Solid(entry.slot, "BACKGROUND", 0.1, 0.1, 0.1, 1)
    entry.placeholder:SetAllPoints()
    entry.icon = entry.slot:CreateTexture(nil, "ARTWORK")
    entry.icon:SetAllPoints()
    UI.Textures.CropIcon(entry.icon)
    entry.quality = entry.slot:CreateTexture(nil, "OVERLAY")
    entry.quality:SetAllPoints()
    entry.quality:Hide()
    entry.euiOuter = BorderFrame(entry.slot, 0, 0, 0, 0)
    entry.euiInner = BorderFrame(entry.slot, 1, 1, 1, 1)

    entry.label = S.Text(entry.nameFrame, "body")
    entry.label:SetSize(NAME_W, NAME_H)
    entry.label:SetPoint("LEFT", entry.nameFrame, "LEFT", NAME_X, 0)
    entry.label:SetWordWrap(true)
    entry.label:SetMaxLines(2)
    entry.count = S.Text(entry.slot, "count")
    entry.count:SetJustifyH("RIGHT")
    entry.count:SetPoint("BOTTOMRIGHT", entry.slot, "BOTTOMRIGHT", COUNT_X, COUNT_Y)
end

local function PaintNameFrame(entry)
    local frame, skinned = entry.nameFrame, UI.Skinned()
    frame.fill:SetShown(skinned)
    frame.art:SetShown(frame.hasArt and not skinned)
end

local function Paint(entry)
    local color, quality = entry.color, entry.qualityID
    local bordered = color ~= nil and quality >= 1
    local skinned = UI.Skinned()
    entry.euiOuter:SetShown(skinned)
    entry.euiInner:SetShown(skinned and bordered)
    if bordered then entry.euiInner.border:SetColor(color.r, color.g, color.b, 1) end
    local blizzard = bordered and not skinned and UI.Textures.Apply(entry.quality, "itemQuality")
    if blizzard then entry.quality:SetVertexColor(color.r, color.g, color.b, 1) end
    entry.quality:SetShown(blizzard and true or false)
end

function R.UI.ItemEntry(parent)
    local S = R.UI.Style
    local entry = CreateFrame("Button", nil, parent)
    entry:SetSize(WIDTH, HEIGHT)
    Build(entry)
    UI.HoverWash(entry)

    entry:SetScript("OnEnter", function(self)
        if self.itemID then UI.ShowItemTooltip(self, self.itemID, self.unknownNeed and UNKNOWN_LINES or nil) end
    end)
    entry:SetScript("OnLeave", function() UI.HideTooltip() end)
    entry:SetScript("OnClick", function(self)
        if self.link and _G.IsModifiedClick and _G.IsModifiedClick() and _G.HandleModifiedItemClick then
            _G.HandleModifiedItemClick(self.link)
        end
    end)

    function entry:Set(item, opts)
        local name, link, quality, icon = Info(item.id)
        self.itemID, self.link = item.id, link
        name = name or item.name or "?"
        self.label:SetText(name)
        local r, g, b, known = R.UI.Style.QualityColor(quality)
        self.color, self.qualityID = known and { r = r, g = g, b = b } or nil, known and quality or nil
        self.label:SetTextColor(r, g, b)
        icon = icon or item.icon
        self.icon:SetTexture(icon)
        self.placeholder:SetShown(icon == nil)
        Paint(self)
        local counted = not (opts and opts.count == false)
        self.count:SetShown(counted)
        self.unknownNeed = counted and item.need == nil
        if not counted then return name end
        local shown, plain = CountText(item)
        self.count:SetText(shown)
        local short = item.need and (item.have or 0) < item.need
        self.count:SetTextColor(S.Color(short and "red" or "white"))
        return name .. " " .. plain
    end

    function entry:OnLooksChanged()
        PaintNameFrame(self)
        if self.itemID then Paint(self) end
    end
    entry:OnLooksChanged()
    UI.OnLooksChanged(entry)

    entry:HookScript("OnHide", function(self)
        if GameTooltip:IsOwned(self) then UI.HideTooltip() end
    end)
    return entry
end
