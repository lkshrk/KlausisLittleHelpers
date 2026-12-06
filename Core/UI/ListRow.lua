local _, ns = ...
local UI = ns.UI

local DEFAULT_HEIGHT = 52
local ICON_SIZE = 26
local RIGHT_WIDTH = 38
local ICON_PAD = 6
local TEXT_GAP = 8
local SLOT_GAP = 6
local TITLE_TOP = 9
local SUB_GAP = 3
local EXTRA_GAP = 8
local SEL_BORDER_ALPHA = 0.6

local function Paint(row, hover)
    local P = UI.Palette
    local sel = row.selColor
    hover = hover and not row.inert
    if sel then
        row.selBg:SetColorTexture(sel[1], sel[2], sel[3], UI.SELECTED_ALPHA)
        row.selBg:Show()
        row.border:SetColor(sel[1], sel[2], sel[3], SEL_BORDER_ALPHA)
    else
        row.selBg:Hide()
        local c = hover and P.line or P.lineSoft
        row.border:SetColor(c[1], c[2], c[3], 1)
    end
    local t = row.titleColor or (row.off and P.text3 or P.text)
    row.title:SetTextColor(t[1], t[2], t[3], 1)
    local s = row.subColor or P.text3
    row.sub:SetTextColor(s[1], s[2], s[3], 1)
end

local function FitSub(row)
    local sub = row.sub
    local w = UI.TextWidth(sub)
    if row.width then
        local left = ICON_PAD + row.iconSlot + TEXT_GAP
        local avail = row.width - left - (row.slot:GetWidth() + 2 * SLOT_GAP) - row.extra:GetWidth() - EXTRA_GAP
        w = math.min(w, math.max(0, avail))
    end
    sub:SetWidth(w)
end

local function Repaint(row)
    Paint(row, row:IsMouseOver())
end

function UI.ListRow(parent, opts)
    opts = opts or {}
    local P = UI.Palette
    local row = CreateFrame("Button", nil, parent)
    row.width, row.height = opts.width, opts.height or DEFAULT_HEIGHT
    row:SetSize(row.width or 0, row.height)
    row:SetMotionScriptsWhileDisabled(true)
    local base = UI.PanelFill(row, "BACKGROUND", P.raise)
    base:SetDrawLayer("BACKGROUND", 0)
    base:SetAllPoints()
    row.selBg = UI.Solid(row, "BACKGROUND", 1, 1, 1, UI.SELECTED_ALPHA)
    row.selBg:SetDrawLayer("BACKGROUND", 1)
    row.selBg:SetAllPoints()
    row.selBg:Hide()
    row.border = UI.Border(row, P.lineSoft[1], P.lineSoft[2], P.lineSoft[3], 1)

    local iconSize = opts.iconSize or ICON_SIZE
    row.iconSlot = iconSize
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(iconSize, iconSize)
    row.icon:SetPoint("LEFT", row, "LEFT", ICON_PAD, 0)
    row.icon:Hide()

    row.slot = CreateFrame("Frame", nil, row)
    row.slot:SetPoint("TOPRIGHT", row, "TOPRIGHT", -SLOT_GAP, 0)
    row.slot:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -SLOT_GAP, 0)
    row.slot:SetWidth(opts.rightWidth or RIGHT_WIDTH)

    row.title = UI.Style.Text(row, "heading")
    row.title:SetTextColor(P.text[1], P.text[2], P.text[3])
    row.title:SetWordWrap(false)
    row.title:SetJustifyH("LEFT")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", ICON_PAD + iconSize + TEXT_GAP, -TITLE_TOP)
    row.title:SetPoint("TOPRIGHT", row.slot, "TOPLEFT", -SLOT_GAP, -TITLE_TOP)
    row.sub = UI.Style.Text(row, "body")
    row.sub:SetTextColor(P.text3[1], P.text3[2], P.text3[3])
    row.sub:SetWordWrap(false)
    row.sub:SetJustifyH("LEFT")
    row.sub:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -SUB_GAP)
    row.extra = CreateFrame("Frame", nil, row)
    row.extra:SetSize(20, 18)
    row.extra:SetPoint("LEFT", row.sub, "RIGHT", EXTRA_GAP, 0)

    function row:SetIcon(name)
        local ok = name and UI.Textures.Apply(self.icon, name)
        self.icon:SetShown(ok and true or false)
        local slot, px, x, y = self.iconSlot, self.iconSlot, 0, 0
        if ok then
            px = UI.Textures.DrawSize(name, slot)
            x, y = UI.Textures.GlyphOffset(name, px)
        end
        self.icon:SetSize(px, px)
        self.icon:ClearAllPoints()
        self.icon:SetPoint("LEFT", self, "LEFT", ICON_PAD + (slot - px) / 2 + x, y)
    end
    function row:SetTitle(text)
        self.title:SetText(text)
    end
    function row:SetSub(text, r, g, b)
        self.sub:SetText(text)
        FitSub(self)
        self.subColor = r and { r, g, b } or nil
        Repaint(self)
    end
    function row:SetRowWidth(w)
        self.width = w
        self:SetWidth(w)
        FitSub(self)
    end
    function row:SetSelected(on, r, g, b)
        self.selColor = on and { r or 1, g or 1, b or 1 } or nil
        Repaint(self)
    end
    function row:SetTitleColor(r, g, b)
        self.titleColor = r and { r, g, b } or nil
        Repaint(self)
    end
    function row:SetInert(on)
        self.inert = on and true or false
        Repaint(self)
    end
    function row:SetOff(on)
        self.off = on and true or false
        Repaint(self)
    end

    row:SetScript("OnEnter", function(self)
        Paint(self, true)
        local tip = opts.tooltip
        if type(tip) == "function" then tip = tip() end
        if tip and tip ~= "" then UI.ShowTooltip(self, tip) end
    end)
    row:SetScript("OnLeave", function(self)
        Paint(self, false)
        UI.HideTooltip()
    end)
    row:SetScript("OnClick", function(self)
        if opts.onClick then opts.onClick(self) end
    end)
    Repaint(row)
    return row
end
