local _, ns = ...
local UI = ns.UI

UI.SEARCH_DELAY = 0.15

function UI.SearchBox(parent, width, height, placeholder)
    local host = CreateFrame("Button", nil, parent)
    host:SetSize(width, height)
    local box = CreateFrame("EditBox", nil, host, "SearchBoxTemplate")
    box:SetPoint("TOPLEFT", host, "TOPLEFT", 6, -1)
    box:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -2, 1)
    box:SetAutoFocus(false)
    UI.Style.SetText(box, "body")
    if box.Instructions then
        UI.Style.SetText(box.Instructions, "body", "grey")
        if placeholder then box.Instructions:SetText(placeholder) end
    end
    host.box = box
    host:SetScript("OnClick", function() box:SetFocus() end)
    box:HookScript("OnEnter", function() host:LockHighlight() end)
    box:HookScript("OnLeave", function() host:UnlockHighlight() end)
    for _, part in ipairs({ "Left", "Middle", "Right" }) do
        if box[part] then box[part]:Hide() end
    end
    UI.FlatButton(host)
    return host
end
