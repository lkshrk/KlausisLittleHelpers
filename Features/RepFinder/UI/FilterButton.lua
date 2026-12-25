local _, ns = ...

local L = ns.RepFinderLogic
local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

function R.UI.FilterButton(parent, handlers)
    return ns.UI.FilterButton(parent, { label = "Show", arrow = true, min = R.UI.Layout.BAR_WIDTH, max = 220, choices = L.OVERVIEW_FILTERS,
        onPick = function(key) R.UI.Call(handlers, "onFilter", key) end })
end
