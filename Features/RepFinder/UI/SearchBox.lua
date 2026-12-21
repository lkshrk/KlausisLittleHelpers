local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local HEIGHT, MAX_LETTERS = 22, 40

function R.UI.SearchBox(parent, onChange)
    local host = UI.SearchBox(parent, R.UI.Layout.BAR_WIDTH, HEIGHT, "Search factions")
    local box = host.box
    box:SetMaxLetters(MAX_LETTERS)

    local function Changed(text)
        if onChange then onChange(text) end
    end

    function host:Sync(text)
        text = text or ""
        if R.Trim(box:GetText()) ~= text then box:SetText(text) end
    end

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
    return host
end
