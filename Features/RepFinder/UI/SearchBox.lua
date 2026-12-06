local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local WIDTH, HEIGHT, MAX_LETTERS = 170, 22, 40

function R.UI.SearchBox(parent, onChange)
    local S = R.UI.Style
    local host = CreateFrame("Button", nil, parent)
    host:SetSize(WIDTH, HEIGHT)
    local box = CreateFrame("EditBox", nil, host, "SearchBoxTemplate")
    box:SetPoint("TOPLEFT", host, "TOPLEFT", 6, -1)
    box:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -2, 1)
    box:SetAutoFocus(false)
    box:SetMaxLetters(MAX_LETTERS)
    S.SetText(box, "body")
    if box.Instructions then
        S.SetText(box.Instructions, "body", "grey")
        box.Instructions:SetText("Search factions")
    end
    host.box = box

    local function Changed(text)
        if onChange then onChange(text) end
    end

    function host:Sync(text)
        text = text or ""
        if R.Trim(box:GetText()) ~= text then box:SetText(text) end
    end

    host:SetScript("OnClick", function() box:SetFocus() end)
    box:HookScript("OnEnter", function() host:LockHighlight() end)
    box:HookScript("OnLeave", function() host:UnlockHighlight() end)
    box:HookScript("OnTextChanged", function(self, userInput)
        if userInput then Changed(self:GetText() or "") end
    end)
    box:HookScript("OnEscapePressed", function(self)
        if (self:GetText() or "") == "" then return end
        self:SetText("")
        Changed("")
    end)
    if box.clearButton then
        local hadText
        box.clearButton:HookScript("PreClick", function() hadText = (box:GetText() or "") ~= "" end)
        box.clearButton:HookScript("OnClick", function() if hadText then Changed("") end end)
    end
    if box.Left then UI.SkinReplaces(host, box.Left, box.Middle, box.Right) end
    UI.SkinButton(host)
    return host
end
