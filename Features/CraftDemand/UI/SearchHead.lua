local _, ns = ...
local UI = ns.UI

local D = ns.CraftDemand
local Head = {}
D.SearchHead = Head

Head.WIDTH, Head.HEIGHT, Head.MAX_LETTERS = 200, 22, 40

local function Trim(text)
    return (type(text) == "string" and text or ""):match("^%s*(.-)%s*$")
end

function Head.Create(parent, onChange)
    local host = UI.SearchBox(parent, Head.WIDTH, Head.HEIGHT, "Search recipes")
    host.themeEdge:Hide()
    local box = host.box
    box:SetMaxLetters(Head.MAX_LETTERS)
    local wanted

    local function Apply(text)
        wanted = nil
        if D.SetSearch(text) then onChange() end
    end

    function host:Sync()
        if wanted ~= nil then return end
        local text = D.Search()
        if Trim(box:GetText()) ~= text then box:SetText(text) end
    end

    function host:Clear()
        wanted = nil
        D.SetSearch("")
        box:SetText("")
        box:ClearFocus()
    end

    box:HookScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        local text = Trim(self:GetText())
        if text == D.Search() then
            wanted = nil
            return
        end
        wanted = text
        if text == "" then return Apply(text) end
        _G.C_Timer.After(UI.SEARCH_DELAY, function()
            if wanted == text then Apply(text) end
        end)
    end)
    box:HookScript("OnEscapePressed", function(self)
        if (self:GetText() or "") == "" then return end
        self:SetText("")
        Apply("")
    end)
    if box.clearButton then
        local hadText
        box.clearButton:HookScript("PreClick", function() hadText = (box:GetText() or "") ~= "" end)
        box.clearButton:HookScript("OnClick", function() if hadText then Apply("") end end)
    end
    return host
end
