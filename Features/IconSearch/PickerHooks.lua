local _, ns = ...
local H = {}
ns.IconPickerHooks = H

function H.Debounce(box, applied, apply)
    local wanted
    box:HookScript("OnTextChanged", function()
        local query = applied()
        if query == nil then
            wanted = nil
            return
        end
        local text = ns.IconSearch.Query(box:GetText() or "")
        wanted = text
        if text == query then return end
        if text == "" then return apply(text) end
        C_Timer.After(ns.UI.SEARCH_DELAY, function()
            local now = applied()
            if now ~= nil and wanted == text and now ~= text then apply(text) end
        end)
    end)
    box:HookScript("OnEscapePressed", function() box:SetText("") end)
end

function H.HoverTip(button, iconOf, place)
    if type(button) ~= "table" or button.klhIconTip or type(button.HookScript) ~= "function" then return end
    button.klhIconTip = true
    button:HookScript("OnEnter", function(self)
        local lines = ns.IconSearch.TipLines(iconOf(self))
        if not lines then return end
        ns.UI.ShowLinesTooltip(self, lines)
        if place then place(self) end
    end)
    button:HookScript("OnLeave", function() ns.UI.HideTooltip() end)
end
