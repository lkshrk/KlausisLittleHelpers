local K = KLHSim
local AMBUSH = 132089

local function Cells(root)
    local cells = {}
    for _, frame in ipairs(K.Walk(root)) do
        if frame.klhKind == "iconCell" and frame:IsShown() then cells[#cells + 1] = frame end
    end
    return cells
end

K.Test("Icon Search shows icons, finds one and copies its name", function()
    K.Open("icons")
    K.Pump(2)
    local all = #Cells(KLHHubWindow)
    K.True(all >= 4, "the grid shows " .. all .. " icons")
    K.HoverAll(KLHHubWindow, "hover on the icons")
    local box
    for _, frame in ipairs(K.Walk(KLHHubWindow)) do
        if frame:GetObjectType() == "EditBox" then box = frame end
    end
    K.Later(function()
        box:SetText("")
        K.Pump(2)
    end)
    box:SetText("ambush")
    K.Pump(2)
    local found = Cells(KLHHubWindow)
    K.True(#found > 0 and #found < all, #found .. " of " .. all .. " icons for ambush")
    K.Equal(AMBUSH, found[1].klhIcon, "icon for ambush")
    local menu
    K.Stub(KLH.UI, "ContextMenu", function(_, items) menu = items end)
    found[1]:GetScript("OnClick")(found[1], "RightButton")
    K.True(menu and #menu > 1, "right-click offers nothing to copy")
    local copied
    K.Stub(KLH.UI, "CopyText", function(_, spec) copied = spec.value return true end)
    found[1]:GetScript("OnClick")(found[1], "LeftButton")
    K.True(copied, "a click copies nothing")
    K.True(found[1].mark:IsShown(), "the clicked icon is not marked")
end)

K.Test("the game's icon picker can be searched", function()
    local popup = CreateFrame("Frame", nil, UIParent, "IconSelectorPopupFrameTemplate")
    popup:SetPoint("CENTER")
    popup.iconDataProvider = CreateAndInitFromMixin(IconDataProviderMixin, IconDataProviderExtraType.None)
    K.Later(function()
        popup:Hide()
        popup.iconDataProvider:Release()
    end)
    popup:Hide()
    popup:Show()
    popup.IconSelector:SetSelectionsDataProvider(function(i) return popup.iconDataProvider:GetIconByIndex(i) end,
        function() return popup.iconDataProvider:GetNumIcons() end)
    K.Pump(1)
    local all = popup.iconDataProvider:GetNumIcons()
    K.True(all >= 5, "the picker lists " .. all .. " icons")
    local box
    for _, frame in ipairs(K.Walk(popup)) do
        if frame:GetObjectType() == "EditBox" and frame ~= popup.BorderBox.IconSelectorEditBox then box = frame end
    end
    K.True(box, "no search box in the picker")
    box:SetText("ambush")
    K.Pump(2)
    K.True(popup.iconDataProvider:GetNumIcons() < all, "the search leaves every icon")
    K.Equal(AMBUSH, popup.iconDataProvider:GetIconByIndex(2), "found icon")
    K.HoverAll(popup, "hover on the picker")
    box:SetText("")
    K.Pump(2)
    K.Equal(all, popup.iconDataProvider:GetNumIcons(), "icons after clearing the search")
end)
