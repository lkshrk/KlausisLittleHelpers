local _, ns = ...
local UI = ns.UI

local HEADER_HEIGHT = 18
local HEADER_GAP = 4
local ICON_SIZE = 14
local ICON_GAP = 4
local LINE_SPACING = 2

local function PlaceTitle(s)
    s.title:ClearAllPoints()
    if s.icon:IsShown() then
        s.title:SetPoint("LEFT", s.icon, "RIGHT", ICON_GAP, 0)
        s.title:SetPoint("RIGHT", s, "TOPRIGHT", 0, -s.headerHeight / 2)
    else
        s.title:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
        s.title:SetPoint("TOPRIGHT", s, "TOPRIGHT", 0, 0)
    end
end

function UI.Section(parent, opts)
    opts = opts or {}
    local s = CreateFrame("Frame", nil, parent)
    s.width = opts.width or 0
    s.textMaxWidth = opts.textMaxWidth
    s.bodyHeight = 0
    s.headerHeight = opts.headerHeight or HEADER_HEIGHT
    local top = s.headerHeight + HEADER_GAP
    s:SetSize(s.width, s.headerHeight)

    s.icon = s:CreateTexture(nil, "ARTWORK")
    s.icon:SetSize(ICON_SIZE, ICON_SIZE)
    s.icon:SetPoint("TOPLEFT", s, "TOPLEFT", 0, -(s.headerHeight - ICON_SIZE) / 2)
    s.icon:Hide()
    if opts.icon and UI.Textures.Apply(s.icon, opts.icon) then s.icon:Show() end

    s.title = UI.Style.Text(s, "body", "gold")
    s.title:SetWordWrap(false)
    s.title:SetJustifyH("LEFT")
    s.title:SetText(opts.title or "")
    PlaceTitle(s)

    s.text = UI.Style.Text(s, "body")
    s.text:SetJustifyH("LEFT")
    s.text:SetJustifyV("TOP")
    s.text:SetWordWrap(true)
    s.text:SetSpacing(LINE_SPACING)
    s.text:SetWidth(s.textMaxWidth and math.min(s.width, s.textMaxWidth) or s.width)
    s.text:SetPoint("TOPLEFT", s, "TOPLEFT", 0, -top)

    s.body = CreateFrame("Frame", nil, s)
    s.body:SetPoint("TOPLEFT", s, "TOPLEFT", 0, -top)
    s.body:SetSize(s.width, 0)
    s.body:Hide()

    local function FitWidth(w)
        s.width = w
        s.text:SetWidth(s.textMaxWidth and math.min(w, s.textMaxWidth) or w)
        s.body:SetWidth(w)
    end
    s:SetScript("OnSizeChanged", function(_, w)
        if w and w > 0 then FitWidth(w) end
    end)

    function s:SetContentWidth(w)
        self:SetWidth(w)
        FitWidth(w)
    end

    function s:SetTitle(text)
        self.title:SetText(text)
    end
    function s:SetText(text)
        self.body:Hide()
        self.text:SetText(text)
        self.text:Show()
    end
    function s:Body()
        self.text:Hide()
        self.body:Show()
        return self.body
    end
    function s:SetBodyHeight(h)
        self.bodyHeight = h
        self.body:SetHeight(h)
    end
    function s:Layout()
        local h = self.body:IsShown() and self.bodyHeight or self.text:GetStringHeight()
        local total = top + h
        self:SetHeight(total)
        return total
    end

    return s
end
