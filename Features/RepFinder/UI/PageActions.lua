local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

function R.UI.PageActions(nav, anchor)
    local actions, list = {}, {}

    function actions:Add(key, button, slot)
        list[#list + 1] = { key = key, button = button, slot = slot }
        table.sort(list, function(a, b) return a.slot < b.slot end)
    end

    function actions:Refresh(fm)
        local previous = anchor
        for _, entry in ipairs(list) do
            local b = entry.button
            b:Refresh(fm)
            if b:IsShown() then
                b:ClearAllPoints()
                b:SetPoint("RIGHT", previous, "LEFT", -R.UI.Layout.NAV_GAP, 0)
                previous = b
            end
        end
    end

    return actions
end
