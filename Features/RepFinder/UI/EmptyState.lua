local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local ICON, WIDTH, ICON_GAP = 48, 360, 8

function R.UI.EmptyState(parent)
    local S = R.UI.Style
    local e = CreateFrame("Frame", nil, parent)
    e:SetSize(WIDTH, ICON)
    e.icon = e:CreateTexture(nil, "ARTWORK")
    e.icon:SetSize(ICON, ICON)
    e.icon:SetPoint("TOP", e, "TOP", 0, 0)
    UI.Textures.CropIcon(e.icon)
    e.icon:SetDesaturated(true)
    e.icon:SetAlpha(UI.DISABLED_ALPHA)
    e.heading = S.Text(e, "heading")
    e.heading:SetWidth(WIDTH)
    e.heading:SetJustifyH("CENTER")

    function e:Set(spec)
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
        self:SetHeight((icon and (ICON + ICON_GAP) or 0) + self.heading:GetStringHeight())
    end

    e:Hide()
    return e
end
