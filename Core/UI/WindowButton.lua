local _, ns = ...
local UI = ns.UI

function ns.CreateWindowButton(parent, width, text, onClick, tab)
    local b = UI.Style.Button(parent, { width = width, text = text, onClick = onClick, tab = tab })
    b.label = b:GetFontString()
    local selection = CreateFrame("Frame", nil, b)
    selection:SetAllPoints(b)
    local r, g, bl = UI.Accent()
    b.selectionMark = UI.Solid(selection, "OVERLAY", r, g, bl, 1)
    b.selectionMark:SetHeight(2)
    b.selectionMark:SetPoint("BOTTOMLEFT", selection, "BOTTOMLEFT", 5, 2)
    b.selectionMark:SetPoint("BOTTOMRIGHT", selection, "BOTTOMRIGHT", -5, 2)
    b.selectionMark:Hide()
    function b:OnLooksChanged()
        local red, green, blue = UI.Accent()
        self.selectionMark:SetColorTexture(red, green, blue, 1)
    end
    UI.OnLooksChanged(b)
    function b:OnSkinned()
        self.selectionMark:SetShown(self.selected and not UI.IsSkinnedTab(self) or false)
    end
    function b:SetSelected(on)
        self.selected = on and true or nil
        self:SetPressed(on)
        self:OnLooksChanged()
        self:OnSkinned()
    end
    local setActive = b.SetActive
    function b:SetActive(on)
        setActive(self, on)
        self.label:SetAlpha(UI.IsSkinnedTab(self) and 0 or (on and 1 or 0.3))
    end
    return b
end
