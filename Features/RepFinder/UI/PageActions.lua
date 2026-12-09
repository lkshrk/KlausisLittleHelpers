local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

function R.UI.PageActions(buttons)
    local actions = {}

    function actions:Refresh(fm)
        for _, button in ipairs(buttons) do button:Refresh(fm) end
    end

    return actions
end
