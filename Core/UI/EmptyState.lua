local _, ns = ...
local UI = ns.UI

local ICON, DEFAULT_WIDTH, ICON_GAP, TEXT_WIDTH = 48, 360, 8, 420

function UI.EmptyState(parent, width)
    width = width or DEFAULT_WIDTH
    local S = UI.Style
    local e = CreateFrame("Frame", nil, parent)
    e:SetSize(width, ICON)
    e.icon = e:CreateTexture(nil, "ARTWORK")
    e.icon:SetSize(ICON, ICON)
    e.icon:SetPoint("TOP", e, "TOP", 0, 0)
    UI.Textures.CropIcon(e.icon)
    e.icon:SetDesaturated(true)
    e.icon:SetAlpha(UI.DISABLED_ALPHA)
    e.heading = S.Text(e, "heading")
    e.heading:SetWidth(width)
    e.heading:SetJustifyH("CENTER")

    function e:Fit(w)
        self:SetWidth(w)
        self.heading:SetWidth(w)
        if self.detail then
            self.detail:SetWidth(math.min(w, TEXT_WIDTH))
            if self.spec then self:Set(self.spec) end
        end
    end

    function e:Set(spec)
        self.spec = spec
        local icon = spec.icon
        self.icon:SetTexture(icon)
        self.icon:SetShown(icon ~= nil)
        self.heading:SetText(spec.heading or "")
        self.heading:ClearAllPoints()
        if icon then
            self.heading:SetPoint("TOP", self.icon, "BOTTOM", 0, -ICON_GAP)
        else
            self.heading:SetPoint("TOP", self, "TOP", 0, 0)
        end
        local h = (icon and (ICON + ICON_GAP) or 0) + self.heading:GetStringHeight()
        if spec.text and not self.detail then
            self.detail = S.Text(self, "body", "grey")
            self.detail:SetJustifyH("CENTER")
            self.detail:SetPoint("TOP", self.heading, "BOTTOM", 0, -ICON_GAP)
            self.detail:SetWidth(math.min(self:GetWidth(), TEXT_WIDTH))
        end
        if self.detail then
            self.detail:SetText(spec.text or "")
            self.detail:SetShown(spec.text ~= nil)
            if spec.text then h = h + ICON_GAP + self.detail:GetStringHeight() end
        end
        self:SetHeight(h)
    end

    e:Hide()
    return e
end
